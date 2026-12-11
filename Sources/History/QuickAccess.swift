import AppKit

final class QuickPanel: NSPanel {
    override var canBecomeKey: Bool { false }
}

/// Answers the first click, though the panel it sits in never becomes key.
final class FirstClickButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// The thumbnail left in the corner after a capture or a recording: click to edit or play, drag it into any
/// app, or use its buttons.
final class QuickCard: NSView, NSDraggingSource, NSSharingServicePickerDelegate {
    enum Content {
        case image(NSImage, History.Record?)
        case video(URL, duration: Double)
    }

    let content: Content
    var onClose: (() -> Void)?
    private let poster: NSImage?
    private let bar = HUD(frame: .zero, radius: 9)
    private let closeBadge = HUD(frame: NSRect(x: 0, y: 0, width: 24, height: 24), radius: 12)
    private var tracking: NSTrackingArea?
    private var downEvent: NSEvent?
    private var hideWork: DispatchWorkItem?
    private var closed = false
    private var menuOpen = false

    private var isVideo: Bool {
        if case .video = content { return true }
        return false
    }

    init(content: Content, poster: NSImage?, size: NSSize) {
        self.content = content
        self.poster = poster
        super.init(frame: NSRect(origin: .zero, size: size))
        wantsLayer = true
        layer?.cornerRadius = 12
        layer?.masksToBounds = true
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.white.withAlphaComponent(0.3).cgColor

        let buttons: [NSButton]
        switch content {
        case .image:
            buttons = [
                barButton("doc.on.doc", "Copy", #selector(copyContent)),
                barButton("square.and.arrow.down", "Save to Pictures/Memento", #selector(saveImage)),
                barButton("pin", "Pin on top", #selector(pinImage)),
                barButton("square.and.arrow.up", "Share", #selector(shareContent(_:))),
                barButton("link", "Copy a link", #selector(chooseLink(_:))),
                barButton("pencil.tip", "Edit", #selector(open)),
            ]
        case .video:
            buttons = [
                barButton("doc.on.doc", "Copy the video file", #selector(copyContent)),
                barButton("folder", "Show in Finder", #selector(showInFinder)),
                barButton("square.and.arrow.up", "Share", #selector(shareContent(_:))),
                barButton("link", "Copy a link", #selector(chooseLink(_:))),
                barButton("trash", "Move to Trash", #selector(trashVideo)),
            ]
        }
        let stack = NSStackView(views: buttons)
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 3, left: 4, bottom: 3, right: 4)
        bar.frame = NSRect(origin: .zero, size: stack.fittingSize)
        stack.frame = bar.bounds
        bar.addSubview(stack)
        bar.setFrameOrigin(NSPoint(x: ((size.width - bar.frame.width) / 2).rounded(), y: 8))
        bar.alphaValue = 0
        addSubview(bar)

        let close = FirstClickButton(image: symbol("xmark", "Close", size: 11), target: self, action: #selector(dismiss))
        close.isBordered = false
        close.contentTintColor = .white
        close.toolTip = tr("Close")
        close.frame = closeBadge.bounds
        closeBadge.addSubview(close)
        closeBadge.setFrameOrigin(NSPoint(x: 7, y: size.height - 31))
        closeBadge.alphaValue = 0
        addSubview(closeBadge)

        scheduleHide(after: isVideo ? 20 : 10)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private func barButton(_ name: String, _ tip: String, _ action: Selector) -> NSButton {
        let button = FirstClickButton(image: symbol(name, tip), target: self, action: action)
        button.isBordered = false
        button.contentTintColor = .white
        button.toolTip = tr(tip)
        button.widthAnchor.constraint(equalToConstant: 30).isActive = true
        button.heightAnchor.constraint(equalToConstant: 26).isActive = true
        return button
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        bounds.fill()
        if let poster, poster.size.width > 0, poster.size.height > 0 {
            // Fill the card; a tall picture shows its top.
            let scale = max(bounds.width / poster.size.width, bounds.height / poster.size.height)
            let drawn = NSSize(width: poster.size.width * scale, height: poster.size.height * scale)
            let origin = NSPoint(x: (bounds.width - drawn.width) / 2, y: bounds.height - drawn.height)
            poster.draw(in: NSRect(origin: origin, size: drawn))
        }
        guard case .video(_, let duration) = content else { return }
        let play = symbol("play.circle.fill", "Play", size: 40)
        let tinted = play.withSymbolConfiguration(.init(paletteColors: [.black.withAlphaComponent(0.55), .white])) ?? play
        tinted.draw(in: NSRect(x: bounds.midX - 22, y: bounds.midY - 22, width: 44, height: 44))
        let seconds = Int(duration.rounded())
        let label = String(format: "%d:%02d", seconds / 60, seconds % 60) as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold),
            .foregroundColor: NSColor.white,
        ]
        let size = label.size(withAttributes: attributes)
        let pill = NSRect(x: bounds.maxX - size.width - 18, y: bounds.maxY - size.height - 14, width: size.width + 10, height: size.height + 4)
        NSColor.black.withAlphaComponent(0.6).setFill()
        NSBezierPath(roundedRect: pill, xRadius: pill.height / 2, yRadius: pill.height / 2).fill()
        label.draw(at: NSPoint(x: pill.minX + 5, y: pill.minY + 2), withAttributes: attributes)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        hideWork?.cancel()
        bar.animator().alphaValue = 1
        closeBadge.animator().alphaValue = 1
    }

    override func mouseExited(with event: NSEvent) {
        guard !menuOpen else { return }
        fadeOut()
    }

    private func fadeOut() {
        bar.animator().alphaValue = 0
        closeBadge.animator().alphaValue = 0
        scheduleHide(after: isVideo ? 10 : 5)
    }

    private func scheduleHide(after seconds: Double) {
        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.dismiss()
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    /// The file this card stands for: the video itself, or the picture written out as a PNG.
    private func file() -> URL? {
        switch content {
        case .image(let image, _): return Storage.shareFile(image)
        case .video(let url, _): return url
        }
    }

    override func mouseDown(with event: NSEvent) {
        downEvent = event
    }

    override func mouseDragged(with event: NSEvent) {
        guard let down = downEvent else { return }
        let dx = event.locationInWindow.x - down.locationInWindow.x
        let dy = event.locationInWindow.y - down.locationInWindow.y
        guard hypot(dx, dy) > 4 else { return }
        downEvent = nil
        guard let file = file() else { return }
        let item = NSDraggingItem(pasteboardWriter: file as NSURL)
        item.setDraggingFrame(bounds, contents: poster ?? NSImage(size: bounds.size))
        beginDraggingSession(with: [item], event: down, source: self)
    }

    override func mouseUp(with event: NSEvent) {
        guard downEvent != nil else { return }
        downEvent = nil
        open()
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        .copy
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        if operation != [] {
            dismiss()
        }
    }

    /// A picture opens in the editor, a video in the player.
    @objc private func open() {
        switch content {
        case .image(let image, let record):
            Editor(image: image, record: record, state: record.flatMap(History.state)).show()
        case .video(let url, _):
            NSWorkspace.shared.open(url)
        }
        dismiss()
    }

    @objc private func copyContent() {
        switch content {
        case .image(let image, _):
            Clipboard.copy(image)
            Toast.show("Copied")
        case .video(let url, _):
            Clipboard.copyFile(url)
            Toast.show("Video copied: paste it into Slack or Telegram", symbol: "film")
        }
        dismiss()
    }

    /// The card stays while the menu is open, and hides as usual after it closes.
    @objc private func chooseLink(_ sender: NSButton) {
        hideWork?.cancel()
        menuOpen = true
        let menu = CloudLinks.menu(target: self, action: #selector(copyLink(_:)))
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
        menuOpen = false
        let pointer = convert(window?.mouseLocationOutsideOfEventStream ?? .zero, from: nil)
        if !closed, !bounds.contains(pointer) {
            fadeOut()
        }
    }

    @objc private func copyLink(_ sender: NSMenuItem) {
        guard let file = file() else { return }
        CloudLinks.copyLink(for: file, kind: CloudLinks.kind(of: sender))
        dismiss()
    }

    @objc private func saveImage() {
        guard case .image(let image, _) = content else { return }
        Storage.saveWithToast(image)
        dismiss()
    }

    @objc private func pinImage() {
        guard case .image(let image, _) = content else { return }
        Pin.show(image)
        dismiss()
    }

    @objc private func showInFinder() {
        guard case .video(let url, _) = content else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
        dismiss()
    }

    @objc private func trashVideo() {
        guard case .video(let url, _) = content else { return }
        do {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            Toast.show("Video moved to Trash", symbol: "trash")
        } catch {
            Toast.show("Could not move the video to Trash", symbol: "exclamationmark.triangle")
        }
        dismiss()
    }

    @objc private func shareContent(_ sender: NSButton) {
        hideWork?.cancel()
        guard let file = file() else { return }
        let picker = NSSharingServicePicker(items: [file])
        picker.delegate = self
        picker.show(relativeTo: sender.bounds, of: sender, preferredEdge: .maxY)
    }

    func sharingServicePicker(
        _ sharingServicePicker: NSSharingServicePicker,
        sharingServicesForItems items: [Any],
        proposedSharingServices proposedServices: [NSSharingService]
    ) -> [NSSharingService] {
        QuickShare.services(for: items, adding: proposedServices)
    }

    func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker, didChoose service: NSSharingService?) {
        if service != nil {
            dismiss()
        } else {
            scheduleHide(after: 5)
        }
    }

    @objc func dismiss() {
        guard !closed else { return }
        closed = true
        hideWork?.cancel()
        onClose?()
    }
}

enum QuickAccess {
    private static var panels: [NSPanel] = []

    static func show(_ image: NSImage, record: History.Record?) {
        let fit = min(260 / max(image.size.width, 1), 170 / max(image.size.height, 1))
        let size = NSSize(
            width: min(260, max(210, (image.size.width * fit).rounded())),
            height: min(170, max(120, (image.size.height * fit).rounded()))
        )
        present(QuickCard(content: .image(image, record), poster: image, size: size))
    }

    static func showVideo(_ url: URL, poster: NSImage?, duration: Double) {
        var size = NSSize(width: 260, height: 160)
        if let poster, poster.size.width > 0 {
            size.height = min(200, max(120, (260 * poster.size.height / poster.size.width).rounded()))
        }
        present(QuickCard(content: .video(url, duration: duration), poster: poster, size: size))
    }

    private static func present(_ card: QuickCard) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens[0]
        let panel = QuickPanel(contentRect: NSRect(origin: .zero, size: card.frame.size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        card.onClose = { [weak panel] in
            guard let panel else { return }
            dismiss(panel)
        }
        panel.contentView = card
        panels.append(panel)
        if panels.count > 4, let oldest = panels.first {
            (oldest.contentView as? QuickCard)?.dismiss()
        }
        place(on: screen)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.animator().alphaValue = 1
    }

    private static func dismiss(_ panel: NSPanel) {
        guard let index = panels.firstIndex(of: panel) else { return }
        panels.remove(at: index)
        NSAnimationContext.runAnimationGroup({ _ in
            panel.animator().alphaValue = 0
        }, completionHandler: {
            panel.orderOut(nil)
        })
        place(on: nil)
    }

    /// The newest card sits in the bottom-left corner, older ones above it.
    private static func place(on screen: NSScreen?) {
        guard let target = screen ?? panels.last?.screen ?? NSScreen.main else { return }
        let visible = target.visibleFrame
        var y = visible.minY + 16
        for panel in panels.reversed() {
            let frame = NSRect(x: visible.minX + 16, y: y, width: panel.frame.width, height: panel.frame.height)
            panel.setFrame(frame, display: true, animate: panel.isVisible)
            y += frame.height + 10
        }
    }
}
