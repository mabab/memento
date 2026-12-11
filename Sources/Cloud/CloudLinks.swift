import AppKit

enum CloudProvider: String, CaseIterable {
    case dropbox
    case googleDrive

    var title: String {
        switch self {
        case .dropbox: return "Dropbox"
        case .googleDrive: return "Google Drive"
        }
    }

    var service: CloudService {
        switch self {
        case .dropbox: return Dropbox.shared
        case .googleDrive: return GoogleDrive.shared
        }
    }
}

struct CloudUpload {
    let link: URL
    /// What the service needs to delete the file later.
    let id: String
}

protocol CloudService: AnyObject {
    var provider: CloudProvider { get }
    var isConnected: Bool { get }
    func connect() async throws
    func disconnect()
    /// Uploads the file and makes a link to it: for anyone who has it, or only for the user's organization.
    func upload(_ file: URL, organizationOnly: Bool) async throws -> CloudUpload
    func delete(_ id: String) async throws
}

/// "Copy Link": uploads a capture or a recording to the user's own Dropbox or Google Drive and puts a link
/// to it on the clipboard. A short link's file is deleted after a while; a long one stays.
enum CloudLinks {
    struct NotConnected: LocalizedError {
        var errorDescription: String? { tr("Connect Dropbox or Google Drive in Cloud Links") }
    }

    enum Kind: String {
        case short
        case long
    }

    enum ShortLife: Int, CaseIterable {
        case hour = 1
        case day = 24
        case week = 168

        var title: String {
            switch self {
            case .hour: return tr("An hour")
            case .day: return tr("A day")
            case .week: return tr("7 days")
            }
        }

        var menuTitle: String {
            switch self {
            case .hour: return tr("Short Link, Deleted in an Hour")
            case .day: return tr("Short Link, Deleted in a Day")
            case .week: return tr("Short Link, Deleted in 7 Days")
            }
        }

        var copied: String {
            switch self {
            case .hour: return tr("Link copied; the file is deleted in an hour")
            case .day: return tr("Link copied; the file is deleted in a day")
            case .week: return tr("Link copied; the file is deleted in 7 days")
            }
        }
    }

    /// A file to delete from the cloud once its time comes.
    private struct Expiring: Codable {
        let provider: String
        let id: String
        let deleteAt: Date
    }

    private static var uploading: Set<URL> = []
    private static var sweeping = false
    private static var timer: Timer?

    static var chosen: CloudProvider {
        get { UserDefaults.standard.string(forKey: "cloudProvider").flatMap(CloudProvider.init) ?? .dropbox }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "cloudProvider") }
    }

    static var shortLife: ShortLife {
        get { ShortLife(rawValue: UserDefaults.standard.integer(forKey: "cloudShortLife")) ?? .day }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "cloudShortLife") }
    }

    static var organizationOnly: Bool {
        get { UserDefaults.standard.bool(forKey: "cloudOrganizationOnly") }
        set { UserDefaults.standard.set(newValue, forKey: "cloudOrganizationOnly") }
    }

    private static var expiring: [Expiring] {
        get {
            guard let data = UserDefaults.standard.data(forKey: "cloudExpiring") else { return [] }
            return (try? JSONDecoder().decode([Expiring].self, from: data)) ?? []
        }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: "cloudExpiring") }
    }

    /// The chosen service when it is connected, otherwise any connected one.
    static var active: CloudService? {
        if chosen.service.isConnected { return chosen.service }
        return CloudProvider.allCases.map(\.service).first { $0.isConnected }
    }

    /// The two kinds of link, for a button's menu. Each item carries its kind's raw value.
    static func menu(target: AnyObject, action: Selector) -> NSMenu {
        let menu = NSMenu()
        menu.delegate = SettingsOpener.shared
        let short = menu.addItem(withTitle: shortLife.menuTitle, action: action, keyEquivalent: "")
        short.representedObject = Kind.short.rawValue
        short.target = target
        short.setSymbol("timer")
        let long = menu.addItem(withTitle: tr("Long Link"), action: action, keyEquivalent: "")
        long.representedObject = Kind.long.rawValue
        long.target = target
        long.setSymbol("link")
        menu.addItem(.separator())
        let settings = menu.addItem(withTitle: tr("Cloud Links…"), action: #selector(SettingsOpener.open), keyEquivalent: "")
        settings.target = SettingsOpener.shared
        return menu
    }

    static func kind(of item: Any?) -> Kind {
        ((item as? NSMenuItem)?.representedObject as? String).flatMap(Kind.init) ?? .long
    }

    /// Called on the main thread.
    static func copyLink(for file: URL, kind: Kind) {
        guard let service = active else {
            Toast.show("Connect Dropbox or Google Drive first", symbol: "link")
            CloudSettings.show()
            return
        }
        guard !uploading.contains(file) else { return }
        uploading.insert(file)
        let life = shortLife
        Toast.show(tr("Uploading to %@…", service.provider.title), symbol: "icloud.and.arrow.up", for: 600)
        Task { @MainActor in
            defer { uploading.remove(file) }
            do {
                let upload = try await service.upload(file, organizationOnly: organizationOnly)
                if kind == .short {
                    let deleteAt = Date().addingTimeInterval(TimeInterval(life.rawValue) * 3600)
                    expiring.append(Expiring(provider: service.provider.rawValue, id: upload.id, deleteAt: deleteAt))
                }
                Clipboard.copy(upload.link.absoluteString)
                Toast.show(kind == .short ? life.copied : tr("Link copied"), symbol: "link", for: 2.5)
            } catch {
                let reason = String(error.localizedDescription.prefix(140))
                Toast.show(tr("Could not upload: %@", reason), symbol: "exclamationmark.triangle", for: 5)
            }
        }
    }

    /// Deletes the files of short links whose time has come, now and every five minutes while Memento runs.
    static func start() {
        sweep()
        timer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { _ in sweep() }
    }

    private static func sweep() {
        let due = expiring.filter { $0.deleteAt <= Date() }
        guard !due.isEmpty, !sweeping else { return }
        sweeping = true
        Task { @MainActor in
            defer { sweeping = false }
            for item in due {
                guard let provider = CloudProvider(rawValue: item.provider) else {
                    forget(item)
                    continue
                }
                // A disconnected cloud keeps its entries until it is connected again.
                guard provider.service.isConnected else { continue }
                do {
                    try await provider.service.delete(item.id)
                    forget(item)
                } catch let error as ServiceError where error.status == 404 || error.text.contains("not_found") {
                    forget(item)
                } catch {
                    // Tried again on the next sweep.
                }
            }
        }
    }

    private static func forget(_ item: Expiring) {
        expiring.removeAll { $0.provider == item.provider && $0.id == item.id }
    }
}

/// Opens Cloud Links from the link menus, and keeps their short-link title in step with the setting.
final class SettingsOpener: NSObject, NSMenuDelegate {
    static let shared = SettingsOpener()

    @objc func open() {
        CloudSettings.show()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.items.first { ($0.representedObject as? String) == CloudLinks.Kind.short.rawValue }?.title = CloudLinks.shortLife.menuTitle
    }
}
