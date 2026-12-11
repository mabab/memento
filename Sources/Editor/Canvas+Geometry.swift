import AppKit
import Vision

extension Canvas {
    // MARK: Geometry

    func rect(of mark: Mark) -> NSRect {
        NSRect(
            x: min(mark.start.x, mark.end.x),
            y: min(mark.start.y, mark.end.y),
            width: abs(mark.end.x - mark.start.x),
            height: abs(mark.end.y - mark.start.y)
        )
    }

    func counterRect(_ mark: Mark) -> NSRect {
        let radius = 14 * mark.size
        return NSRect(x: mark.start.x - radius, y: mark.start.y - radius, width: radius * 2, height: radius * 2)
    }

    func measureLabel(_ mark: Mark) -> String {
        let width = Int((abs(mark.end.x - mark.start.x) * pixelFactor).rounded())
        let height = Int((abs(mark.end.y - mark.start.y) * pixelFactor).rounded())
        if height == 0 { return "\(width) px" }
        if width == 0 { return "\(height) px" }
        return "\(width) × \(height)"
    }

    func measureAttributes(_ mark: Mark) -> [NSAttributedString.Key: Any] {
        [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 13 * mark.size, weight: .semibold),
            .foregroundColor: contrast(to: mark.color),
        ]
    }

    func measureLabelRect(_ mark: Mark) -> NSRect {
        let r = rect(of: mark)
        let text = (measureLabel(mark) as NSString).size(withAttributes: measureAttributes(mark))
        let size = NSSize(width: text.width + 14 * mark.size, height: text.height + 6 * mark.size)
        if r.width < 0.5 {
            return NSRect(x: r.maxX + 10 * mark.size, y: r.midY - size.height / 2, width: size.width, height: size.height)
        }
        if r.height < 0.5 {
            return NSRect(x: r.midX - size.width / 2, y: r.maxY + 10 * mark.size, width: size.width, height: size.height)
        }
        if r.width > size.width + 8 * mark.size, r.height > size.height + 8 * mark.size {
            return NSRect(x: r.midX - size.width / 2, y: r.midY - size.height / 2, width: size.width, height: size.height)
        }
        return NSRect(x: r.midX - size.width / 2, y: r.maxY + 6 * mark.size, width: size.width, height: size.height)
    }

    func textFont(_ size: CGFloat) -> NSFont {
        NSFont.systemFont(ofSize: 22 * size, weight: .bold)
    }

    func contrast(to color: NSColor) -> NSColor {
        let rgb = color.usingColorSpace(.sRGB) ?? color
        let luminance = 0.299 * rgb.redComponent + 0.587 * rgb.greenComponent + 0.114 * rgb.blueComponent
        return luminance > 0.6 ? .black : .white
    }

    func textAttributes(_ color: NSColor, size: CGFloat, style: TextStyle) -> [NSAttributedString.Key: Any] {
        var attributes: [NSAttributedString.Key: Any] = [.font: textFont(size), .foregroundColor: color]
        switch style {
        case .plain:
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.45)
            shadow.shadowBlurRadius = 3 * size
            attributes[.shadow] = shadow
        case .outline:
            attributes[.strokeColor] = contrast(to: color)
            attributes[.strokeWidth] = -5.0
        case .box:
            attributes[.foregroundColor] = contrast(to: color)
        }
        return attributes
    }

    func textBounds(_ mark: Mark) -> NSRect {
        let size = (mark.text as NSString).size(withAttributes: textAttributes(mark.color, size: mark.size, style: mark.style))
        let rect = NSRect(origin: mark.start, size: size)
        return mark.style == .box ? rect.insetBy(dx: -8 * mark.size, dy: -3 * mark.size) : rect
    }

    func commentFont(_ size: CGFloat) -> NSFont {
        NSFont.systemFont(ofSize: 15 * size, weight: .semibold)
    }

    /// The plate with a box's comment: on the box's top-left corner, below the box when there is no room above,
    /// inside it when there is none below either.
    func commentRect(_ mark: Mark, text: String? = nil) -> NSRect {
        let label = ((text ?? mark.text) as NSString).size(withAttributes: [.font: commentFont(mark.size)])
        let size = NSSize(width: ceil(label.width) + 16 * mark.size, height: ceil(label.height) + 6 * mark.size)
        if mark.tool == .counter {
            // A step's caption sits to the right of its circle, or to the left at the picture's edge.
            let circle = counterRect(mark)
            var x = circle.maxX + 4 * mark.size
            let left = circle.minX - 4 * mark.size - size.width
            if x + size.width > crop.maxX, left >= crop.minX {
                x = left
            }
            return NSRect(x: x, y: circle.midY - size.height / 2, width: size.width, height: size.height)
        }
        let r = rect(of: mark)
        let edge = lineWidth * mark.size / 2
        var origin = NSPoint(x: r.minX - edge, y: r.maxY + edge)
        if origin.y + size.height > crop.maxY {
            origin.y = r.minY - edge - size.height
            if origin.y < crop.minY {
                origin.y = r.maxY - edge - size.height
            }
        }
        origin.x = max(crop.minX, min(origin.x, crop.maxX - size.width))
        return NSRect(origin: origin, size: size)
    }

    func paintComment(_ mark: Mark) {
        let plate = commentRect(mark)
        mark.color.setFill()
        NSBezierPath(roundedRect: plate, xRadius: 4 * mark.size, yRadius: 4 * mark.size).fill()
        let attributes: [NSAttributedString.Key: Any] = [.font: commentFont(mark.size), .foregroundColor: contrast(to: mark.color)]
        (mark.text as NSString).draw(at: NSPoint(x: plate.minX + 8 * mark.size, y: plate.minY + 3 * mark.size), withAttributes: attributes)
    }

    func bounds(of mark: Mark) -> NSRect {
        switch mark.tool {
        case .text:
            return textBounds(mark)
        case .rect where !mark.text.isEmpty:
            return rect(of: mark).union(commentRect(mark))
        case .arrow:
            let pad = lineWidth * mark.size
            return rect(of: mark).insetBy(dx: -pad, dy: -pad)
        case .counter where !mark.text.isEmpty:
            return counterRect(mark).union(commentRect(mark))
        case .counter:
            return counterRect(mark)
        case .measure:
            return rect(of: mark).union(measureLabelRect(mark))
        default:
            return rect(of: mark)
        }
    }

    func handles(of mark: Mark) -> [CGPoint] {
        switch mark.tool {
        case .arrow, .measure:
            return [mark.start, mark.end]
        case .rect, .blur, .highlight, .spotlight:
            let r = rect(of: mark)
            return [
                CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY),
                CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY),
            ]
        default:
            return []
        }
    }

    private func distance(_ p: CGPoint, toSegment a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let lengthSquared = dx * dx + dy * dy
        guard lengthSquared > 0 else { return hypot(p.x - a.x, p.y - a.y) }
        let t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / lengthSquared))
        return hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy))
    }

    /// The topmost mark under the point. Boxes are grabbed by their edge, so one can still draw inside them;
    /// with the Select tool any part counts.
    func hitMark(_ p: CGPoint) -> Int? {
        let tolerance = 8 / magnification
        let anywhere = tool == .select
        func edge(_ r: NSRect) -> Bool {
            let outer = r.insetBy(dx: -tolerance, dy: -tolerance)
            let inner = r.insetBy(dx: tolerance, dy: tolerance)
            return outer.contains(p) && (anywhere || !inner.contains(p))
        }
        for index in marks.indices.reversed() {
            let mark = marks[index]
            switch mark.tool {
            case .arrow:
                if distance(p, toSegment: mark.start, mark.end) <= max(tolerance, lineWidth * mark.size) { return index }
            case .rect:
                if edge(rect(of: mark)) || (!mark.text.isEmpty && commentRect(mark).contains(p)) { return index }
            case .blur, .highlight, .spotlight:
                if edge(rect(of: mark)) { return index }
            case .text:
                if textBounds(mark).insetBy(dx: -4, dy: -4).contains(p) { return index }
            case .counter:
                if counterRect(mark).insetBy(dx: -tolerance / 2, dy: -tolerance / 2).contains(p) { return index }
                if !mark.text.isEmpty, commentRect(mark).contains(p) { return index }
            case .measure:
                let r = rect(of: mark)
                let onLine = (r.width < 0.5 || r.height < 0.5)
                    ? distance(p, toSegment: mark.start, mark.end) <= tolerance
                    : edge(r)
                if onLine || measureLabelRect(mark).contains(p) { return index }
            case .select, .crop, .picker:
                break
            }
        }
        return nil
    }

    func hitHandle(_ p: CGPoint) -> Int? {
        guard let selected, marks.indices.contains(selected) else { return nil }
        let tolerance = 10 / magnification
        return handles(of: marks[selected]).firstIndex { hypot($0.x - p.x, $0.y - p.y) <= tolerance }
    }

    /// The mouse in picture points, kept inside the view.
    func point(_ event: NSEvent) -> CGPoint {
        let p = convert(event.locationInWindow, from: nil)
        return CGPoint(x: min(max(p.x, 0), bounds.width) - offset.x, y: min(max(p.y, 0), bounds.height) - offset.y)
    }

    // MARK: Smart shapes

    /// How a mark being drawn ends up: a highlight sits on a line of text, a ruler snaps straight.
    func adjusted(_ mark: Mark) -> Mark {
        switch mark.tool {
        case .highlight: return snapHighlight(mark)
        case .measure: return snapMeasure(mark)
        default: return mark
        }
    }

    /// A flat stroke becomes a band as tall as the line of text under it; a tall drag stays a free box.
    private func snapHighlight(_ mark: Mark) -> Mark {
        let r = rect(of: mark)
        guard r.height <= 14 / magnification else { return mark }
        let y = mark.start.y
        let line = textLines
            .filter { $0.minY - 2 <= y && y <= $0.maxY + 2 && $0.maxX >= r.minX && $0.minX <= r.maxX }
            .min { $0.height < $1.height }
        var result = mark
        if let line {
            let pad = line.height * 0.15
            result.start = CGPoint(x: r.minX, y: line.minY - pad)
            result.end = CGPoint(x: r.maxX, y: line.maxY + pad)
        } else {
            let half = 11 * mark.size
            result.start = CGPoint(x: r.minX, y: y - half)
            result.end = CGPoint(x: r.maxX, y: y + half)
        }
        return result
    }

    func snapMeasure(_ mark: Mark) -> Mark {
        var result = mark
        let threshold = 8 / magnification
        if abs(mark.end.y - mark.start.y) < threshold {
            result.end.y = mark.start.y
        } else if abs(mark.end.x - mark.start.x) < threshold {
            result.end.x = mark.start.x
        }
        return result
    }

    func findTextLines() {
        guard let cg = image.cgImage else { return }
        let size = image.size
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .fast
            request.usesLanguageCorrection = false
            try? VNImageRequestHandler(cgImage: cg).perform([request])
            let lines = (request.results ?? []).map { observation -> NSRect in
                let box = observation.boundingBox
                return NSRect(x: box.minX * size.width, y: box.minY * size.height, width: box.width * size.width, height: box.height * size.height)
            }
            DispatchQueue.main.async {
                self?.textLines = lines
            }
        }
    }
}
