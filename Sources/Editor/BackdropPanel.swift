import AppKit

final class GradientSwatches: NSView {
    /// 0 is no background, then the gradients in order.
    var selected = 0 {
        didSet { needsDisplay = true }
    }
    var onChange: ((Int) -> Void)?
    private let side: CGFloat = 24
    private let gap: CGFloat = 8

    private var count: Int {
        Backdrop.gradients.count + 1
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: CGFloat(count) * (side + gap) - gap + 8, height: side + 8)
    }

    private func cell(_ index: Int) -> NSRect {
        NSRect(x: 4 + CGFloat(index) * (side + gap), y: 4, width: side, height: side)
    }

    override func draw(_ dirtyRect: NSRect) {
        for index in 0..<count {
            let rect = cell(index)
            let shape = NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6)
            if index == 0 {
                NSColor.controlBackgroundColor.setFill()
                shape.fill()
                let slash = NSBezierPath()
                slash.move(to: NSPoint(x: rect.minX + 6, y: rect.minY + 6))
                slash.line(to: NSPoint(x: rect.maxX - 6, y: rect.maxY - 6))
                slash.lineWidth = 1.5
                NSColor.systemRed.setStroke()
                slash.stroke()
            } else {
                let colors = Backdrop.gradients[index - 1]
                NSGradient(starting: colors.0, ending: colors.1)?.draw(in: shape, angle: -45)
            }
            shape.lineWidth = 1
            NSColor.separatorColor.setStroke()
            shape.stroke()
            if index == selected {
                let ring = NSBezierPath(roundedRect: rect.insetBy(dx: -3, dy: -3), xRadius: 8, yRadius: 8)
                ring.lineWidth = 2
                NSColor.controlAccentColor.setStroke()
                ring.stroke()
            }
        }
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let index = Int((p.x - 4 + gap / 2) / (side + gap))
        guard (0..<count).contains(index) else { return }
        selected = index
        onChange?(index)
    }
}

final class BackdropController: NSViewController {
    private let onChange: (Backdrop?) -> Void
    private var settings: Backdrop
    private var enabled: Bool
    private let swatches = GradientSwatches()
    private let padding = NSSlider(value: 0.08, minValue: 0, maxValue: 0.25, target: nil, action: nil)
    private let ratio = NSSegmentedControl(labels: Backdrop.ratioNames.map { tr($0) }, trackingMode: .selectOne, target: nil, action: nil)

    init(current: Backdrop?, onChange: @escaping (Backdrop?) -> Void) {
        settings = current ?? Backdrop()
        enabled = current != nil
        self.onChange = onChange
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func loadView() {
        swatches.selected = enabled ? settings.gradient + 1 : 0
        swatches.onChange = { [weak self] index in
            self?.pick(index)
        }
        padding.doubleValue = Double(settings.padding)
        padding.isContinuous = true
        padding.target = self
        padding.action = #selector(changed)
        ratio.selectedSegment = settings.ratio
        ratio.target = self
        ratio.action = #selector(changed)

        let grid = NSGridView(views: [
            [label("Background"), swatches],
            [label("Padding"), padding],
            [label("Shape"), ratio],
        ])
        grid.rowSpacing = 14
        grid.columnSpacing = 12
        grid.yPlacement = .center
        grid.column(at: 0).xPlacement = .trailing
        grid.translatesAutoresizingMaskIntoConstraints = false
        padding.widthAnchor.constraint(greaterThanOrEqualToConstant: 220).isActive = true

        let container = NSView()
        container.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            grid.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            grid.topAnchor.constraint(equalTo: container.topAnchor, constant: 16),
            grid.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -16),
        ])
        view = container
        preferredContentSize = container.fittingSize
    }

    private func label(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: tr(text))
        field.textColor = .secondaryLabelColor
        return field
    }

    private func pick(_ index: Int) {
        enabled = index > 0
        if index > 0 {
            settings.gradient = index - 1
        }
        publish()
    }

    /// Moving the padding or the shape turns the background on.
    @objc private func changed() {
        settings.padding = CGFloat(padding.doubleValue)
        settings.ratio = max(0, ratio.selectedSegment)
        if !enabled {
            enabled = true
            swatches.selected = settings.gradient + 1
        }
        publish()
    }

    private func publish() {
        onChange(enabled ? settings : nil)
    }
}
