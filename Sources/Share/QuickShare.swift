import AppKit

/// Slack and Telegram in the Share menu even when their share extensions are off: the picture goes to the
/// clipboard and the app comes forward, ready for ⌘V.
enum QuickShare {
    private static let apps = [
        ("Slack", "com.tinyspeck.slackmacgap"),
        ("Telegram", "ru.keepcoder.Telegram"),
        ("Telegram", "org.telegram.desktop"),
    ]

    static func services(for items: [Any], adding proposed: [NSSharingService]) -> [NSSharingService] {
        var titles = Set(proposed.map(\.title))
        var extra: [NSSharingService] = []
        for (name, bundle) in apps {
            guard !titles.contains(name), let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) else { continue }
            titles.insert(name)
            let icon = NSWorkspace.shared.icon(forFile: app.path)
            extra.append(NSSharingService(title: name, image: icon, alternateImage: nil) {
                guard let file = items.first as? URL, let image = NSImage(contentsOf: file) else { return }
                Clipboard.copy(image)
                NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
                Toast.show(tr("Copied: paste into %@ with ⌘V", name), symbol: "doc.on.clipboard")
            })
        }
        return extra + proposed
    }
}
