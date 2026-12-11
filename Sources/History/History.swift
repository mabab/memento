import AppKit

/// Recent captures with their marks, so any of them opens again with everything still editable.
enum History {
    struct Record {
        let folder: URL

        var date: Date {
            History.nameFormatter.date(from: folder.lastPathComponent) ?? Date()
        }
    }

    private struct Info: Codable {
        var width: CGFloat
        var height: CGFloat
    }

    static let keep = 40

    fileprivate static let nameFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return formatter
    }()

    static var root: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support.appendingPathComponent("Memento/History", isDirectory: true)
    }

    @discardableResult
    static func add(_ image: NSImage) -> Record? {
        let folder = root.appendingPathComponent(nameFormatter.string(from: Date()), isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try write(image, to: folder)
            try thumbnail(of: image)?.write(to: folder.appendingPathComponent("thumb.png"))
        } catch {
            return nil
        }
        prune()
        return Record(folder: folder)
    }

    static func save(_ record: Record, image: NSImage?, state: EditState, preview: NSImage) {
        let folder = record.folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let image {
            try? write(image, to: folder)
        }
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: folder.appendingPathComponent("state.json"))
        }
        try? thumbnail(of: preview)?.write(to: folder.appendingPathComponent("thumb.png"))
    }

    static func load(_ record: Record) -> (image: NSImage, state: EditState?)? {
        let folder = record.folder
        guard let image = NSImage(contentsOf: folder.appendingPathComponent("image.png")) else { return nil }
        if let size = size(of: record) {
            image.size = size
        }
        return (image, state(record))
    }

    static func state(_ record: Record) -> EditState? {
        (try? Data(contentsOf: record.folder.appendingPathComponent("state.json")))
            .flatMap { try? JSONDecoder().decode(EditState.self, from: $0) }
    }

    static func size(of record: Record) -> NSSize? {
        guard
            let data = try? Data(contentsOf: record.folder.appendingPathComponent("info.json")),
            let info = try? JSONDecoder().decode(Info.self, from: data)
        else { return nil }
        return NSSize(width: info.width, height: info.height)
    }

    static func recent(_ limit: Int = keep) -> [Record] {
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return folders
            .filter { nameFormatter.date(from: $0.lastPathComponent) != nil }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
            .prefix(limit)
            .map(Record.init)
    }

    static func thumbnail(_ record: Record) -> NSImage? {
        NSImage(contentsOf: record.folder.appendingPathComponent("thumb.png"))
    }

    static func clear() {
        try? FileManager.default.removeItem(at: root)
    }

    private static func write(_ image: NSImage, to folder: URL) throws {
        guard let png = image.pngData else { throw CocoaError(.fileWriteUnknown) }
        try png.write(to: folder.appendingPathComponent("image.png"))
        try JSONEncoder().encode(Info(width: image.size.width, height: image.size.height))
            .write(to: folder.appendingPathComponent("info.json"))
    }

    /// A small PNG; a tall scrolling capture shows its top.
    private static func thumbnail(of image: NSImage) -> Data? {
        guard var cg = image.cgImage else { return nil }
        let tallest = cg.width * 3 / 4
        if cg.height > tallest, let top = cg.cropping(to: CGRect(x: 0, y: 0, width: cg.width, height: tallest)) {
            cg = top
        }
        let fit = min(1, 480 / CGFloat(cg.width), 320 / CGFloat(cg.height))
        let width = max(1, Int(CGFloat(cg.width) * fit))
        let height = max(1, Int(CGFloat(cg.height) * fit))
        guard let context = bitmapContext(width: width, height: height, space: CGColorSpace(name: CGColorSpace.sRGB)) else { return nil }
        context.interpolationQuality = .high
        context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let small = context.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: small).representation(using: .png, properties: [:])
    }

    private static func prune() {
        for record in recent(Int.max).dropFirst(keep) {
            try? FileManager.default.removeItem(at: record.folder)
        }
    }
}

/// Where every new screenshot goes: the clipboard, the history and straight into the editor.
enum Captured {
    static func deliver(_ image: NSImage) {
        Clipboard.copy(image)
        let record = History.add(image)
        Editor(image: image, record: record).show()
    }
}
