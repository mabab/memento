import AppKit

/// A round switch for a recording source: white when on, dim and struck through when off.
final class SourceToggle: NSButton {
    private let onSymbol: String
    private let offSymbol: String
    private let tip: String

    var isOn = true {
        didSet { refresh() }
    }

    init(on: String, off: String, tip: String) {
        onSymbol = on
        offSymbol = off
        self.tip = tip
        super.init(frame: NSRect(x: 0, y: 0, width: 38, height: 38))
        isBordered = false
        title = ""
        imagePosition = .imageOnly
        wantsLayer = true
        layer?.cornerRadius = 19
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 38).isActive = true
        heightAnchor.constraint(equalToConstant: 38).isActive = true
        refresh()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // The size set by constraints is the whole round shape.
    override var alignmentRectInsets: NSEdgeInsets { NSEdgeInsetsZero }

    override var isEnabled: Bool {
        didSet { alphaValue = isEnabled ? 1 : 0.5 }
    }

    private func refresh() {
        image = symbol(isOn ? onSymbol : offSymbol, tip, size: 15)
        contentTintColor = isOn ? .black : NSColor.white.withAlphaComponent(0.75)
        layer?.backgroundColor = (isOn ? NSColor.white : NSColor.white.withAlphaComponent(0.14)).cgColor
        toolTip = tr(isOn ? "%@: on" : "%@: off", tr(tip))
        setAccessibilityLabel(toolTip)
    }
}

/// A filled capsule button for dark panels.
final class CapsuleButton: NSButton {
    init(title: String, symbol name: String?, fill: NSColor, target: AnyObject?, action: Selector) {
        super.init(frame: .zero)
        self.target = target
        self.action = action
        isBordered = false
        wantsLayer = true
        layer?.backgroundColor = fill.cgColor
        layer?.cornerRadius = 18
        contentTintColor = .white
        if let name {
            image = symbol(name, title.isEmpty ? name : title, size: 13)
            imagePosition = title.isEmpty ? .imageOnly : .imageLeading
            imageHugsTitle = true
        }
        attributedTitle = NSAttributedString(string: title.isEmpty ? "" : " " + title, attributes: [
            .foregroundColor: NSColor.white,
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
        ])
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: 36).isActive = true
        widthAnchor.constraint(equalToConstant: max(36, ceil(intrinsicContentSize.width) + (title.isEmpty ? 0 : 30))).isActive = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override var alignmentRectInsets: NSEdgeInsets { NSEdgeInsetsZero }

    override var isEnabled: Bool {
        didSet { alphaValue = isEnabled ? 1 : 0.5 }
    }
}
