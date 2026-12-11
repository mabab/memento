import AppKit
import AVFoundation

extension Recorder {
    // MARK: Controls

    func buildControls() {
        soundToggle.isOn = false
        for toggle in [cameraToggle, microphoneToggle, soundToggle] {
            toggle.target = self
            toggle.action = #selector(sourceTapped(_:))
        }

        status.font = .systemFont(ofSize: 13, weight: .medium)
        status.textColor = .white
        status.lineBreakMode = .byTruncatingTail
        status.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let devices = CapsuleButton(title: "", symbol: "chevron.down", fill: NSColor.white.withAlphaComponent(0.14), target: self, action: #selector(devicesTapped(_:)))
        devices.toolTip = tr("Camera and microphone")
        devices.setAccessibilityLabel(devices.toolTip)
        devicesButton = devices
        let effects = CapsuleButton(title: tr("Effects"), symbol: "wand.and.stars", fill: NSColor.white.withAlphaComponent(0.14), target: self, action: #selector(effectsTapped(_:)))
        effects.toolTip = tr("Background, face stickers and colour for the camera")
        effectsButton = effects
        let cancel = CapsuleButton(title: tr("Cancel"), symbol: nil, fill: NSColor.white.withAlphaComponent(0.14), target: self, action: #selector(cancelTapped))
        let start = CapsuleButton(title: tr("Start Recording"), symbol: "record.circle", fill: .systemRed, target: self, action: #selector(startTapped))
        start.keyEquivalent = "\r"
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        setupRow = NSStackView(views: [cameraToggle, microphoneToggle, soundToggle, devices, effects, status, spacer, cancel, start])
        setupRow.setCustomSpacing(4, after: soundToggle)
        setupRow.setCustomSpacing(16, after: effects)

        let dot = NSImageView(image: symbol("record.circle.fill", "Recording", size: 17))
        dot.contentTintColor = .systemRed
        timeLabel.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
        timeLabel.textColor = .white
        let discard = CapsuleButton(title: "", symbol: "trash", fill: NSColor.white.withAlphaComponent(0.14), target: self, action: #selector(discardTapped))
        discard.toolTip = tr("Discard the recording")
        discard.setAccessibilityLabel(discard.toolTip)
        let stop = CapsuleButton(title: tr("Stop"), symbol: "stop.fill", fill: .systemRed, target: self, action: #selector(stopTapped))
        let gap = NSView()
        gap.setContentHuggingPriority(.defaultLow, for: .horizontal)
        recordingRow = NSStackView(views: [dot, timeLabel, gap, discard, stop])
        recordingRow.isHidden = true

        // Room for the countdown text between the switches and the buttons.
        let width = max(420, ceil(setupRow.fittingSize.width) + 24 + 110)
        let size = NSSize(width: width, height: 60)
        let background = HUD(frame: NSRect(origin: .zero, size: size), radius: 30)
        for row in [setupRow, recordingRow] {
            row.orientation = .horizontal
            row.alignment = .centerY
            row.spacing = 8
            row.translatesAutoresizingMaskIntoConstraints = false
            background.addSubview(row)
            NSLayoutConstraint.activate([
                row.leadingAnchor.constraint(equalTo: background.leadingAnchor, constant: 12),
                row.trailingAnchor.constraint(equalTo: background.trailingAnchor, constant: -12),
                row.centerYAnchor.constraint(equalTo: background.centerYAnchor),
            ])
        }
        recordingRow.edgeInsets = NSEdgeInsets(top: 0, left: 6, bottom: 0, right: 0)

        let visible = screen.visibleFrame
        var origin = NSPoint(x: visible.midX - size.width / 2, y: visible.minY + 28)
        if let area {
            origin.x = min(max(area.midX - size.width / 2, visible.minX + 8), visible.maxX - size.width - 8)
            origin.y = area.minY - size.height - 16
            if origin.y < visible.minY { origin.y = area.maxY + 16 }
            if origin.y + size.height > visible.maxY { origin.y = area.minY + 16 }
        }
        controls.setFrame(NSRect(origin: origin, size: size), display: false)
        controls.contentView = background
        controls.isOpaque = false
        controls.backgroundColor = .clear
        controls.hasShadow = true
        controls.level = .statusBar
        controls.isReleasedWhenClosed = false
        controls.isMovableByWindowBackground = true
        controls.becomesKeyOnlyIfNeeded = true
        controls.hidesOnDeactivate = false
        controls.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    func showSetup() {
        border?.orderFrontRegardless()
        controls.orderFrontRegardless()
        sourcesChanged()
    }

    @objc private func devicesTapped(_ sender: NSButton) {
        guard phase == .setup else { return }
        let menu = NSMenu()
        for (title, devices, current) in [
            (tr("Camera"), Devices.cameras, Devices.camera),
            (tr("Microphone"), Devices.microphones, Devices.microphone),
        ] {
            if !menu.items.isEmpty {
                menu.addItem(.separator())
            }
            menu.addItem(.sectionHeader(title: title))
            if devices.isEmpty {
                let none = menu.addItem(withTitle: tr("None found"), action: nil, keyEquivalent: "")
                none.isEnabled = false
            }
            for device in devices {
                let item = menu.addItem(withTitle: device.localizedName, action: #selector(deviceChosen(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = device
                item.state = device.uniqueID == current?.uniqueID ? .on : .off
            }
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 6), in: sender)
    }

    @objc private func effectsTapped(_ sender: NSButton) {
        guard phase == .setup else { return }
        let menu = NSMenu()
        addBackgrounds(to: menu)
        menu.addItem(.separator())
        addEffects(to: menu)
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 6), in: sender)
    }

    /// Original, blur, and a submenu of gradients and a picture to put behind the person.
    private func addBackgrounds(to menu: NSMenu) {
        let current = CameraBackground.current
        menu.addItem(.sectionHeader(title: tr("Background")))
        func add(_ title: String, _ background: CameraBackground, to menu: NSMenu, image: NSImage? = nil) {
            let item = menu.addItem(withTitle: title, action: #selector(backgroundChosen(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = background
            item.state = background == current ? .on : .off
            item.image = image
        }
        add(tr("As it is"), .original, to: menu)
        add(tr("Blur"), .blur, to: menu)

        let replace = NSMenu()
        for (index, name) in CameraBackground.gradientNames.enumerated() where Backdrop.gradients.indices.contains(index) {
            add(tr(name), .gradient(index), to: replace, image: swatch(index))
        }
        replace.addItem(.separator())
        if let picture = CameraBackground.lastPicture {
            add(picture.deletingPathExtension().lastPathComponent, .picture(picture), to: replace)
        }
        let choose = replace.addItem(withTitle: tr("Choose a Picture…"), action: #selector(choosePicture), keyEquivalent: "")
        choose.target = self
        let item = menu.addItem(withTitle: tr("Replace"), action: nil, keyEquivalent: "")
        item.submenu = replace
        if case .gradient = current { item.state = .on }
        if case .picture = current { item.state = .on }
    }

    /// Face stickers or a hidden face, and a colour look, each in its own submenu.
    private func addEffects(to menu: NSMenu) {
        menu.addItem(.sectionHeader(title: tr("Effects")))
        let faces = NSMenu()
        for face in FaceEffect.allCases {
            if face == .blur || face == .sunglasses {
                faces.addItem(.separator())
            }
            let item = faces.addItem(withTitle: tr(face.title), action: #selector(faceChosen(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = face.rawValue
            item.state = face == FaceEffect.current ? .on : .off
        }
        let face = menu.addItem(withTitle: tr("Face"), action: nil, keyEquivalent: "")
        face.submenu = faces
        face.state = FaceEffect.current == .none ? .off : .on

        let colours = NSMenu()
        for filter in CameraFilter.allCases {
            if filter == .mono {
                colours.addItem(.separator())
            }
            let item = colours.addItem(withTitle: tr(filter.title), action: #selector(filterChosen(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = filter.rawValue
            item.state = filter == CameraFilter.current ? .on : .off
        }
        let colour = menu.addItem(withTitle: tr("Colour"), action: nil, keyEquivalent: "")
        colour.submenu = colours
        colour.state = CameraFilter.current == .none ? .off : .on
    }

    @objc private func faceChosen(_ sender: NSMenuItem) {
        guard phase == .setup, let face = (sender.representedObject as? String).flatMap(FaceEffect.init) else { return }
        FaceEffect.current = face
        effectsChanged()
    }

    @objc private func filterChosen(_ sender: NSMenuItem) {
        guard phase == .setup, let filter = (sender.representedObject as? String).flatMap(CameraFilter.init) else { return }
        CameraFilter.current = filter
        effectsChanged()
    }

    /// Shows the change in the bubble, turning the camera on if it was off.
    private func effectsChanged() {
        camera?.refreshEffects()
        if !cameraToggle.isOn {
            cameraToggle.isOn = true
            sourcesChanged()
        }
    }

    private func swatch(_ index: Int) -> NSImage {
        let colors = Backdrop.gradients[index]
        return NSImage(size: NSSize(width: 16, height: 16), flipped: false) { rect in
            let shape = NSBezierPath(roundedRect: rect.insetBy(dx: 1, dy: 1), xRadius: 4, yRadius: 4)
            NSGradient(starting: colors.0, ending: colors.1)?.draw(in: shape, angle: -45)
            return true
        }
    }

    @objc private func backgroundChosen(_ sender: NSMenuItem) {
        guard phase == .setup, let background = sender.representedObject as? CameraBackground else { return }
        useBackground(background)
    }

    @objc private func choosePicture() {
        guard phase == .setup else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.message = tr("A picture to show behind you in the camera bubble")
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        useBackground(.picture(url))
    }

    private func useBackground(_ background: CameraBackground) {
        CameraBackground.current = background
        effectsChanged()
    }

    @objc private func deviceChosen(_ sender: NSMenuItem) {
        guard phase == .setup, let device = sender.representedObject as? AVCaptureDevice else { return }
        let inUse = device.uniqueID == (device.hasMediaType(.video) ? Devices.camera : Devices.microphone)?.uniqueID
        Devices.choose(device)
        if device.hasMediaType(.video) {
            // Show the new camera in the bubble straight away; the one in use keeps its bubble where it is.
            if !inUse {
                camera?.close()
                camera = nil
            }
            cameraToggle.isOn = true
        } else {
            microphoneToggle.isOn = true
        }
        sourcesChanged()
    }

    @objc private func sourceTapped(_ sender: SourceToggle) {
        sender.isOn.toggle()
        sourcesChanged()
    }

    @objc private func sourcesChanged() {
        guard phase == .setup else { return }
        if cameraToggle.isOn {
            showCamera()
        } else {
            camera?.close()
            camera = nil
        }
    }

    private func showCamera() {
        guard camera == nil else { return }
        Permission.request(.video) { [weak self] granted in
            guard let self, self.phase == .setup, self.camera == nil else { return }
            guard granted else {
                Toast.show("Allow Camera for Memento in System Settings", symbol: "video.slash")
                self.cameraToggle.isOn = false
                return
            }
            guard let bubble = CameraBubble(near: self.area ?? self.screen.visibleFrame) else {
                Toast.show("No camera found", symbol: "video.slash")
                self.cameraToggle.isOn = false
                return
            }
            self.camera = bubble
            bubble.show()
        }
    }

    @objc private func startTapped() {
        guard phase == .setup else { return }
        phase = .countdown
        for toggle in [cameraToggle, microphoneToggle, soundToggle] {
            toggle.isEnabled = false
        }
        devicesButton?.isEnabled = false
        effectsButton?.isEnabled = false
        let go = { [weak self] in
            self?.countdown(3)
        }
        guard microphoneToggle.isOn else {
            go()
            return
        }
        Permission.request(.audio) { [weak self] granted in
            if !granted {
                Toast.show("Allow Microphone for Memento in System Settings", symbol: "mic.slash")
                self?.microphoneToggle.isOn = false
            }
            go()
        }
    }

    func countdown(_ left: Int) {
        guard phase == .countdown else { return }
        guard left > 0 else {
            Toast.hide()
            status.stringValue = ""
            beginCapture()
            return
        }
        status.stringValue = tr("Starting in %d…", left)
        Toast.show("\(left)", symbol: "record.circle")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.countdown(left - 1)
        }
    }
}
