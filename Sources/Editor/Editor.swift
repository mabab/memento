import AppKit

extension NSToolbarItem.Identifier {
    static let tools = Self("tools")
    static let colors = Self("colors")
    static let style = Self("style")
    static let undo = Self("undo")
    static let combine = Self("combine")
    static let backdrop = Self("backdrop")
    static let redact = Self("redact")
    static let recognize = Self("recognize")
    static let pin = Self("pin")
    static let save = Self("save")
    static let share = Self("share")
    static let link = Self("link")
    static let copy = Self("copy")
}

final class Editor: NSObject, NSToolbarDelegate, NSSharingServicePickerToolbarItemDelegate {
    static var open = Set<Editor>()
    private static let palette: [NSColor] = [.systemRed, .systemOrange, .systemYellow, .systemGreen, .systemBlue, .black, .white]
    let window: NSWindow
    let canvas: Canvas
    private let record: History.Record?
    private let scroll = BoardScrollView()
    let board = Board(frame: .zero)
    let tools: NSSegmentedControl
    let dots = ColorDots(colors: Editor.palette)
    let sizes = NSSegmentedControl(
        images: [symbol("textformat.size.smaller", "Smaller"), symbol("textformat.size.larger", "Larger")],
        trackingMode: .momentary,
        target: nil,
        action: nil
    )
    let textStyles = NSSegmentedControl(
        images: [symbol("character", "Plain text"), symbol("a.square", "Outlined text"), symbol("a.square.fill", "Text on a plate")],
        trackingMode: .selectOne,
        target: nil,
        action: nil
    )
    var backdropItem: NSToolbarItem?
    var shareCache: (key: Data, file: URL)?
    let shareFolder = UUID().uuidString

    private static let toolList: [(Tool, String, String)] = [
        (.select, "cursorarrow", "Select and move (V)"),
        (.arrow, "arrow.up.right", "Arrow (A)"),
        (.rect, "rectangle", "Box with a comment (R): type right after drawing, double-click to edit"),
        (.text, "textformat", "Text (T). Double-click a text to edit it"),
        (.highlight, "highlighter", "Highlighter (H): a stroke along a line of text fits the line"),
        (.counter, "1.circle", "Numbered steps (N): click to place 1, 2, 3…, then type a caption if you like"),
        (.spotlight, "flashlight.on.fill", "Spotlight (S): dims everything else"),
        (.blur, "square.grid.3x3.fill", "Blur (B)"),
        (.crop, "crop", "Crop (C)"),
        (.measure, "ruler", "Measure in pixels (M)"),
        (.picker, "eyedropper", "Pick a colour (I): copies its hex code"),
    ]

    /// Opens a picture. A capture from the history comes with its record and saved marks; anything else
    /// gets a new history entry.
    init(image: NSImage, record: History.Record? = nil, state: EditState? = nil) {
        canvas = Canvas(image: image, state: state)
        self.record = record ?? History.add(image)

        let size = canvas.frame.size
        let visible = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let maxWidth = visible.width * 0.9
        let maxHeight = visible.height * 0.85 - 60
        let fit = min(1, (maxWidth - 48) / size.width, (maxHeight - 48) / size.height)
        let width = min(maxWidth, max(1080, size.width * fit + 48))
        let height = max(360, size.height * fit + 48)

        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        tools = NSSegmentedControl(
            images: Editor.toolList.map { symbol($0.1, $0.2) },
            trackingMode: .selectOne,
            target: nil,
            action: nil
        )

        super.init()

        canvas.editor = self
        window.title = "Memento"
        window.titleVisibility = .hidden
        window.toolbarStyle = .unified
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: min(1080, maxWidth), height: 360)

        tools.target = self
        tools.action = #selector(toolChanged)
        tools.selectedSegment = Tool.arrow.rawValue
        for (index, entry) in Editor.toolList.enumerated() {
            tools.setToolTip(tr(entry.2), forSegment: index)
        }
        dots.onChange = { [weak self] color in
            guard let self else { return }
            self.canvas.apply(color: color)
            self.window.makeFirstResponder(self.canvas)
        }
        sizes.target = self
        sizes.action = #selector(sizeChanged)
        sizes.setToolTip(tr("Smaller: the selected mark, or the next ones"), forSegment: 0)
        sizes.setToolTip(tr("Larger: the selected mark, or the next ones"), forSegment: 1)
        textStyles.target = self
        textStyles.action = #selector(textStyleChanged)
        textStyles.selectedSegment = TextStyle.plain.rawValue
        textStyles.setToolTip(tr("Plain text"), forSegment: 0)
        textStyles.setToolTip(tr("Outlined text"), forSegment: 1)
        textStyles.setToolTip(tr("Text on a coloured plate"), forSegment: 2)

        let toolbar = NSToolbar(identifier: "MementoEditor")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        window.toolbar = toolbar

        board.wantsLayer = true
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
        shadow.shadowBlurRadius = 18
        shadow.shadowOffset = NSSize(width: 0, height: -4)
        canvas.wantsLayer = true
        canvas.shadow = shadow
        board.addSubview(canvas)
        layoutBoard()

        scroll.frame = NSRect(x: 0, y: 0, width: width, height: height)
        scroll.autoresizingMask = [.width, .height]
        scroll.contentView = CenteringClipView()
        scroll.documentView = board
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        scroll.allowsMagnification = true
        scroll.minMagnification = 0.02
        scroll.maxMagnification = 8
        scroll.backgroundColor = .underPageBackgroundColor
        window.contentView = scroll
        window.center()
    }

    /// Room around the picture, so it can be dragged about like on a whiteboard.
    private func layoutBoard() {
        let size = canvas.frame.size
        let pad = max(400, max(size.width, size.height) * 0.6)
        board.setFrameSize(NSSize(width: size.width + pad * 2, height: size.height + pad * 2))
        canvas.setFrameOrigin(NSPoint(x: pad, y: pad))
        board.needsDisplay = true
        window.invalidateCursorRects(for: board)
    }

    /// The picture changed size: crop, background or another screenshot added.
    func boardChanged() {
        layoutBoard()
        zoomToFit()
    }

    // MARK: Actions

    func show() {
        Editor.open.insert(self)
        WindowKeeper.keep(window) { [weak self] in
            guard let self else { return }
            self.saveHistory()
            Editor.open.remove(self)
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        window.layoutIfNeeded()
        zoomToFit()
        window.makeFirstResponder(canvas)
    }

    /// Writes the marks into the history, so the capture opens again as it was left.
    func saveHistory() {
        canvas.commitText()
        guard let record, canvas.changed else { return }
        History.save(record, image: canvas.imageChanged ? canvas.image : nil, state: canvas.state, preview: canvas.rendered())
    }

    static func saveAll() {
        open.forEach { $0.saveHistory() }
    }

    func zoomToFit() {
        scroll.fit(canvas.frame.insetBy(dx: -24, dy: -24))
    }

    func select(_ tool: Tool) {
        tools.selectedSegment = tool.rawValue
        toolChanged()
    }

    func selectColor(_ index: Int) {
        dots.select(index)
    }

    /// Shows the selected mark's colour and text style in the toolbar.
    func reflect(_ mark: Mark) {
        dots.show(mark.color)
        if mark.tool == .text {
            textStyles.selectedSegment = mark.style.rawValue
        }
    }

    @objc private func sizeChanged() {
        canvas.scale(by: sizes.selectedSegment == 0 ? 0.8 : 1.25)
        window.makeFirstResponder(canvas)
    }

    @objc private func textStyleChanged() {
        canvas.apply(textStyle: TextStyle(rawValue: textStyles.selectedSegment) ?? .plain)
        window.makeFirstResponder(canvas)
    }

    @objc private func toolChanged() {
        canvas.commitText()
        canvas.tool = Tool(rawValue: tools.selectedSegment) ?? .arrow
        window.invalidateCursorRects(for: canvas)
        window.makeFirstResponder(canvas)
    }

    @objc func undoMark() {
        canvas.undo(nil)
    }

    @objc func showBackdrop() {
        guard let backdropItem else { return }
        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = BackdropController(current: canvas.backdrop) { [weak self] backdrop in
            self?.canvas.setBackdrop(backdrop)
        }
        popover.show(relativeTo: backdropItem)
    }

    @objc func hideSensitive() {
        canvas.hideSensitive()
    }

    @objc func captureBelow() {
        captureAndAdd(below: true)
    }

    @objc func captureRight() {
        captureAndAdd(below: false)
    }

    private func captureAndAdd(below: Bool) {
        Capture.area { [weak self] image in
            guard let self else { return }
            self.window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            guard let image else { return }
            self.canvas.append(image, below: below)
        }
    }

    @objc func pasteBelow() {
        canvas.paste(nil)
    }

    @objc func pasteRight() {
        guard let pasted = NSImage(pasteboard: .general) else {
            Toast.show("No picture on the clipboard", symbol: "doc.on.clipboard")
            return
        }
        canvas.append(pasted, below: false)
    }

    @objc func recognize() {
        OCR.copyText(from: canvas.rendered())
    }

    @objc func readCode() {
        Codes.copy(from: canvas.rendered())
    }

    @objc func pin() {
        Pin.show(canvas.rendered())
        window.close()
    }

    @objc func save() {
        Storage.saveWithToast(canvas.rendered())
    }

    @objc func copyLink(_ sender: NSMenuItem) {
        guard let file = Storage.shareFile(canvas.rendered()) else { return }
        CloudLinks.copyLink(for: file, kind: CloudLinks.kind(of: sender))
    }

    @objc func copyImage() {
        Clipboard.copy(canvas.rendered())
        Toast.show("Copied")
    }

    @objc func copyAndClose() {
        Clipboard.copy(canvas.rendered())
        Toast.show("Copied")
        window.close()
    }
}
