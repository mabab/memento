import AppKit

extension Canvas {
    // MARK: Changes from the toolbar

    func apply(color newColor: NSColor) {
        color = newColor
        keepingComment {
            if let selected, marks.indices.contains(selected) {
                remember()
                marks[selected].color = newColor
                needsDisplay = true
            }
        }
        if fieldBox == nil, let input = field {
            input.textColor = newColor
        }
    }

    func scale(by factor: CGFloat) {
        if let selected, marks.indices.contains(selected) {
            keepingComment {
                remember()
                marks[selected].size = min(max(marks[selected].size * factor, 0.3), 60)
                needsDisplay = true
            }
            return
        }
        styleScale = min(max(styleScale * factor, 0.4), 5)
        Toast.show(tr("Size %d%%", Int((styleScale * 100).rounded())), symbol: "textformat.size")
    }

    /// A change from the toolbar while a comment is typed: the comment goes into the undo step as typed so far,
    /// and its field opens again over the changed mark.
    private func keepingComment(_ change: () -> Void) {
        guard let box = fieldBox else {
            change()
            return
        }
        commitText()
        change()
        beginComment(for: box, editing: false)
    }

    func apply(textStyle style: TextStyle) {
        textStyle = style
        if let selected, marks.indices.contains(selected), marks[selected].tool == .text {
            remember()
            marks[selected].style = style
            needsDisplay = true
        }
    }

    func deselect() {
        selected = nil
        needsDisplay = true
    }

    func setBackdrop(_ newBackdrop: Backdrop?) {
        guard newBackdrop != backdrop else { return }
        commitText()
        // A slider sends many changes in a row: one undo step for them all.
        if Date().timeIntervalSince(lastBackdropChange) > 0.8 {
            remember()
        }
        lastBackdropChange = Date()
        changed = true
        backdrop = newBackdrop
        relayout()
    }

    /// Covers emails, card numbers, IP addresses, phone numbers and keys found by text recognition.
    func hideSensitive() {
        commitText()
        guard let cg = image.cgImage else { return }
        let size = image.size
        let area = crop
        Toast.show("Looking for sensitive data…", symbol: "eye.slash")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let boxes = Redactor.boxes(in: cg)
                .map { NSRect(x: $0.minX * size.width, y: $0.minY * size.height, width: $0.width * size.width, height: $0.height * size.height).insetBy(dx: -2, dy: -2) }
                .filter { $0.intersects(area) }
            DispatchQueue.main.async {
                guard let self else { return }
                guard !boxes.isEmpty else {
                    Toast.show("No sensitive data found", symbol: "eye.slash")
                    return
                }
                self.remember()
                for box in boxes {
                    self.marks.append(Mark(tool: .blur, start: box.origin, end: CGPoint(x: box.maxX, y: box.maxY), color: self.color, style: .box))
                }
                self.needsDisplay = true
                Toast.show(boxes.count == 1 ? tr("Hid 1 item") : tr("Hid %d items", boxes.count), symbol: "eye.slash")
            }
        }
    }

    // MARK: Combine

    /// Puts another picture below or to the right of the kept part; marks stay editable.
    func append(_ other: NSImage, below: Bool) {
        commitText()
        let base = crop.size
        let size = below
            ? NSSize(width: max(base.width, other.size.width), height: base.height + other.size.height)
            : NSSize(width: base.width + other.size.width, height: max(base.height, other.size.height))
        let width = Int((size.width * pixelFactor).rounded())
        let height = Int((size.height * pixelFactor).rounded())
        guard
            width > 0, height > 0, width * height < 300_000_000,
            let context = bitmapContext(width: width, height: height, space: image.cgImage?.colorSpace)
        else {
            Toast.show("The picture would be too big", symbol: "exclamationmark.triangle")
            return
        }
        context.scaleBy(x: pixelFactor, y: pixelFactor)
        let baseOrigin = below ? CGPoint(x: 0, y: other.size.height) : CGPoint(x: 0, y: size.height - base.height)
        let otherOrigin = below ? CGPoint.zero : CGPoint(x: base.width, y: size.height - other.size.height)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: NSRect(origin: baseOrigin, size: base)).addClip()
        image.draw(in: NSRect(x: baseOrigin.x - crop.minX, y: baseOrigin.y - crop.minY, width: image.size.width, height: image.size.height))
        NSGraphicsContext.restoreGraphicsState()
        other.draw(in: NSRect(origin: otherOrigin, size: other.size))
        NSGraphicsContext.restoreGraphicsState()
        guard let output = context.makeImage() else { return }

        remember()
        let dx = baseOrigin.x - crop.minX
        let dy = baseOrigin.y - crop.minY
        for index in marks.indices {
            marks[index].start.x += dx
            marks[index].start.y += dy
            marks[index].end.x += dx
            marks[index].end.y += dy
        }
        selected = nil
        adopt(NSImage(cgImage: output, size: size))
        crop = NSRect(origin: .zero, size: size)
        relayout()
    }

    @objc func paste(_ sender: Any?) {
        guard let pasted = NSImage(pasteboard: .general) else {
            Toast.show("No picture on the clipboard", symbol: "doc.on.clipboard")
            return
        }
        append(pasted, below: true)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        NSImage.canInit(with: sender.draggingPasteboard) ? .copy : []
    }

    /// A picture dropped on the right edge goes to the right; anywhere else, below.
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let dropped = NSImage(pasteboard: sender.draggingPasteboard) else { return false }
        let p = convert(sender.draggingLocation, from: nil)
        append(dropped, below: p.x < bounds.width * 0.75)
        return true
    }

    // MARK: Crop

    func applyCrop(_ wanted: NSRect) {
        // Snap to whole pixels so the copy stays sharp.
        let factor = pixelFactor
        let pixels = NSRect(
            x: (wanted.minX * factor).rounded(),
            y: (wanted.minY * factor).rounded(),
            width: (wanted.width * factor).rounded(),
            height: (wanted.height * factor).rounded()
        )
        let kept = NSRect(
            x: pixels.minX / factor,
            y: pixels.minY / factor,
            width: pixels.width / factor,
            height: pixels.height / factor
        ).intersection(crop)
        guard kept.width >= 8, kept.height >= 8 else {
            needsDisplay = true
            return
        }
        remember()
        crop = kept
        relayout()
        editor?.select(.arrow)
    }
}
