import AppKit
import Carbon.HIToolbox

extension Canvas {
    // MARK: Mouse

    override func keyUp(with event: NSEvent) {
        if event.keyCode == UInt16(kVK_Space) {
            spaceHeld = false
            window?.invalidateCursorRects(for: self)
            return
        }
        super.keyUp(with: event)
    }

    override func mouseDown(with event: NSEvent) {
        if spaceHeld {
            drag = .pan
            board?.beginPan(event)
            return
        }
        commitText()
        cursor.set()
        let p = point(event)

        switch tool {
        case .crop:
            selected = nil
            draft = Mark(tool: .crop, start: p, end: p, color: color)
            drag = .draw
            return
        case .picker:
            pickColor(at: p)
            return
        default:
            break
        }
        if let handle = hitHandle(p), let selected {
            drag = .handle(handle, original: marks[selected])
            return
        }
        if let index = hitMark(p) {
            let mark = marks[index]
            if mark.tool == .text, event.clickCount >= 2 || tool == .text {
                editText(at: index)
                return
            }
            if mark.tool == .rect || mark.tool == .counter, event.clickCount >= 2 {
                let box = index
                DispatchQueue.main.async { [weak self] in
                    self?.beginComment(for: box, editing: true)
                }
                return
            }
            selected = index
            drag = .move(from: p, original: mark)
            editor?.reflect(mark)
            needsDisplay = true
            return
        }
        selected = nil
        needsDisplay = true
        switch tool {
        case .select:
            return
        case .text:
            pendingText = p
        case .counter:
            remember()
            marks.append(Mark(tool: .counter, start: p, end: p, color: color, size: markSize))
            pendingCaption = marks.count - 1
        default:
            draft = Mark(tool: tool, start: p, end: p, color: color, size: markSize)
            drag = .draw
        }
    }

    override func mouseDragged(with event: NSEvent) {
        switch drag {
        case .pan:
            board?.continuePan(event)
        case .draw:
            cursor.set()
            draft?.end = point(event)
            needsDisplay = true
        case .move(let from, let original):
            guard let selected else { return }
            rememberOnceWhileDragging()
            let p = point(event)
            var moved = original
            moved.start = CGPoint(x: original.start.x + p.x - from.x, y: original.start.y + p.y - from.y)
            moved.end = CGPoint(x: original.end.x + p.x - from.x, y: original.end.y + p.y - from.y)
            marks[selected] = moved
            needsDisplay = true
        case .handle(let handle, let original):
            guard let selected else { return }
            rememberOnceWhileDragging()
            marks[selected] = reshape(original, handle: handle, to: point(event))
            needsDisplay = true
        case .none:
            break
        }
    }

    private func rememberOnceWhileDragging() {
        guard !dragRemembered else { return }
        dragRemembered = true
        remember()
    }

    private func reshape(_ mark: Mark, handle: Int, to p: CGPoint) -> Mark {
        var result = mark
        switch mark.tool {
        case .arrow:
            if handle == 0 { result.start = p } else { result.end = p }
            return result
        case .measure:
            if handle == 0 {
                result.start = p
                return snapMeasure(Mark(tool: .measure, start: mark.end, end: p, color: mark.color, size: mark.size)).swapped
            }
            result.end = p
            return snapMeasure(result)
        default:
            let corners = handles(of: mark)
            result.start = corners[(handle + 2) % 4]
            result.end = p
            return result
        }
    }

    override func mouseUp(with event: NSEvent) {
        let finished = drag
        drag = .none
        dragRemembered = false
        if case .pan = finished {
            board?.endPan()
            return
        }
        if let step = pendingCaption {
            pendingCaption = nil
            DispatchQueue.main.async { [weak self] in
                self?.beginComment(for: step, editing: false)
            }
            return
        }
        // The field opens once the click is over, so activating the window cannot take its focus.
        if let p = pendingText {
            pendingText = nil
            DispatchQueue.main.async { [weak self] in
                self?.beginText(at: p)
            }
            return
        }
        guard case .draw = finished, let raw = draft else { return }
        draft = nil
        if raw.tool == .crop {
            applyCrop(rect(of: raw))
            return
        }
        let made = adjusted(raw)
        if hypot(raw.end.x - raw.start.x, raw.end.y - raw.start.y) > 4 / magnification {
            remember()
            marks.append(made)
            if made.tool == .rect {
                let box = marks.count - 1
                DispatchQueue.main.async { [weak self] in
                    self?.beginComment(for: box, editing: false)
                }
            }
        }
        needsDisplay = true
    }

    // MARK: Colour picker

    private func pickColor(at p: CGPoint) {
        guard let cg = image.cgImage else { return }
        let x = Int((p.x * CGFloat(cg.width) / image.size.width).rounded(.down))
        let y = Int((p.y * CGFloat(cg.height) / image.size.height).rounded(.down))
        guard
            (0..<cg.width).contains(x), (0..<cg.height).contains(y),
            let context = bitmapContext(width: 1, height: 1, space: CGColorSpace(name: CGColorSpace.sRGB)),
            let data = context.data
        else { return }
        context.draw(cg, in: CGRect(x: -x, y: -y, width: cg.width, height: cg.height))
        let bytes = data.bindMemory(to: UInt8.self, capacity: 4)
        let alpha = max(CGFloat(bytes[3]), 1) / 255
        let channels = (0..<3).map { min(255, Int((CGFloat(bytes[$0]) / alpha).rounded())) }
        let code = String(format: "#%02X%02X%02X", channels[0], channels[1], channels[2])
        Clipboard.copy(code)
        Toast.show(tr("Copied %@", code), symbol: "eyedropper")
    }
}
