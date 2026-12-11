import AppKit

enum Toast {
    private static var panel: NSPanel?
    private static var hideWork: DispatchWorkItem?

    static func show(_ text: String, symbol name: String = "checkmark.circle.fill", for seconds: TimeInterval = 1.4) {
        panel?.orderOut(nil)

        let icon = NSImageView(image: symbol(name, text, size: 15))
        icon.contentTintColor = .white
        icon.imageScaling = .scaleNone
        let label = NSTextField(labelWithString: tr(text))
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .white
        label.sizeToFit()

        // Laid out by hand: everything centred on the pill's middle line.
        let iconSize = NSSize(width: 18, height: 18)
        let gap: CGFloat = 8
        let size = NSSize(width: 16 + iconSize.width + gap + label.frame.width + 18, height: 40)
        icon.frame = NSRect(origin: NSPoint(x: 16, y: (size.height - iconSize.height) / 2), size: iconSize)
        label.frame.origin = NSPoint(x: icon.frame.maxX + gap, y: (size.height - label.frame.height) / 2)

        let visible = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let frame = NSRect(
            x: visible.midX - size.width / 2,
            y: visible.maxY - size.height - 24,
            width: size.width,
            height: size.height
        )
        let toast = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        toast.isOpaque = false
        toast.backgroundColor = .clear
        toast.level = .statusBar
        toast.ignoresMouseEvents = true
        toast.isReleasedWhenClosed = false
        toast.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let background = HUD(frame: NSRect(origin: .zero, size: size), radius: size.height / 2)
        background.addSubview(icon)
        background.addSubview(label)

        toast.contentView = background
        toast.alphaValue = 0
        toast.orderFrontRegardless()
        toast.animator().alphaValue = 1
        panel = toast

        hideWork?.cancel()
        let work = DispatchWorkItem {
            NSAnimationContext.runAnimationGroup({ _ in
                toast.animator().alphaValue = 0
            }, completionHandler: {
                toast.orderOut(nil)
                if panel === toast { panel = nil }
            })
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    static func hide() {
        hideWork?.cancel()
        panel?.orderOut(nil)
        panel = nil
    }
}
