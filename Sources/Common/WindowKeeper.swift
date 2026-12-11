import AppKit

enum WindowKeeper {
    private static var kept: [ObjectIdentifier: (window: NSWindow, observer: NSObjectProtocol)] = [:]

    static func keep(_ window: NSWindow, onClose: (() -> Void)? = nil) {
        let key = ObjectIdentifier(window)
        let observer = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: window,
            queue: .main
        ) { _ in
            if let entry = kept.removeValue(forKey: key) {
                NotificationCenter.default.removeObserver(entry.observer)
            }
            onClose?()
        }
        kept[key] = (window, observer)
    }
}
