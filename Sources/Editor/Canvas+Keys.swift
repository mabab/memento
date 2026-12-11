import AppKit
import Carbon.HIToolbox

extension Canvas {
    // MARK: Keys

    private static let toolKeys: [String: Tool] = [
        "v": .select, "a": .arrow, "r": .rect, "t": .text, "h": .highlight, "n": .counter,
        "s": .spotlight, "b": .blur, "c": .crop, "m": .measure, "i": .picker,
    ]

    override func keyDown(with event: NSEvent) {
        // Typing while a text field is open always goes into it, never to the shortcuts.
        if let input = field {
            focusField()
            input.currentEditor()?.interpretKeyEvents([event])
            return
        }
        if event.keyCode == UInt16(kVK_Space) {
            if !spaceHeld {
                spaceHeld = true
                window?.invalidateCursorRects(for: self)
            }
            return
        }
        if let selected, marks.indices.contains(selected) {
            switch Int(event.keyCode) {
            case kVK_Delete, kVK_ForwardDelete:
                remember()
                marks.remove(at: selected)
                self.selected = nil
                needsDisplay = true
                return
            case kVK_LeftArrow, kVK_RightArrow, kVK_UpArrow, kVK_DownArrow:
                nudge(selected, event)
                return
            default:
                break
            }
        }
        if event.keyCode == UInt16(kVK_Return) || event.keyCode == UInt16(kVK_ANSI_KeypadEnter) {
            editor?.copyAndClose()
            return
        }
        let plain = event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
        if plain, let tool = Canvas.toolKeys[key] {
            editor?.select(tool)
            return
        }
        if plain, let digit = Int(key), digit >= 1 {
            editor?.selectColor(digit - 1)
            return
        }
        super.keyDown(with: event)
    }

    private func nudge(_ index: Int, _ event: NSEvent) {
        let step = (event.modifierFlags.contains(.shift) ? 10 : 1) / magnification
        var dx: CGFloat = 0
        var dy: CGFloat = 0
        switch Int(event.keyCode) {
        case kVK_LeftArrow: dx = -step
        case kVK_RightArrow: dx = step
        case kVK_UpArrow: dy = step
        default: dy = -step
        }
        remember()
        marks[index].start.x += dx
        marks[index].start.y += dy
        marks[index].end.x += dx
        marks[index].end.y += dy
        needsDisplay = true
    }

    override func cancelOperation(_ sender: Any?) {
        if field != nil {
            discardText()
            return
        }
        if selected != nil {
            deselect()
            return
        }
        window?.close()
    }

    @objc func copy(_ sender: Any?) {
        editor?.copyImage()
    }

    @objc func saveDocument(_ sender: Any?) {
        editor?.save()
    }

    @objc func zoomToFit(_ sender: Any?) {
        editor?.zoomToFit()
    }

    @objc func zoomActualSize(_ sender: Any?) {
        board?.setMagnification(1, centeredAt: NSPoint(x: frame.midX, y: frame.midY))
    }

    @objc func zoomIn(_ sender: Any?) {
        board?.zoom(by: 1.25)
    }

    @objc func zoomOut(_ sender: Any?) {
        board?.zoom(by: 0.8)
    }
}
