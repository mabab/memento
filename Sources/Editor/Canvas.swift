import AppKit
import Carbon.HIToolbox
import CoreImage
import Vision

final class Canvas: NSView, NSTextFieldDelegate {
    private(set) var image: NSImage
    weak var editor: Editor?
    var tool: Tool = .arrow {
        didSet { window?.invalidateCursorRects(for: self) }
    }
    var color: NSColor = .systemRed
    /// Multiplier for new marks, set with the size buttons.
    var styleScale: CGFloat = 1
    var textStyle: TextStyle = .plain

    var marks: [Mark] = []
    var draft: Mark?
    var selected: Int?
    /// The part of the picture that is kept, in picture points. Marks keep picture coordinates.
    var crop: NSRect
    var backdrop: Backdrop?
    var rendering = false
    /// Pixels per picture point.
    var pixelFactor: CGFloat = 1
    /// Lines of text in the picture, in picture points, for the highlighter to snap to.
    var textLines: [NSRect] = []
    /// Something changed since the window opened, so its history entry is written again.
    var changed = false
    private(set) var imageChanged = false

    struct Snapshot {
        let image: NSImage
        let marks: [Mark]
        let crop: NSRect
        let backdrop: Backdrop?
    }

    var history: [Snapshot] = []
    var lastBackdropChange = Date.distantPast

    enum Drag {
        case none
        case draw
        case pan
        case move(from: CGPoint, original: Mark)
        case handle(Int, original: Mark)
    }

    var drag: Drag = .none
    var dragRemembered = false
    var pendingText: CGPoint?
    /// A step just placed: its caption field opens once the click is over.
    var pendingCaption: Int?
    var spaceHeld = false

    // The text being typed or edited.
    var field: NSTextField?
    var fieldSize: CGFloat = 1
    var fieldStyle: TextStyle = .plain
    var fieldIsEdit = false
    /// The box or step whose comment the field is editing; nil for a text mark.
    var fieldBox: Int?
    var fieldOldText = ""

    let lineWidth: CGFloat = 4

    private var pixelatedCache: NSImage?

    var pixelated: NSImage {
        if let pixelatedCache { return pixelatedCache }
        let made = Canvas.pixelate(image)
        pixelatedCache = made
        return made
    }

    private static func pixelate(_ image: NSImage) -> NSImage {
        guard let cg = image.cgImage, let filter = CIFilter(name: "CIPixellate") else { return image }
        let input = CIImage(cgImage: cg)
        filter.setValue(input, forKey: kCIInputImageKey)
        filter.setValue(12 * CGFloat(cg.width) / image.size.width, forKey: kCIInputScaleKey)
        guard
            let output = filter.outputImage?.cropped(to: input.extent),
            let result = CIContext().createCGImage(output, from: input.extent)
        else { return image }
        return NSImage(cgImage: result, size: image.size)
    }

    init(image: NSImage, state: EditState? = nil) {
        self.image = image
        let full = NSRect(origin: .zero, size: image.size)
        crop = full
        super.init(frame: full)
        if let state {
            marks = state.marks
            let kept = state.crop.intersection(full)
            if kept.width >= 1, kept.height >= 1 {
                crop = kept
            }
            backdrop = state.backdrop
        }
        pixelFactor = Canvas.factor(of: image)
        setFrameSize(placement.size)
        registerForDraggedTypes([.fileURL, .png, .tiff])
        findTextLines()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    var state: EditState {
        EditState(marks: marks, crop: crop, backdrop: backdrop)
    }

    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    var board: BoardScrollView? {
        enclosingScrollView as? BoardScrollView
    }

    var magnification: CGFloat {
        board?.magnification ?? 1
    }

    /// How big a new mark is in picture points: about 4 pt lines and 22 pt text on screen at the current zoom.
    var markSize: CGFloat {
        min(max(1 / magnification, 0.5), 25) * styleScale
    }

    static func factor(of image: NSImage) -> CGFloat {
        CGFloat(image.cgImage?.width ?? Int(image.size.width)) / max(image.size.width, 1)
    }

    // MARK: Layout

    /// The view's size and where the picture sits in it: larger than the picture when a background is on.
    private var placement: (size: NSSize, inset: CGPoint) {
        guard let backdrop else { return (crop.size, .zero) }
        let pad = (backdrop.padding * max(crop.width, crop.height)).rounded()
        var size = NSSize(width: crop.width + pad * 2, height: crop.height + pad * 2)
        if let aspect = backdrop.aspect {
            if size.width / size.height < aspect {
                size.width = (size.height * aspect).rounded()
            } else {
                size.height = (size.width / aspect).rounded()
            }
        }
        let inset = CGPoint(x: ((size.width - crop.width) / 2).rounded(), y: ((size.height - crop.height) / 2).rounded())
        return (size, inset)
    }

    /// Added to a picture point, gives the point in this view.
    var offset: CGPoint {
        let inset = placement.inset
        return CGPoint(x: inset.x - crop.minX, y: inset.y - crop.minY)
    }

    var cornerRadius: CGFloat {
        min(max(min(crop.width, crop.height) * 0.02, 6), 20)
    }

    func relayout() {
        setFrameSize(placement.size)
        needsDisplay = true
        editor?.boardChanged()
    }

    // MARK: Cursor

    var cursor: NSCursor {
        if spaceHeld { return .openHand }
        switch tool {
        case .select: return .arrow
        case .text: return .iBeam
        default: return .crosshair
        }
    }

    override func resetCursorRects() {
        addCursorRect(visibleRect, cursor: cursor)
    }

    // MARK: History

    func remember() {
        history.append(Snapshot(image: image, marks: marks, crop: crop, backdrop: backdrop))
        changed = true
    }

    @objc func undo(_ sender: Any?) {
        // An open field goes first. The field that opened by itself on a box or step just placed takes the mark with it.
        if field != nil {
            let placed = fieldBox != nil && !fieldIsEdit
            discardText()
            guard placed else { return }
        }
        guard let last = history.popLast() else { return }
        selected = nil
        marks = last.marks
        let reshaped = last.image !== image || last.crop != crop || last.backdrop != backdrop
        if last.image !== image {
            adopt(last.image)
        }
        crop = last.crop
        backdrop = last.backdrop
        if reshaped {
            relayout()
        }
        needsDisplay = true
    }

    func adopt(_ newImage: NSImage) {
        image = newImage
        imageChanged = true
        pixelatedCache = nil
        pixelFactor = Canvas.factor(of: newImage)
        textLines = []
        findTextLines()
    }
}
