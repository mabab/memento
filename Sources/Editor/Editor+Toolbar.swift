import AppKit

extension Editor {
    // MARK: Toolbar

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.tools, .colors, .style, .undo, .flexibleSpace, .combine, .backdrop, .redact, .recognize, .pin, .save, .link, .share, .copy]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        let item = makeItem(itemIdentifier)
        // A narrow window hides the rarely used buttons first; Save, Copy and Share always stay.
        switch itemIdentifier {
        case .save, .copy, .share, .link:
            item?.visibilityPriority = .user
        case .tools, .colors, .undo:
            item?.visibilityPriority = .high
        case .combine, .recognize, .pin, .style:
            item?.visibilityPriority = .low
        default:
            break
        }
        return item
    }

    private func makeItem(_ itemIdentifier: NSToolbarItem.Identifier) -> NSToolbarItem? {
        switch itemIdentifier {
        case .share:
            let share = NSSharingServicePickerToolbarItem(itemIdentifier: itemIdentifier)
            share.delegate = self
            share.label = tr("Share")
            share.toolTip = tr("Share to Slack, Telegram, Messages, AirDrop…")
            return share
        case .combine:
            let menu = NSMenu()
            menu.add("Capture and Add Below", "rectangle.bottomhalf.inset.filled", #selector(captureBelow), target: self)
            menu.add("Capture and Add on the Right", "rectangle.righthalf.inset.filled", #selector(captureRight), target: self)
            menu.addItem(.separator())
            menu.add("Paste Below (⌘V)", "doc.on.clipboard", #selector(pasteBelow), target: self)
            menu.add("Paste on the Right", "doc.on.clipboard", #selector(pasteRight), target: self)
            return menuItem(itemIdentifier, "rectangle.stack.badge.plus", "Combine with another screenshot. You can also drop a picture onto this one", menu)
        case .link:
            return menuItem(itemIdentifier, "link", "Upload to Dropbox or Google Drive and copy a link", CloudLinks.menu(target: self, action: #selector(copyLink(_:))))
        case .recognize:
            let menu = NSMenu()
            menu.add("Copy Text", "text.viewfinder", #selector(recognize), target: self)
            menu.add("Read QR Code", "qrcode.viewfinder", #selector(readCode), target: self)
            return menuItem(itemIdentifier, "text.viewfinder", "Copy text or read a QR code", menu)
        default:
            break
        }
        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        switch itemIdentifier {
        case .tools:
            item.view = tools
            item.label = tr("Tools")
        case .colors:
            item.view = dots
            item.label = tr("Color")
        case .style:
            let group = NSStackView(views: [sizes, textStyles])
            group.spacing = 8
            item.view = group
            item.label = tr("Style")
        case .undo:
            button(item, "arrow.uturn.backward", "Undo (⌘Z)", #selector(undoMark))
        case .backdrop:
            button(item, "photo.artframe", "Background, padding and shape for slides and posts", #selector(showBackdrop))
            backdropItem = item
        case .redact:
            button(item, "eye.slash", "Hide emails, card numbers, IP addresses, phones and keys", #selector(hideSensitive))
        case .pin:
            button(item, "pin", "Pin on top of all windows", #selector(pin))
        case .save:
            button(item, "square.and.arrow.down", "Save to Pictures/Memento (⌘S)", #selector(save))
        case .copy:
            button(item, "doc.on.doc", "Copy and close (Return). ⌘C copies and keeps the window", #selector(copyAndClose))
            item.title = tr("Copy")
            item.style = .prominent
        default:
            return nil
        }
        return item
    }

    private func button(_ item: NSToolbarItem, _ name: String, _ tip: String, _ action: Selector) {
        item.image = symbol(name, tip, size: 14)
        item.label = tr(tip)
        item.toolTip = tr(tip)
        item.isBordered = true
        item.target = self
        item.action = action
    }

    private func menuItem(_ identifier: NSToolbarItem.Identifier, _ name: String, _ tip: String, _ menu: NSMenu) -> NSToolbarItem {
        let item = NSMenuToolbarItem(itemIdentifier: identifier)
        item.image = symbol(name, tip, size: 14)
        item.label = tr(tip)
        item.toolTip = tr(tip)
        item.menu = menu
        item.showsIndicator = true
        return item
    }

    func sharingServicePicker(
        _ sharingServicePicker: NSSharingServicePicker,
        sharingServicesForItems items: [Any],
        proposedSharingServices proposedServices: [NSSharingService]
    ) -> [NSSharingService] {
        QuickShare.services(for: items, adding: proposedServices)
    }

    /// AppKit asks for these each time it checks the toolbar, after almost every event. So the picture is drawn
    /// and written only when it changed, and not after each key typed into a text or comment: the click on Share
    /// draws what is typed so far, and the field stays open.
    func items(for pickerToolbarItem: NSSharingServicePickerToolbarItem) -> [Any] {
        let key = ((try? JSONEncoder().encode(canvas.state)) ?? Data())
            + Data(String(describing: ObjectIdentifier(canvas.image)).utf8)
            + Data((canvas.typedText ?? "").utf8)
        if let cache = shareCache, FileManager.default.fileExists(atPath: cache.file.path) {
            let typing = canvas.isTyping && [.keyDown, .keyUp, .flagsChanged].contains(NSApp.currentEvent?.type)
            if cache.key == key || typing {
                return [cache.file]
            }
        }
        guard let file = Storage.shareFile(canvas.preview(), in: shareFolder) else { return [] }
        shareCache = (key, file)
        return [file]
    }
}
