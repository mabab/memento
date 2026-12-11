import AppKit

final class ColorDots: NSView {
    let colors: [NSColor]
    var onChange: ((NSColor) -> Void)?
    private(set) var selected = 0
    private let diameter: CGFloat = 16
    private let gap: CGFloat = 9

    init(colors: [NSColor]) {
        self.colors = colors
        super.init(frame: .zero)
        setFrameSize(intrinsicContentSize)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: CGFloat(colors.count) * (diameter + gap) + 6, height: 28)
    }

    private func dot(_ index: Int) -> NSRect {
        NSRect(x: 6 + CGFloat(index) * (diameter + gap), y: (bounds.height - diameter) / 2, width: diameter, height: diameter)
    }

    override func draw(_ dirtyRect: NSRect) {
        for (index, color) in colors.enumerated() {
            let rect = dot(index)
            color.setFill()
            let circle = NSBezierPath(ovalIn: rect)
            circle.fill()
            NSColor.separatorColor.setStroke()
            circle.lineWidth = 1
            circle.stroke()
            if index == selected {
                let ring = NSBezierPath(ovalIn: rect.insetBy(dx: -3.5, dy: -3.5))
                ring.lineWidth = 2
                NSColor.labelColor.setStroke()
                ring.stroke()
            }
        }
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let index = Int((p.x - 6 + gap / 2) / (diameter + gap))
        select(index)
    }

    func select(_ index: Int) {
        guard colors.indices.contains(index) else { return }
        selected = index
        needsDisplay = true
        onChange?(colors[index])
    }

    /// Shows a colour as chosen without applying it, when a mark is selected.
    func show(_ color: NSColor) {
        guard let index = colors.firstIndex(where: { $0.isEqual(color) }) else { return }
        selected = index
        needsDisplay = true
    }
}
