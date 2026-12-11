import AppKit

extension Canvas {
    // MARK: Output

    var isTyping: Bool {
        field != nil
    }

    var typedText: String? {
        field?.stringValue
    }

    func rendered() -> NSImage {
        commitText()
        return drawn()
    }

    /// The picture with what is being typed drawn in, leaving the field open.
    func preview() -> NSImage {
        guard let input = field else { return drawn() }
        let kept = marks
        defer { marks = kept }
        let text = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if let box = fieldBox, marks.indices.contains(box) {
            marks[box].text = text
        } else if fieldBox == nil, !text.isEmpty {
            let origin = typedOrigin(input)
            marks.append(Mark(tool: .text, start: origin, end: origin, color: input.textColor ?? color, text: text, size: fieldSize, style: fieldStyle))
        }
        return drawn()
    }

    func drawn() -> NSImage {
        let width = Int((bounds.width * pixelFactor).rounded())
        let height = Int((bounds.height * pixelFactor).rounded())
        guard width > 0, height > 0, let context = bitmapContext(width: width, height: height, space: image.cgImage?.colorSpace) else {
            return image
        }
        context.scaleBy(x: pixelFactor, y: pixelFactor)
        rendering = true
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        paint()
        NSGraphicsContext.restoreGraphicsState()
        rendering = false
        guard let output = context.makeImage() else { return image }
        return NSImage(cgImage: output, size: bounds.size)
    }
}
