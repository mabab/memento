import AppKit

enum Storage {
    static var folder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures/Memento")
    }

    static var videoFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Movies/Memento")
    }

    static func save(_ image: NSImage) -> URL? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let url = folder.appendingPathComponent("Memento \(formatter.string(from: Date())).png")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            guard let png = image.pngData else { return nil }
            try png.write(to: url)
            return url
        } catch {
            return nil
        }
    }

    private static var shareFolder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Memento", isDirectory: true)
    }

    /// A PNG in the temporary folder, for the Share menu: apps take a file more readily than raw image data.
    /// Each editor writes into its own folder, and every other call into a new one, so no share overwrites another.
    static func shareFile(_ image: NSImage, in subfolder: String = UUID().uuidString) -> URL? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let folder = shareFolder.appendingPathComponent(subfolder, isDirectory: true)
        let url = folder.appendingPathComponent("Memento \(formatter.string(from: Date())).png")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            guard let png = image.pngData else { return nil }
            try png.write(to: url)
            return url
        } catch {
            return nil
        }
    }

    /// Files left for the Share menu by an earlier run. The current run's stay: a share may still be reading one.
    static func clearShareFiles() {
        try? FileManager.default.removeItem(at: shareFolder)
    }

    static func saveWithToast(_ image: NSImage) {
        if Storage.save(image) == nil {
            Toast.show("Could not save", symbol: "exclamationmark.triangle")
            return
        }
        Toast.show("Saved to Pictures/Memento", symbol: "square.and.arrow.down")
    }
}
