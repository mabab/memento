import AppKit

extension NSImage {
    var cgImage: CGImage? {
        cgImage(forProposedRect: nil, context: nil, hints: nil)
    }

    var pngData: Data? {
        guard let cg = cgImage else { return nil }
        let rep = NSBitmapImageRep(cgImage: cg)
        rep.size = size
        return rep.representation(using: .png, properties: [:])
    }
}

func bitmapContext(width: Int, height: Int, space: CGColorSpace?) -> CGContext? {
    let info = CGImageAlphaInfo.premultipliedLast.rawValue
    let candidates = [space, CGColorSpace(name: CGColorSpace.sRGB)].compactMap { $0 }
    for candidate in candidates {
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: candidate,
            bitmapInfo: info
        )
        if let context { return context }
    }
    return nil
}

func symbol(_ name: String, _ description: String, size: CGFloat = 13) -> NSImage {
    let image = NSImage(systemSymbolName: name, accessibilityDescription: tr(description)) ?? NSImage()
    return image.withSymbolConfiguration(.init(pointSize: size, weight: .medium)) ?? image
}

extension NSMenuItem {
    /// macOS 27 hides menu item images unless asked to show them.
    func setSymbol(_ name: String) {
        image = NSImage(systemSymbolName: name, accessibilityDescription: title)
        if #available(macOS 27.0, *) {
            preferredImageVisibility = .visible
        }
    }
}

extension NSMenu {
    @discardableResult
    func add(_ title: String, _ symbolName: String, _ action: Selector?, key: String = "", target: AnyObject? = nil) -> NSMenuItem {
        let item = addItem(withTitle: tr(title), action: action, keyEquivalent: key)
        item.setSymbol(symbolName)
        item.target = target
        return item
    }
}
