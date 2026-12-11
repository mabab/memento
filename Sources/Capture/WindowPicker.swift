import AppKit

/// A window of another app as the window server lists it, with its frame in Cocoa screen coordinates.
struct PickedWindow {
    let id: CGWindowID
    let processID: pid_t
    let frame: NSRect
    let title: String
}

/// Lights up the window under the mouse; a click picks it, Esc cancels.
final class WindowPickerView: NSView {
    var onFinish: ((PickedWindow?) -> Void)?
    var hintText = ""
    /// Front to back, so the first one under the mouse is the one you see.
    var candidates: [PickedWindow] = []
    private var hovered: PickedWindow?
    private var tracking: NSTrackingArea?

    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }

    func hover(at screenPoint: NSPoint) {
        let found = candidates.first { $0.frame.contains(screenPoint) }
        guard found?.id != hovered?.id else { return }
        hovered = found
        needsDisplay = true
    }

    override func mouseMoved(with event: NSEvent) {
        hover(at: NSEvent.mouseLocation)
    }

    override func mouseDown(with event: NSEvent) {
        hover(at: NSEvent.mouseLocation)
        if let hovered {
            onFinish?(hovered)
        }
    }

    override func cancelOperation(_ sender: Any?) {
        onFinish?(nil)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let window, let hovered else {
            hint(hintText, at: NSPoint(x: bounds.midX, y: bounds.midY))
            return
        }
        let rect = convert(window.convertFromScreen(hovered.frame), from: nil)
        NSColor.controlAccentColor.withAlphaComponent(0.22).setFill()
        rect.fill()
        NSColor.controlAccentColor.setStroke()
        let border = NSBezierPath(rect: rect.insetBy(dx: 1.5, dy: 1.5))
        border.lineWidth = 3
        border.stroke()
        let label = hovered.title.isEmpty ? "\(Int(hovered.frame.width)) × \(Int(hovered.frame.height))" : hovered.title
        hint(label, at: NSPoint(x: rect.midX, y: rect.midY))
    }

    private func hint(_ text: String, at center: NSPoint) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 15, weight: .semibold),
            .foregroundColor: NSColor.white,
        ]
        let string = text as NSString
        let size = string.size(withAttributes: attributes)
        let pill = NSRect(x: center.x - size.width / 2 - 18, y: center.y - 20, width: size.width + 36, height: 40)
        NSColor.black.withAlphaComponent(0.6).setFill()
        NSBezierPath(roundedRect: pill, xRadius: 20, yRadius: 20).fill()
        string.draw(at: NSPoint(x: pill.minX + 18, y: pill.midY - size.height / 2), withAttributes: attributes)
    }
}

enum WindowPicker {
    private static var windows: [NSWindow] = []

    static func pick(hint: String, _ completion: @escaping (PickedWindow) -> Void, cancelled: @escaping () -> Void) {
        guard windows.isEmpty else { return }
        let candidates = onScreenWindows()
        for screen in NSScreen.screens {
            let window = OverlayWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.setFrame(screen.frame, display: false)
            window.level = .screenSaver
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.isReleasedWhenClosed = false
            window.acceptsMouseMovedEvents = true
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

            let view = WindowPickerView(frame: NSRect(origin: .zero, size: screen.frame.size))
            view.hintText = hint
            view.candidates = candidates
            view.onFinish = { picked in
                finish()
                if let picked {
                    completion(picked)
                } else {
                    cancelled()
                }
            }
            window.contentView = view
            windows.append(window)
            window.orderFrontRegardless()
        }
        NSApp.activate(ignoringOtherApps: true)
        let mouse = NSEvent.mouseLocation
        let key = windows.first { $0.frame.contains(mouse) } ?? windows.first
        key?.makeKey()
        key?.makeFirstResponder(key?.contentView)
        windows.forEach { ($0.contentView as? WindowPickerView)?.hover(at: mouse) }
    }

    /// Ordinary windows of other apps on screen, front to back. Menus, the Dock and Memento's own windows
    /// are left out.
    static func onScreenWindows() -> [PickedWindow] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        let me = ProcessInfo.processInfo.processIdentifier
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        return list.compactMap { info in
            guard
                (info[kCGWindowLayer as String] as? Int) == 0,
                let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != me,
                let number = info[kCGWindowNumber as String] as? Int,
                let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                let rect = CGRect(dictionaryRepresentation: bounds),
                rect.width > 40, rect.height > 40,
                (info[kCGWindowAlpha as String] as? Double ?? 1) > 0
            else { return nil }
            let owner = info[kCGWindowOwnerName as String] as? String ?? ""
            let name = info[kCGWindowName as String] as? String ?? ""
            let title = [owner, name].filter { !$0.isEmpty }.joined(separator: " — ")
            // The window server measures from the top of the main screen; Cocoa from the bottom.
            let frame = NSRect(x: rect.minX, y: top - rect.maxY, width: rect.width, height: rect.height)
            return PickedWindow(id: CGWindowID(number), processID: pid, frame: frame, title: title)
        }
    }

    private static func finish() {
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
    }
}
