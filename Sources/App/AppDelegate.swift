import AppKit
import Carbon.HIToolbox
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    // Made anew with the menu: an item or a submenu cannot sit in two menus at once.
    private var loginItem = NSMenuItem()
    private var recentMenu = NSMenu()
    private var capturing = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        Storage.clearShareFiles()
        CloudLinks.start()
        buildMainMenu()

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = Icons.menuBar
        item.button?.toolTip = "Memento"
        statusItem = item
        buildStatusMenu()
        Recorder.onChange = { [weak self] in
            self?.recordingChanged()
        }

        HotKeys.install()
        let taken = [
            HotKeys.register(id: 1, keyCode: kVK_ANSI_2, action: captureArea) ? nil : "⇧⌘2",
            HotKeys.register(id: 2, keyCode: kVK_ANSI_7, action: captureText) ? nil : "⇧⌘7",
            HotKeys.register(id: 3, keyCode: kVK_ANSI_8, action: capturePin) ? nil : "⇧⌘8",
            HotKeys.register(id: 4, keyCode: kVK_ANSI_9, action: captureScrolling) ? nil : "⇧⌘9",
            HotKeys.register(id: 5, keyCode: kVK_ANSI_1, action: captureCode) ? nil : "⇧⌘1",
            HotKeys.register(id: 6, keyCode: kVK_ANSI_6, action: captureWindow) ? nil : "⇧⌘6",
            HotKeys.register(id: 7, keyCode: kVK_ANSI_0, action: captureScreen) ? nil : "⇧⌘0",
            HotKeys.register(id: 8, keyCode: kVK_ANSI_9, modifiers: cmdKey | shiftKey | optionKey, action: captureScrollingSideways) ? nil : "⌥⇧⌘9",
            HotKeys.register(id: 9, keyCode: kVK_ANSI_0, modifiers: cmdKey | shiftKey | optionKey, action: recordScreen) ? nil : "⌥⇧⌘0",
            HotKeys.register(id: 10, keyCode: kVK_ANSI_2, modifiers: cmdKey | shiftKey | optionKey, action: recordArea) ? nil : "⌥⇧⌘2",
            HotKeys.register(id: 11, keyCode: kVK_ANSI_6, modifiers: cmdKey | shiftKey | optionKey, action: recordWindow) ? nil : "⌥⇧⌘6",
        ].compactMap { $0 }
        if !taken.isEmpty {
            Toast.show(tr("Shortcut taken by another app: %@", taken.joined(separator: ", ")), symbol: "keyboard")
        }
        if !UserDefaults.standard.bool(forKey: "welcomed") {
            UserDefaults.standard.set(true, forKey: "welcomed")
            Toast.show(tr("Memento lives in the menu bar. ⇧⌘2 captures an area"), symbol: "menubar.arrow.up.rectangle")
        }
    }

    /// Opening the app again from Applications, Launchpad or Spotlight shows its menu.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            statusItem?.button?.performClick(nil)
        }
        return false
    }

    /// Built again when the language changes.
    private func buildStatusMenu() {
        let menu = NSMenu()
        menu.delegate = self
        if Recorder.current != nil {
            let stop = NSMenuItem(title: tr("Stop Recording"), action: #selector(stopRecording), keyEquivalent: "")
            stop.setSymbol("stop.circle.fill")
            stop.target = self
            menu.addItem(stop)
            menu.addItem(.separator())
        }
        menu.addItem(entry("Capture Area", "crop", #selector(captureArea), "2"))
        menu.addItem(entry("Capture Window", "macwindow", #selector(captureWindow), "6"))
        menu.addItem(entry("Capture Screen", "display", #selector(captureScreen), "0"))
        menu.addItem(entry("Scrolling Capture", "arrow.down.to.line.compact", #selector(captureScrolling), "9"))
        let sideways = entry("Scrolling Capture Sideways", "arrow.right.to.line.compact", #selector(captureScrollingSideways), "9")
        sideways.keyEquivalentModifierMask = [.command, .shift, .option]
        menu.addItem(sideways)
        let timer = NSMenuItem(title: tr("Capture with Timer"), action: nil, keyEquivalent: "")
        timer.setSymbol("timer")
        let timerMenu = NSMenu()
        for seconds in [3, 5, 10] {
            let choice = timerMenu.add(Localization.seconds(seconds), "timer", #selector(captureTimed(_:)), target: self)
            choice.tag = seconds
        }
        timer.submenu = timerMenu
        menu.addItem(timer)
        menu.addItem(.separator())
        for (title, icon, action, key) in [
            ("Record Screen", "record.circle", #selector(recordScreen), "0"),
            ("Record Area", "rectangle.dashed.badge.record", #selector(recordArea), "2"),
            ("Record Window", "macwindow", #selector(recordWindow), "6"),
        ] {
            let record = entry(title, icon, action, key)
            record.keyEquivalentModifierMask = [.command, .shift, .option]
            menu.addItem(record)
        }
        menu.addItem(.separator())
        menu.addItem(entry("Capture Text", "text.viewfinder", #selector(captureText), "7"))
        menu.addItem(entry("Capture and Pin", "pin", #selector(capturePin), "8"))
        menu.addItem(entry("Read QR Code", "qrcode.viewfinder", #selector(captureCode), "1"))
        menu.addItem(.separator())
        let recent = NSMenuItem(title: tr("Recent Captures"), action: nil, keyEquivalent: "")
        recent.setSymbol("clock.arrow.circlepath")
        recentMenu = NSMenu()
        recentMenu.delegate = self
        recent.submenu = recentMenu
        menu.addItem(recent)
        menu.addItem(entry("Open Screenshots Folder", "folder", #selector(openFolder), ""))
        menu.addItem(entry("Cloud Links…", "link", #selector(openCloudLinks), ""))
        loginItem = NSMenuItem(title: tr("Launch at Login"), action: #selector(toggleLogin), keyEquivalent: "")
        loginItem.target = self
        loginItem.setSymbol("power")
        menu.addItem(loginItem)
        let language = NSMenuItem(title: tr("Language"), action: nil, keyEquivalent: "")
        language.setSymbol("globe")
        let languages = NSMenu()
        for (choice, title) in [(Language.system, tr("Same as System")), (.english, "English"), (.ukrainian, "Українська")] {
            let option = languages.addItem(withTitle: title, action: #selector(chooseLanguage(_:)), keyEquivalent: "")
            option.target = self
            option.representedObject = choice.rawValue
            option.state = Localization.choice == choice ? .on : .off
        }
        language.submenu = languages
        menu.addItem(language)
        menu.addItem(.separator())
        let quit = menu.addItem(withTitle: tr("Quit Memento"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.setSymbol("xmark.circle")
        statusItem?.menu = menu
    }

    @objc private func chooseLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let choice = Language(rawValue: raw) else { return }
        Localization.choice = choice
        buildStatusMenu()
        Toast.show(tr("Language: %@", Localization.isUkrainian ? "Українська" : "English"), symbol: "globe")
    }

    func applicationWillTerminate(_ notification: Notification) {
        Editor.saveAll()
    }

    private func entry(_ title: String, _ icon: String, _ action: Selector, _ key: String) -> NSMenuItem {
        let item = NSMenuItem(title: tr(title), action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = [.command, .shift]
        item.setSymbol(icon)
        item.target = self
        return item
    }

    private func buildMainMenu() {
        let main = NSMenu()

        let appMenu = NSMenu()
        appMenu.add("Quit Memento", "xmark.circle", #selector(NSApplication.terminate(_:)), key: "q")
        let appItem = NSMenuItem()
        appItem.submenu = appMenu
        main.addItem(appItem)

        let fileMenu = NSMenu(title: "File")
        fileMenu.add("Save", "square.and.arrow.down", #selector(Canvas.saveDocument(_:)), key: "s")
        fileMenu.add("Close", "xmark", #selector(NSWindow.performClose(_:)), key: "w")
        let fileItem = NSMenuItem()
        fileItem.submenu = fileMenu
        main.addItem(fileItem)

        let editMenu = NSMenu(title: "Edit")
        editMenu.add("Undo", "arrow.uturn.backward", #selector(Canvas.undo(_:)), key: "z")
        editMenu.add("Cut", "scissors", #selector(NSText.cut(_:)), key: "x")
        editMenu.add("Copy", "doc.on.doc", #selector(NSText.copy(_:)), key: "c")
        editMenu.add("Paste", "doc.on.clipboard", #selector(NSText.paste(_:)), key: "v")
        editMenu.add("Select All", "checklist", #selector(NSText.selectAll(_:)), key: "a")
        let editItem = NSMenuItem()
        editItem.submenu = editMenu
        main.addItem(editItem)

        let viewMenu = NSMenu(title: "View")
        viewMenu.add("Zoom to Fit", "arrow.up.left.and.arrow.down.right", #selector(Canvas.zoomToFit(_:)), key: "0")
        viewMenu.add("Actual Size", "1.magnifyingglass", #selector(Canvas.zoomActualSize(_:)), key: "1")
        viewMenu.add("Zoom In", "plus.magnifyingglass", #selector(Canvas.zoomIn(_:)), key: "=")
        viewMenu.add("Zoom Out", "minus.magnifyingglass", #selector(Canvas.zoomOut(_:)), key: "-")
        let viewItem = NSMenuItem()
        viewItem.submenu = viewMenu
        main.addItem(viewItem)

        NSApp.mainMenu = main
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        if menu === recentMenu {
            rebuildRecent()
            return
        }
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    private func rebuildRecent() {
        recentMenu.removeAllItems()
        let records = History.recent(12)
        guard !records.isEmpty else {
            let empty = recentMenu.addItem(withTitle: tr("No captures yet"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            return
        }
        let formatter = DateFormatter()
        formatter.doesRelativeDateFormatting = true
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        formatter.locale = Localization.locale
        for record in records {
            var title = formatter.string(from: record.date)
            if let size = History.size(of: record) {
                title += "  ·  \(Int(size.width)) × \(Int(size.height))"
            }
            let item = NSMenuItem(title: title, action: #selector(openRecent(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = record.folder
            if let thumb = History.thumbnail(record), thumb.size.width > 0, thumb.size.height > 0 {
                let fit = min(80 / thumb.size.width, 40 / thumb.size.height)
                thumb.size = NSSize(width: (thumb.size.width * fit).rounded(), height: (thumb.size.height * fit).rounded())
                item.image = thumb
                if #available(macOS 27.0, *) {
                    item.preferredImageVisibility = .visible
                }
            }
            recentMenu.addItem(item)
        }
        recentMenu.addItem(.separator())
        recentMenu.add("Clear History", "trash", #selector(clearHistory), target: self)
    }

    @objc private func openRecent(_ sender: NSMenuItem) {
        guard let folder = sender.representedObject as? URL else { return }
        let record = History.Record(folder: folder)
        guard let loaded = History.load(record) else {
            Toast.show("This capture is gone", symbol: "exclamationmark.triangle")
            return
        }
        Editor(image: loaded.image, record: record, state: loaded.state).show()
    }

    @objc private func clearHistory() {
        History.clear()
        Toast.show("History cleared", symbol: "trash")
    }

    // MARK: Captures

    private func capture(_ how: (@escaping (NSImage?) -> Void) -> Void, then: @escaping (NSImage) -> Void) {
        guard !capturing else { return }
        capturing = true
        how { [weak self] image in
            self?.capturing = false
            if let image { then(image) }
        }
    }

    @objc private func captureArea() {
        capture(Capture.area, then: Captured.deliver)
    }

    @objc private func captureWindow() {
        capture(Capture.window, then: Captured.deliver)
    }

    @objc private func captureScreen() {
        capture(Capture.screen, then: Captured.deliver)
    }

    @objc private func captureScrolling() {
        ScrollSession.toggle(horizontal: false)
    }

    @objc private func recordScreen() {
        Recorder.toggle(.screen)
    }

    @objc private func recordArea() {
        Recorder.toggle(.area)
    }

    @objc private func recordWindow() {
        Recorder.toggle(.window)
    }

    @objc private func stopRecording() {
        Recorder.current?.stopOrCancel()
    }

    /// A red dot in the menu bar while recording, and Stop at the top of the menu.
    private func recordingChanged() {
        if Recorder.isRecording {
            let dot = NSImage(systemSymbolName: "record.circle.fill", accessibilityDescription: tr("Recording"))?
                .withSymbolConfiguration(.init(pointSize: 15, weight: .medium).applying(.init(paletteColors: [.white, .systemRed])))
            dot?.isTemplate = false
            statusItem?.button?.image = dot
        } else {
            statusItem?.button?.image = Icons.menuBar
        }
        buildStatusMenu()
    }

    @objc private func captureScrollingSideways() {
        ScrollSession.toggle(horizontal: true)
    }

    /// Pick the area first, then there is time to open a menu or hover over something before the shot.
    @objc private func captureTimed(_ sender: NSMenuItem) {
        let seconds = max(1, sender.tag)
        let previous = NSWorkspace.shared.frontmostApplication
        Selection.pick(hint: tr("Drag over the area: it is captured %d seconds later  ·  Esc cancels", seconds), { [weak self] rect, _ in
            previous?.activate()
            self?.countdown(seconds) {
                Capture.rect(rect) { image in
                    if let image { Captured.deliver(image) }
                }
            }
        }, cancelled: {
            previous?.activate()
        })
    }

    private func countdown(_ left: Int, then: @escaping () -> Void) {
        guard left > 0 else {
            Toast.hide()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: then)
            return
        }
        Toast.show("\(left)", symbol: "timer")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.countdown(left - 1, then: then)
        }
    }

    @objc private func captureCode() {
        capture(Capture.area) { Codes.copy(from: $0) }
    }

    @objc private func captureText() {
        capture(Capture.area) { OCR.copyText(from: $0) }
    }

    @objc private func capturePin() {
        capture(Capture.area) { image in
            History.add(image)
            Pin.show(image)
        }
    }

    @objc private func openFolder() {
        try? FileManager.default.createDirectory(at: Storage.folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(Storage.folder)
    }

    @objc private func openCloudLinks() {
        CloudSettings.show()
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            Toast.show("Could not change Launch at Login", symbol: "exclamationmark.triangle")
        }
    }
}
