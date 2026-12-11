import AppKit

final class PinPanel: NSPanel {
    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        close()
    }
}

final class PinView: NSImageView, NSSharingServicePickerDelegate {
    private let bar = HUD(frame: .zero, radius: 10)
    private var tracking: NSTrackingArea?

    override init(frame: NSRect) {
        super.init(frame: frame)
        let buttons = [
            barButton("doc.on.doc", "Copy", #selector(copyImage)),
            barButton("text.viewfinder", "Copy text", #selector(copyText)),
            barButton("qrcode.viewfinder", "Read QR code", #selector(readCode)),
            barButton("pencil.tip", "Edit", #selector(editImage)),
            barButton("square.and.arrow.down", "Save", #selector(saveImage)),
            barButton("square.and.arrow.up", "Share", #selector(shareImage(_:))),
            barButton("xmark", "Close", #selector(closePin)),
        ]
        let stack = NSStackView(views: buttons)
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 3, left: 4, bottom: 3, right: 4)
        bar.frame = NSRect(origin: .zero, size: stack.fittingSize)
        stack.frame = bar.bounds
        bar.addSubview(stack)
        bar.alphaValue = 0
        addSubview(bar)
        placeBar()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private func barButton(_ name: String, _ tip: String, _ action: Selector) -> NSButton {
        let button = NSButton(image: symbol(name, tip), target: self, action: action)
        button.isBordered = false
        button.contentTintColor = .white
        button.toolTip = tr(tip)
        button.widthAnchor.constraint(equalToConstant: 28).isActive = true
        button.heightAnchor.constraint(equalToConstant: 26).isActive = true
        return button
    }

    private func placeBar() {
        bar.setFrameOrigin(NSPoint(x: max(6, bounds.maxX - bar.frame.width - 8), y: bounds.maxY - bar.frame.height - 8))
    }

    override func resizeSubviews(withOldSize oldSize: NSSize) {
        super.resizeSubviews(withOldSize: oldSize)
        placeBar()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        bar.animator().alphaValue = 1
    }

    override func mouseExited(with event: NSEvent) {
        bar.animator().alphaValue = 0
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            window?.close()
            return
        }
        window?.performDrag(with: event)
    }

    override func scrollWheel(with event: NSEvent) {
        guard let window, let image else { return }
        let step: CGFloat = event.hasPreciseScrollingDeltas ? 0.005 : 0.05
        let factor = 1 + event.scrollingDeltaY * step
        var frame = window.frame
        let width = max(80, min(frame.width * factor, image.size.width * 4))
        let height = width * image.size.height / image.size.width
        frame.origin.x += (frame.width - width) / 2
        frame.origin.y += (frame.height - height) / 2
        frame.size = NSSize(width: width, height: height)
        window.setFrame(frame, display: true)
    }

    override func keyDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "c" {
            copyImage()
            return
        }
        super.keyDown(with: event)
    }

    private var menuPoint: NSPoint = .zero

    override func menu(for event: NSEvent) -> NSMenu? {
        menuPoint = convert(event.locationInWindow, from: nil)
        let menu = NSMenu()
        menu.add("Copy", "doc.on.doc", #selector(copyImage), target: self)
        menu.add("Copy Text", "text.viewfinder", #selector(copyText), target: self)
        menu.add("Read QR Code", "qrcode.viewfinder", #selector(readCode), target: self)
        menu.addItem(.separator())
        menu.add("Edit", "pencil.tip", #selector(editImage), target: self)
        menu.add("Save", "square.and.arrow.down", #selector(saveImage), target: self)
        menu.add("Share…", "square.and.arrow.up", #selector(shareFromMenu), target: self)
        menu.addItem(.separator())
        menu.add("Close", "xmark", #selector(closePin), target: self)
        return menu
    }

    @objc private func shareFromMenu() {
        guard let image, let file = Storage.shareFile(image) else { return }
        let picker = NSSharingServicePicker(items: [file])
        picker.delegate = self
        picker.show(relativeTo: NSRect(origin: menuPoint, size: NSSize(width: 1, height: 1)), of: self, preferredEdge: .minY)
    }

    @objc private func copyImage() {
        guard let image else { return }
        Clipboard.copy(image)
        Toast.show("Copied")
    }

    @objc private func editImage() {
        guard let image else { return }
        Editor(image: image).show()
        window?.close()
    }

    @objc private func copyText() {
        guard let image else { return }
        OCR.copyText(from: image)
    }

    @objc func readCode() {
        guard let image else { return }
        Codes.copy(from: image)
    }

    @objc private func saveImage() {
        guard let image else { return }
        Storage.saveWithToast(image)
    }

    @objc private func shareImage(_ sender: NSButton) {
        guard let image, let file = Storage.shareFile(image) else { return }
        let picker = NSSharingServicePicker(items: [file])
        picker.delegate = self
        picker.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
    }

    func sharingServicePicker(
        _ sharingServicePicker: NSSharingServicePicker,
        sharingServicesForItems items: [Any],
        proposedSharingServices proposedServices: [NSSharingService]
    ) -> [NSSharingService] {
        QuickShare.services(for: items, adding: proposedServices)
    }

    @objc private func closePin() {
        window?.close()
    }
}

enum Pin {
    static func show(_ image: NSImage) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens[0]
        let visible = screen.visibleFrame

        let fit = min(1, visible.width * 0.6 / image.size.width, visible.height * 0.6 / image.size.height)
        let size = NSSize(width: image.size.width * fit, height: image.size.height * fit)
        let x = min(max(mouse.x - size.width / 2, visible.minX), visible.maxX - size.width)
        let y = min(max(mouse.y - size.height / 2, visible.minY), visible.maxY - size.height)

        let panel = PinPanel(
            contentRect: NSRect(origin: NSPoint(x: x, y: y), size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let view = PinView(frame: NSRect(origin: .zero, size: size))
        view.image = image
        view.imageScaling = .scaleAxesIndependently
        view.autoresizingMask = [.width, .height]
        view.wantsLayer = true
        view.layer?.borderWidth = 1
        view.layer?.borderColor = NSColor.black.withAlphaComponent(0.2).cgColor
        panel.contentView = view

        WindowKeeper.keep(panel)
        panel.orderFrontRegardless()
    }
}
