import AppKit
import Carbon.HIToolbox
import ScreenCaptureKit

final class ScrollSession: NSObject {
    private static var current: ScrollSession?
    /// Sideways: frames are turned a quarter for the stitcher and the result turned back.
    private let horizontal: Bool

    // Made once the border and the controls are on screen: a filter leaves out only the windows that
    // existed when it was made.
    private var filter: SCContentFilter?
    private let displayID: CGDirectDisplayID
    private let config: SCStreamConfiguration
    private let scale: CGFloat
    // The area in points from the display's top-left corner. The whole display is captured and the area
    // is cut out here: sourceRect alone came back slightly larger than asked on scaled displays.
    private let area: CGRect
    private let displayWidth: CGFloat
    private let stitcher = Stitcher()
    private let queue = DispatchQueue(label: "memento.stitch", qos: .userInitiated)
    private let border: NSPanel
    private let controls: NSPanel
    private let status = NSTextField(labelWithString: "Scroll down slowly")
    private var timer: Timer?
    private var busy = false
    private var done = false

    // Auto-scroll: scroll events are posted at the centre of the area until the page stops moving.
    private let auto: Bool
    private let center: CGPoint
    private var stepPoints: CGFloat
    private var lastStep: CGFloat = 0
    private var direction: CGFloat = 1
    private var movedOnce = false
    private var stillCount = 0
    private var lostCount = 0
    // Its own event source with no suppression: by default every posted event freezes the user's
    // mouse and keyboard for a quarter of a second.
    private let eventSource: CGEventSource? = {
        let source = CGEventSource(stateID: .privateState)
        source?.localEventsSuppressionInterval = 0
        return source
    }()

    static func toggle(horizontal: Bool) {
        if let current {
            current.finish()
            return
        }
        let previous = NSWorkspace.shared.frontmostApplication
        let hint = tr(horizontal ? "Drag over the area you will scroll sideways  ·  Esc cancels" : "Drag over the area you will scroll  ·  Esc cancels")
        Selection.pick(hint: hint, { rect, screen in
            previous?.activate()
            guard let session = ScrollSession(rect: rect, screen: screen, horizontal: horizontal) else {
                Toast.show("Could not start scrolling capture", symbol: "exclamationmark.triangle")
                return
            }
            current = session
            session.begin()
        }, cancelled: {
            previous?.activate()
        })
    }

    private init?(rect: NSRect, screen: NSScreen, horizontal: Bool) {
        let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        guard let id = number?.uint32Value else { return nil }
        self.horizontal = horizontal
        displayID = id
        scale = screen.backingScaleFactor
        config = SCStreamConfiguration()
        area = CGRect(
            x: rect.minX - screen.frame.minX,
            y: screen.frame.maxY - rect.maxY,
            width: rect.width,
            height: rect.height
        )
        displayWidth = screen.frame.width
        config.width = Int(screen.frame.width * scale)
        config.height = Int(screen.frame.height * scale)
        config.showsCursor = false
        config.captureResolution = .best

        auto = CGPreflightPostEventAccess() || CGRequestPostEventAccess()
        // Near the left edge (line numbers in an editor), so no hover popup opens over the content.
        center = CGPoint(x: rect.minX + 6, y: (NSScreen.screens.first?.frame.maxY ?? 0) - rect.midY)
        stepPoints = max(40, (horizontal ? rect.width : rect.height) * 0.6)

        border = NSPanel(contentRect: rect.insetBy(dx: -6, dy: -6), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        controls = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        super.init()

        border.isOpaque = false
        border.backgroundColor = .clear
        border.ignoresMouseEvents = true
        border.hasShadow = false
        border.level = .statusBar
        border.isReleasedWhenClosed = false
        border.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        border.contentView = DashedBorder()

        buildControls(below: rect, on: screen)
    }

    private func buildControls(below rect: NSRect, on screen: NSScreen) {
        let icon = NSImageView(image: symbol(horizontal ? "arrow.right.circle.fill" : "arrow.down.circle.fill", "Scroll", size: 16))
        status.stringValue = tr(horizontal ? "Scroll right slowly" : "Scroll down slowly")
        icon.contentTintColor = .controlAccentColor
        status.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        status.textColor = .white
        status.lineBreakMode = .byTruncatingTail

        let cancel = NSButton(title: tr("Cancel"), target: self, action: #selector(cancel))
        cancel.controlSize = .large
        let finish = NSButton(title: tr("Done"), target: self, action: #selector(finish))
        finish.controlSize = .large
        finish.bezelColor = .controlAccentColor

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let stack = NSStackView(views: [icon, status, spacer, cancel, finish])
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 16, bottom: 0, right: 10)

        let size = NSSize(width: 420, height: 52)
        let visible = screen.visibleFrame
        let x = min(max(rect.midX - size.width / 2, visible.minX + 8), visible.maxX - size.width - 8)
        var y = rect.minY - size.height - 14
        if y < visible.minY {
            y = rect.maxY + 14
        }
        if y + size.height > visible.maxY {
            y = rect.minY + 14
        }

        let background = HUD(frame: NSRect(origin: .zero, size: size), radius: 16)
        stack.frame = background.bounds
        background.addSubview(stack)

        controls.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: size), display: false)
        controls.contentView = background
        controls.isOpaque = false
        controls.backgroundColor = .clear
        controls.hasShadow = true
        controls.level = .statusBar
        controls.isReleasedWhenClosed = false
        controls.isMovableByWindowBackground = true
        controls.becomesKeyOnlyIfNeeded = true
        controls.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    private func begin() {
        border.orderFrontRegardless()
        controls.orderFrontRegardless()
        status.stringValue = tr("Getting ready…")
        SCShareableContent.getExcludingDesktopWindows(false, onScreenWindowsOnly: false) { [weak self] content, _ in
            DispatchQueue.main.async {
                guard let self, !self.done else { return }
                guard let content, let display = content.displays.first(where: { $0.displayID == self.displayID }) else {
                    Toast.show("Allow Screen Recording for Memento in System Settings", symbol: "lock")
                    self.cancel()
                    return
                }
                let me = ProcessInfo.processInfo.processIdentifier
                self.filter = SCContentFilter(
                    display: display,
                    excludingApplications: content.applications.filter { $0.processID == me },
                    exceptingWindows: []
                )
                self.start()
            }
        }
    }

    private static let escapeHotKey: UInt32 = 90

    private func start() {
        // Esc anywhere stops scrolling and keeps what has been captured.
        HotKeys.register(id: ScrollSession.escapeHotKey, keyCode: kVK_Escape, modifiers: 0) { [weak self] in
            self?.finish()
        }
        if auto {
            status.stringValue = tr("Scrolling…  Esc stops")
            grab { [weak self] step in self?.advance(after: step) }
            return
        }
        Toast.show("Allow Accessibility for Memento to scroll automatically", symbol: "hand.raised")
        timer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
            self?.tick()
        }
        tick()
    }

    private func tick() {
        guard !busy, !done else { return }
        busy = true
        grab { [weak self] _ in self?.busy = false }
    }

    private func grab(_ then: @escaping (Stitcher.Step) -> Void) {
        guard let filter, !done else { return }
        SCScreenshotManager.captureImage(contentFilter: filter, configuration: config) { [weak self] screenshot, error in
            guard let self else { return }
            let frame = screenshot.flatMap(self.cut)
            guard let image = self.horizontal ? frame.flatMap({ rotated($0, clockwise: true) }) : frame else {
                DispatchQueue.main.async {
                    let message = error == nil ? "Could not capture this area" : "Allow Screen Recording for Memento in System Settings"
                    Toast.show(message, symbol: "exclamationmark.triangle")
                    self.cancel()
                }
                return
            }
            self.queue.async {
                let step = self.stitcher.add(image)
                let height = self.stitcher.pixelHeight
                DispatchQueue.main.async {
                    self.report(step, height: height)
                    then(step)
                }
            }
        }
    }

    private func cut(_ screenshot: CGImage) -> CGImage? {
        let factor = CGFloat(screenshot.width) / displayWidth
        let crop = CGRect(
            x: area.minX * factor,
            y: area.minY * factor,
            width: area.width * factor,
            height: area.height * factor
        ).integral
        return screenshot.cropping(to: crop)
    }

    private func advance(after step: Stitcher.Step) {
        guard !done else { return }
        switch step {
        case .full:
            finish()
            return
        case .first:
            break
        case .moved:
            movedOnce = true
            stillCount = 0
            lostCount = 0
        case .still:
            stillCount += 1
            if stillCount >= 3 {
                finish()
                return
            }
            // Nothing moved on the first tries: this app scrolls the other way round.
            if !movedOnce, stillCount == 2 {
                direction = -direction
            }
        case .lost:
            lostCount += 1
            if lostCount > 4 {
                if !movedOnce {
                    Toast.show("Could not follow this page: try scrolling by hand", symbol: "exclamationmark.triangle")
                }
                finish()
                return
            }
            scroll(by: -lastStep)
            stepPoints = max(40, stepPoints / 2)
            lastStep = 0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                self?.grab { self?.advance(after: $0) }
            }
            return
        }
        lastStep = stepPoints * direction
        scroll(by: lastStep)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.grab { self?.advance(after: $0) }
        }
    }

    /// Positive points scroll the content down, as a wheel would.
    private func scroll(by points: CGFloat) {
        var remaining = Int(points.rounded())
        while remaining != 0 {
            let chunk = remaining > 0 ? min(remaining, 40) : max(remaining, -40)
            let event = CGEvent(
                scrollWheelEvent2Source: eventSource,
                units: .pixel,
                wheelCount: 2,
                wheel1: horizontal ? 0 : Int32(-chunk),
                wheel2: horizontal ? Int32(-chunk) : 0,
                wheel3: 0
            )
            event?.location = center
            event?.post(tap: .cghidEventTap)
            remaining -= chunk
        }
    }

    private func report(_ step: Stitcher.Step, height: Int) {
        guard !done else { return }
        switch step {
        case .lost:
            status.stringValue = tr(auto ? "Catching up…" : (horizontal ? "Too fast: scroll back a bit" : "Too fast: scroll back up a bit"))
        case .full:
            status.stringValue = tr(horizontal ? "Maximum width reached" : "Maximum height reached")
        case .first, .moved, .still:
            let manual = horizontal ? "Scroll right slowly…  Esc stops" : "Scroll down slowly…  Esc stops"
            status.stringValue = tr(auto ? "Scrolling…  Esc stops" : manual)
        }
    }

    @objc private func finish() {
        guard !done else { return }
        done = true
        timer?.invalidate()
        status.stringValue = tr("Stitching…")
        queue.async {
            var composed = self.stitcher.composedImage()
            if self.horizontal {
                composed = composed.flatMap { rotated($0, clockwise: false) }
            }
            DispatchQueue.main.async {
                self.close()
                guard let composed else { return }
                let size = NSSize(width: CGFloat(composed.width) / self.scale, height: CGFloat(composed.height) / self.scale)
                Captured.deliver(NSImage(cgImage: composed, size: size))
            }
        }
    }

    @objc private func cancel() {
        done = true
        timer?.invalidate()
        close()
    }

    private func close() {
        HotKeys.unregister(id: ScrollSession.escapeHotKey)
        border.orderOut(nil)
        controls.orderOut(nil)
        if ScrollSession.current === self {
            ScrollSession.current = nil
        }
    }
}
