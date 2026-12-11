import AppKit

enum Tool: Int, Codable {
    case select, arrow, rect, text, highlight, counter, spotlight, blur, crop, measure, picker
}

enum TextStyle: Int, Codable {
    case plain, outline, box
}

struct Mark {
    var tool: Tool
    var start: CGPoint
    var end: CGPoint
    var color: NSColor
    var text = ""
    /// Line width and font scale, fixed when the mark is made so it looks the same on screen at any zoom.
    var size: CGFloat = 1
    /// For text, how it is drawn; for a blur, `.box` means a solid cover instead of pixels.
    var style: TextStyle = .plain
}

extension Mark: Codable {
    private enum Keys: String, CodingKey {
        case tool, start, end, color, text, size, style
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Keys.self)
        let rgba = try values.decode([CGFloat].self, forKey: .color)
        let color = rgba.count == 4
            ? NSColor(srgbRed: rgba[0], green: rgba[1], blue: rgba[2], alpha: rgba[3])
            : NSColor.systemRed
        self.init(
            tool: try values.decode(Tool.self, forKey: .tool),
            start: try values.decode(CGPoint.self, forKey: .start),
            end: try values.decode(CGPoint.self, forKey: .end),
            color: color,
            text: try values.decodeIfPresent(String.self, forKey: .text) ?? "",
            size: try values.decodeIfPresent(CGFloat.self, forKey: .size) ?? 1,
            style: try values.decodeIfPresent(TextStyle.self, forKey: .style) ?? .plain
        )
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: Keys.self)
        let rgb = color.usingColorSpace(.sRGB) ?? NSColor.systemRed.usingColorSpace(.sRGB)!
        try values.encode(tool, forKey: .tool)
        try values.encode(start, forKey: .start)
        try values.encode(end, forKey: .end)
        try values.encode([rgb.redComponent, rgb.greenComponent, rgb.blueComponent, rgb.alphaComponent], forKey: .color)
        try values.encode(text, forKey: .text)
        try values.encode(size, forKey: .size)
        try values.encode(style, forKey: .style)
    }
}

func hexColor(_ value: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
        green: CGFloat((value >> 8) & 0xFF) / 255,
        blue: CGFloat(value & 0xFF) / 255,
        alpha: 1
    )
}

/// A gradient around the picture, with padding, rounded corners and a shadow: a screenshot ready for slides.
struct Backdrop: Codable, Equatable {
    var gradient = 0
    /// Padding as a share of the picture's longer side.
    var padding: CGFloat = 0.08
    var ratio = 0

    static let gradients: [(NSColor, NSColor)] = [
        (hexColor(0x7F5AF0), hexColor(0xF25F9C)),
        (hexColor(0x3A7BD5), hexColor(0x00D2FF)),
        (hexColor(0xF7971E), hexColor(0xFF5E62)),
        (hexColor(0x11998E), hexColor(0x38EF7D)),
        (hexColor(0xFAD961), hexColor(0xF76B1C)),
        (hexColor(0x141E30), hexColor(0x243B55)),
        (hexColor(0x232526), hexColor(0x414345)),
        (hexColor(0xE0E5EC), hexColor(0xF8FAFC)),
    ]
    static let ratios: [CGFloat?] = [nil, 16.0 / 9.0, 4.0 / 3.0, 1]
    static let ratioNames = ["Auto", "16:9", "4:3", "1:1"]

    var colors: (NSColor, NSColor) {
        Backdrop.gradients[min(max(gradient, 0), Backdrop.gradients.count - 1)]
    }

    var aspect: CGFloat? {
        Backdrop.ratios.indices.contains(ratio) ? Backdrop.ratios[ratio] : nil
    }
}

/// Everything about an edit that can be saved and opened again later.
struct EditState: Codable {
    var marks: [Mark]
    var crop: CGRect
    var backdrop: Backdrop?
}

extension Mark {
    /// The same mark drawn from the other end.
    var swapped: Mark {
        var result = self
        result.start = end
        result.end = start
        return result
    }
}
