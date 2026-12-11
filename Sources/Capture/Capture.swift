import AppKit

enum Capture {
    /// Interactive area capture; Space switches to picking a window, shadow included.
    static func area(_ completion: @escaping (NSImage?) -> Void) {
        run(["-i", "-x"], completion)
    }

    static func window(_ completion: @escaping (NSImage?) -> Void) {
        run(["-i", "-W", "-x"], completion)
    }

    /// The whole screen under the mouse.
    static func screen(_ completion: @escaping (NSImage?) -> Void) {
        let mouse = NSEvent.mouseLocation
        let index = NSScreen.screens.firstIndex { $0.frame.contains(mouse) } ?? 0
        run(["-x", "-D", "\(index + 1)"], completion)
    }

    /// A fixed area given in Cocoa screen coordinates.
    static func rect(_ rect: NSRect, _ completion: @escaping (NSImage?) -> Void) {
        let top = (NSScreen.screens.first?.frame.maxY ?? 0) - rect.maxY
        let spec = [rect.minX, top, rect.width, rect.height].map { String(Int($0.rounded())) }.joined(separator: ",")
        run(["-x", "-R", spec], completion)
    }

    private static func run(_ options: [String], _ completion: @escaping (NSImage?) -> Void) {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("memento-\(UUID().uuidString).png")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = options + [url.path]
        process.terminationHandler = { _ in
            let data = try? Data(contentsOf: url)
            try? FileManager.default.removeItem(at: url)
            DispatchQueue.main.async {
                completion(data.flatMap { NSImage(data: $0) })
            }
        }
        do {
            try process.run()
        } catch {
            completion(nil)
        }
    }
}
