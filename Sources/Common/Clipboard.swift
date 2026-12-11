import AppKit

enum Clipboard {
    static func copy(_ image: NSImage) {
        let board = NSPasteboard.general
        board.clearContents()
        board.declareTypes([.png, .tiff], owner: nil)
        if let png = image.pngData {
            board.setData(png, forType: .png)
        }
        if let tiff = image.tiffRepresentation {
            board.setData(tiff, forType: .tiff)
        }
    }

    /// A file, as Finder copies it: Slack, Telegram and Mail paste it as an attachment.
    static func copyFile(_ url: URL) {
        let board = NSPasteboard.general
        board.clearContents()
        board.writeObjects([url as NSURL])
    }

    static func copy(_ text: String) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(text, forType: .string)
    }
}
