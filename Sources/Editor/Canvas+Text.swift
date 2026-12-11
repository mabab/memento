import AppKit
import Carbon.HIToolbox

extension Canvas {
    // MARK: Text

    func editText(at index: Int) {
        let mark = marks[index]
        remember()
        marks.remove(at: index)
        selected = nil
        needsDisplay = true
        DispatchQueue.main.async { [weak self] in
            self?.beginText(at: mark.start, editing: mark)
        }
    }

    /// The text is typed straight onto the picture; only a thin outline shows the edit.
    func beginText(at p: CGPoint, editing existing: Mark? = nil) {
        commitText()
        fieldIsEdit = existing != nil
        fieldSize = existing?.size ?? markSize
        fieldStyle = existing?.style ?? textStyle
        let textColor = existing?.color ?? color

        let input = NSTextField(string: existing?.text ?? "")
        input.font = textFont(fieldSize)
        input.textColor = textColor
        input.isBordered = false
        input.isBezeled = false
        input.drawsBackground = false
        input.focusRingType = .none
        input.placeholderAttributedString = NSAttributedString(
            string: tr("Type…"),
            attributes: [.font: textFont(fieldSize), .foregroundColor: textColor.withAlphaComponent(0.45)]
        )
        input.delegate = self
        input.wantsLayer = true
        input.layer?.borderWidth = 1
        input.layer?.cornerRadius = 4
        input.layer?.borderColor = NSColor.controlAccentColor.cgColor
        addSubview(input)
        field = input
        fitField()

        let local = CGPoint(x: p.x + offset.x, y: p.y + offset.y)
        if existing != nil {
            // Put the text exactly where it was drawn.
            let title = input.cell?.titleRect(forBounds: input.bounds) ?? input.bounds
            let lineHeight = NSLayoutManager().defaultLineHeight(for: textFont(fieldSize))
            let top = local.y + title.minY + lineHeight
            input.setFrameOrigin(NSPoint(x: local.x - title.minX, y: top - input.frame.height))
        } else {
            input.setFrameOrigin(NSPoint(x: local.x - 4, y: local.y - input.frame.height / 2))
        }
        focusField()
        (input.currentEditor() as? NSTextView)?.selectAll(nil)
    }

    private func fitField() {
        guard let input = field else { return }
        if let box = fieldBox, marks.indices.contains(box) {
            let shown = input.stringValue.isEmpty ? tr("Comment…") : input.stringValue
            let plate = commentRect(marks[box], text: shown)
            let room = 8 * fieldSize
            var frame = NSRect(x: plate.minX + offset.x, y: plate.minY + offset.y, width: plate.width + room, height: plate.height)
            // Left of a step's circle the room for the cursor grows to the left, off the circle.
            if marks[box].tool == .counter, plate.maxX <= counterRect(marks[box]).minX {
                frame.origin.x -= room
            }
            input.frame = frame
            return
        }
        let text = input.stringValue.isEmpty ? tr("Type…") : input.stringValue
        let size = (text as NSString).size(withAttributes: [.font: textFont(fieldSize)])
        input.setFrameSize(NSSize(width: ceil(size.width) + 24, height: ceil(size.height) + 4))
    }

    func focusField() {
        guard let input = field else { return }
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(input)
        (input.currentEditor() as? NSTextView)?.insertionPointColor = input.textColor ?? color
    }

    func controlTextDidChange(_ obj: Notification) {
        fitField()
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        commitText()
    }

    /// A comment field that opened by itself after drawing, with nothing typed yet: Return, Esc and ⌘C keep
    /// their usual meaning.
    private var fieldIsUntouched: Bool {
        fieldBox != nil && !fieldIsEdit && field?.stringValue.isEmpty == true
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        let untouched = fieldIsUntouched
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            discardText()
            if untouched {
                selected = nil
                cancelOperation(nil)
            }
            return true
        }
        if untouched, commandSelector == #selector(NSResponder.insertNewline(_:)) {
            discardText()
            editor?.copyAndClose()
            return true
        }
        return false
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let command = event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command
        if fieldIsUntouched, command, event.keyCode == UInt16(kVK_ANSI_C) {
            discardText()
            editor?.copyImage()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    /// A comment typed onto a box's corner plate or next to a step, right after it is placed or on a double click.
    func beginComment(for index: Int, editing: Bool) {
        commitText()
        guard marks.indices.contains(index), [.rect, .counter].contains(marks[index].tool) else { return }
        let mark = marks[index]
        if editing {
            remember()
        }
        fieldIsEdit = editing
        fieldBox = index
        fieldOldText = mark.text
        fieldSize = mark.size
        marks[index].text = ""
        selected = index

        let ink = contrast(to: mark.color)
        let input = NSTextField(string: mark.text)
        input.font = commentFont(mark.size)
        input.textColor = ink
        input.isBordered = false
        input.isBezeled = false
        input.drawsBackground = true
        input.backgroundColor = mark.color
        input.focusRingType = .none
        input.placeholderAttributedString = NSAttributedString(
            string: tr("Comment…"),
            attributes: [.font: commentFont(mark.size), .foregroundColor: ink.withAlphaComponent(0.6)]
        )
        input.delegate = self
        input.wantsLayer = true
        input.layer?.cornerRadius = 4 * mark.size
        input.layer?.masksToBounds = true
        addSubview(input)
        field = input
        fitField()
        focusField()
        if editing {
            (input.currentEditor() as? NSTextView)?.selectAll(nil)
        } else {
            (input.currentEditor() as? NSTextView)?.moveToEndOfDocument(nil)
        }
        needsDisplay = true
    }

    func commitText() {
        guard let input = field else { return }
        field = nil
        let text = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if let box = fieldBox {
            fieldBox = nil
            input.removeFromSuperview()
            if marks.indices.contains(box) {
                marks[box].text = text
            }
            if fieldIsEdit, text == fieldOldText {
                _ = history.popLast()
            }
            fieldIsEdit = false
            window?.makeFirstResponder(self)
            needsDisplay = true
            return
        }
        let textColor = input.textColor ?? color
        let origin = typedOrigin(input)
        input.removeFromSuperview()
        if !text.isEmpty {
            if !fieldIsEdit {
                remember()
            }
            marks.append(Mark(tool: .text, start: origin, end: origin, color: textColor, text: text, size: fieldSize, style: fieldStyle))
            selected = marks.count - 1
        }
        fieldIsEdit = false
        window?.makeFirstResponder(self)
        needsDisplay = true
    }

    /// Where the field shows its text, in picture points, so the text stays put once drawn into the picture.
    func typedOrigin(_ input: NSTextField) -> CGPoint {
        let title = input.cell?.titleRect(forBounds: input.bounds) ?? input.bounds
        let lineHeight = NSLayoutManager().defaultLineHeight(for: textFont(fieldSize))
        return CGPoint(
            x: input.frame.minX + title.minX - offset.x,
            y: input.frame.maxY - title.minY - lineHeight - offset.y
        )
    }

    /// Esc while typing drops the change: a new text disappears, an edited one comes back as it was.
    func discardText() {
        guard let input = field else { return }
        field = nil
        input.removeFromSuperview()
        if let box = fieldBox {
            fieldBox = nil
            if marks.indices.contains(box) {
                marks[box].text = fieldOldText
            }
            if fieldIsEdit {
                _ = history.popLast()
            }
            fieldIsEdit = false
            window?.makeFirstResponder(self)
            needsDisplay = true
            return
        }
        if fieldIsEdit, let previous = history.popLast() {
            marks = previous.marks
        }
        fieldIsEdit = false
        window?.makeFirstResponder(self)
        needsDisplay = true
    }
}
