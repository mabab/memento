import AppKit

/// Where each user connects their own Dropbox app or Google OAuth client. The keys stay in this Mac's Keychain.
final class CloudSettings: NSObject, NSWindowDelegate {
    private static var current: CloudSettings?

    private let window: NSWindow
    private let chooser = NSPopUpButton()
    private let lifeChooser = NSPopUpButton()
    private let audienceChooser = NSPopUpButton()
    private let dropboxKey = NSTextField()
    private let googleID = NSTextField()
    private let googleSecret = NSSecureTextField()
    private var statuses: [CloudProvider: NSTextField] = [:]
    private var buttons: [CloudProvider: NSButton] = [:]
    private var waiting: CloudProvider?
    private var sections: [CloudProvider: NSView] = [:]

    static func show() {
        let settings = current ?? CloudSettings()
        current = settings
        settings.load()
        NSApp.activate()
        settings.window.makeKeyAndOrderFront(nil)
    }

    private override init() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 600),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        super.init()
        window.title = tr("Cloud Links")
        window.isReleasedWhenClosed = false
        window.delegate = self

        let intro = paragraph("Copy Link uploads a capture or a recording to your own cloud and puts a link to it on the clipboard. Each person connects their own app, so the files and the keys stay theirs; the keys are kept in the Keychain on this Mac.")

        for provider in CloudProvider.allCases {
            chooser.addItem(withTitle: provider.title)
            chooser.lastItem?.representedObject = provider.rawValue
        }
        chooser.target = self
        chooser.action = #selector(choose)
        for life in CloudLinks.ShortLife.allCases {
            lifeChooser.addItem(withTitle: life.title)
            lifeChooser.lastItem?.tag = life.rawValue
        }
        lifeChooser.target = self
        lifeChooser.action = #selector(chooseLife)
        audienceChooser.addItems(withTitles: [tr("Anyone with the link"), tr("Only my organization")])
        audienceChooser.target = self
        audienceChooser.action = #selector(chooseAudience)
        let chooserRow = NSGridView(views: [
            [label("Links from:"), chooser],
            [label("Short links are deleted after:"), lifeChooser],
            [label("Who can open links:"), audienceChooser],
        ])
        chooserRow.column(at: 0).xPlacement = .trailing
        chooserRow.rowAlignment = .firstBaseline
        chooserRow.rowSpacing = 8
        let note = paragraph("Every copy asks for a short or a long link. A short link stops working when Memento deletes its file, which it does while it runs on this Mac; a long one stays until you delete the file. Only my organization needs a Google Workspace account or a Dropbox team plan.")

        let dropbox = section(
            .dropbox,
            steps: [
                "Open the Dropbox App Console and press Create app. Step 1, the API: Scoped access, the only choice. Step 2, the access: App folder, not Full Dropbox. Step 3: any name.",
                "On the Permissions tab, tick files.content.write, sharing.read and sharing.write, then press Submit at the bottom of the page.",
                "On the Settings tab, find Redirect URIs, paste http://localhost:53135/memento and press Add.",
                "On the same tab, copy the App key, paste it below and press Connect. If you change the permissions later, press Disconnect and then Connect again.",
            ],
            console: ("Open the Dropbox App Console", "https://www.dropbox.com/developers/apps"),
            fields: [("App key", dropboxKey)]
        )
        let google = section(
            .googleDrive,
            steps: [
                "In Google Cloud Console, create a project from the project menu at the top (New project). Then in APIs & Services, Library, find Google Drive API and press Enable.",
                "In Google Auth Platform, press Get started and choose External as the audience. On the Audience page, add your own email under Test users.",
                "Under Clients, press Create client and choose the Desktop app type; the name can be anything.",
                "Copy the Client ID and the Client secret, paste them below and press Connect. While the app is in Testing, Google asks to connect again after 7 days.",
            ],
            console: ("Open Google Cloud Console", "https://console.cloud.google.com/auth/clients"),
            fields: [("Client ID", googleID), ("Client secret", googleSecret)]
        )

        sections = [.dropbox: dropbox, .googleDrive: google]
        let stack = NSStackView(views: [intro, chooserRow, note, separator(), dropbox, google])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 24, bottom: 24, right: 24)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            stack.widthAnchor.constraint(equalToConstant: 560),
        ])
        window.contentView = content
        showChosen()
        window.center()
    }

    private func section(
        _ provider: CloudProvider,
        steps: [String],
        console: (title: String, url: String),
        fields: [(String, NSTextField)]
    ) -> NSView {
        let title = NSTextField(labelWithString: provider.title)
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        let list = paragraph(steps.enumerated().map { "\($0.offset + 1). \(tr($0.element))" }.joined(separator: "\n"), translate: false)
        let open = NSButton(title: "", target: self, action: #selector(openConsole(_:)))
        open.isBordered = false
        open.attributedTitle = NSAttributedString(string: tr(console.title), attributes: [
            .foregroundColor: NSColor.linkColor,
            .font: NSFont.systemFont(ofSize: NSFont.systemFontSize),
        ])
        open.image = symbol("arrow.up.right", tr(console.title), size: 11)
        open.imagePosition = .imageTrailing
        open.contentTintColor = .linkColor
        open.identifier = NSUserInterfaceItemIdentifier(console.url)

        let grid = NSGridView(views: fields.map { name, field in
            field.translatesAutoresizingMaskIntoConstraints = false
            field.widthAnchor.constraint(equalToConstant: 380).isActive = true
            return [label(name + ":"), field]
        })
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 0).width = 104
        grid.rowAlignment = .firstBaseline
        grid.rowSpacing = 8

        let status = NSTextField(labelWithString: "")
        status.textColor = .secondaryLabelColor
        status.lineBreakMode = .byTruncatingTail
        status.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let button = NSButton(title: "", target: self, action: #selector(connect(_:)))
        button.bezelStyle = .push
        button.tag = CloudProvider.allCases.firstIndex(of: provider) ?? 0
        statuses[provider] = status
        buttons[provider] = button
        let statusRow = NSStackView(views: [button, status])
        statusRow.spacing = 10

        let stack = NSStackView(views: [title, list, open, grid, statusRow])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.setCustomSpacing(6, after: title)
        return stack
    }

    private func paragraph(_ text: String, translate: Bool = true) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: translate ? tr(text) : text)
        field.preferredMaxLayoutWidth = 512
        field.textColor = .secondaryLabelColor
        field.isSelectable = true
        return field
    }

    private func label(_ text: String) -> NSTextField {
        NSTextField(labelWithString: tr(text))
    }

    private func separator() -> NSView {
        let line = NSBox()
        line.boxType = .separator
        line.translatesAutoresizingMaskIntoConstraints = false
        line.widthAnchor.constraint(equalToConstant: 512).isActive = true
        return line
    }

    private func load() {
        dropboxKey.stringValue = Dropbox.shared.appKey ?? ""
        googleID.stringValue = GoogleDrive.shared.clientID ?? ""
        googleSecret.stringValue = GoogleDrive.shared.clientSecret ?? ""
        refresh()
    }

    private func refresh(_ provider: CloudProvider? = nil, message: String? = nil) {
        chooser.selectItem(at: CloudProvider.allCases.firstIndex(of: CloudLinks.chosen) ?? 0)
        lifeChooser.selectItem(withTag: CloudLinks.shortLife.rawValue)
        audienceChooser.selectItem(at: CloudLinks.organizationOnly ? 1 : 0)
        for each in CloudProvider.allCases {
            let connected = each.service.isConnected
            buttons[each]?.isEnabled = waiting == nil || each == waiting
            if each == waiting {
                buttons[each]?.title = tr("Cancel")
            } else {
                buttons[each]?.title = tr(connected ? "Disconnect" : "Connect")
            }
            if each == provider, let message {
                statuses[each]?.stringValue = message
            } else if each != waiting {
                statuses[each]?.stringValue = tr(connected ? "Connected" : "Not connected")
            }
            statuses[each]?.textColor = connected && each != waiting ? .systemGreen : .secondaryLabelColor
        }
    }

    /// Keeps what was typed. A key that changed makes the old sign-in useless, so it is dropped.
    private func saveKeys() {
        if dropboxKey.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) != (Dropbox.shared.appKey ?? "") {
            Dropbox.shared.disconnect()
            Dropbox.shared.appKey = dropboxKey.stringValue
        }
        let id = googleID.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let secret = googleSecret.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if id != (GoogleDrive.shared.clientID ?? "") || secret != (GoogleDrive.shared.clientSecret ?? "") {
            GoogleDrive.shared.disconnect()
            GoogleDrive.shared.clientID = id
            GoogleDrive.shared.clientSecret = secret
        }
    }

    @objc private func chooseLife() {
        CloudLinks.shortLife = CloudLinks.ShortLife(rawValue: lifeChooser.selectedTag()) ?? .day
    }

    @objc private func chooseAudience() {
        CloudLinks.organizationOnly = audienceChooser.indexOfSelectedItem == 1
    }

    @objc private func choose() {
        guard let raw = chooser.selectedItem?.representedObject as? String, let provider = CloudProvider(rawValue: raw) else { return }
        CloudLinks.chosen = provider
        showChosen()
    }

    /// Only the chosen cloud's steps are shown, so the window fits a small screen. The top edge stays in place.
    private func showChosen() {
        for (provider, section) in sections {
            section.isHidden = provider != CloudLinks.chosen
        }
        guard let content = window.contentView else { return }
        content.layoutSubtreeIfNeeded()
        let top = window.frame.maxY
        window.setContentSize(content.fittingSize)
        window.setFrameTopLeftPoint(NSPoint(x: window.frame.minX, y: top))
    }

    @objc private func openConsole(_ sender: NSButton) {
        guard let address = sender.identifier?.rawValue, let url = URL(string: address) else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func connect(_ sender: NSButton) {
        let provider = CloudProvider.allCases[sender.tag]
        if waiting == provider {
            OAuth.cancel()
            return
        }
        saveKeys()
        let service = provider.service
        if service.isConnected {
            service.disconnect()
            refresh()
            return
        }
        waiting = provider
        refresh(provider, message: tr("Finish signing in in the browser…"))
        Task { @MainActor in
            var message: String?
            do {
                try await service.connect()
                if !CloudLinks.chosen.service.isConnected { CloudLinks.chosen = provider }
            } catch is CancellationError {
                message = nil
            } catch {
                message = error.localizedDescription
            }
            waiting = nil
            refresh(provider, message: message)
            if message == nil, service.isConnected {
                NSApp.activate()
                window.makeKeyAndOrderFront(nil)
            }
        }
    }

    func windowWillClose(_ notification: Notification) {
        saveKeys()
    }
}
