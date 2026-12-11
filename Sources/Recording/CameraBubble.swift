import AppKit
import AVFoundation

final class BubbleView: NSView {
    var onDoubleClick: (() -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            onDoubleClick?()
            return
        }
        window?.performDrag(with: event)
    }
}

/// Your camera in a round bubble over the screen. It is an ordinary window, so it is recorded with the screen.
final class CameraBubble {
    let panel: NSPanel
    private let session = AVCaptureSession()
    private let view: BubbleView
    private let preview: AVCaptureVideoPreviewLayer
    /// Frames with the background changed; the plain preview shows when the background is left as it is.
    private let effectLayer = CALayer()
    private let sink = FrameSink()
    var background: CameraBackground = .original {
        didSet {
            guard background != oldValue else { return }
            applyBackground()
        }
    }
    private var sizeIndex = 1
    private static let sizes: [CGFloat] = [150, 220, 320]

    init?(near rect: NSRect) {
        guard
            let device = Devices.camera,
            let input = try? AVCaptureDeviceInput(device: device),
            session.canAddInput(input)
        else { return nil }
        session.beginConfiguration()
        // Enough for a bubble at its largest, and light enough to find the person in every frame.
        session.sessionPreset = session.canSetSessionPreset(.hd1280x720) ? .hd1280x720 : .high
        session.addInput(input)
        let frames = AVCaptureVideoDataOutput()
        frames.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        frames.alwaysDiscardsLateVideoFrames = true
        frames.setSampleBufferDelegate(sink, queue: sink.queue)
        if session.canAddOutput(frames) {
            session.addOutput(frames)
        }
        session.commitConfiguration()
        preview = AVCaptureVideoPreviewLayer(session: session)

        let side = CameraBubble.sizes[1]
        let frame = NSRect(x: rect.minX + 24, y: rect.minY + 24, width: side, height: side)
        let bubblePanel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        bubblePanel.isOpaque = false
        bubblePanel.backgroundColor = .clear
        bubblePanel.hasShadow = true
        bubblePanel.level = .statusBar
        bubblePanel.isReleasedWhenClosed = false
        bubblePanel.hidesOnDeactivate = false
        bubblePanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let bubbleView = BubbleView(frame: NSRect(origin: .zero, size: frame.size))
        bubbleView.autoresizingMask = [.width, .height]
        bubbleView.wantsLayer = true
        if let layer = bubbleView.layer {
            layer.cornerRadius = side / 2
            layer.masksToBounds = true
            layer.borderWidth = 3
            layer.borderColor = NSColor.white.withAlphaComponent(0.9).cgColor
            layer.backgroundColor = NSColor.black.cgColor
            preview.videoGravity = .resizeAspectFill
            preview.frame = bubbleView.bounds
            preview.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
            // Like a mirror, as people expect to see themselves.
            if let connection = preview.connection, connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = true
            }
            layer.addSublayer(preview)
            effectLayer.frame = bubbleView.bounds
            effectLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
            effectLayer.contentsGravity = .resizeAspectFill
            effectLayer.setAffineTransform(CGAffineTransform(scaleX: -1, y: 1))
            effectLayer.isHidden = true
            layer.addSublayer(effectLayer)
        }
        bubbleView.toolTip = tr("Double-click to change size, drag to move")
        bubblePanel.contentView = bubbleView
        panel = bubblePanel
        view = bubbleView
        view.onDoubleClick = { [weak self] in
            self?.cycleSize()
        }
        sink.onFrame = { [weak self] image in
            guard let self, self.background != .original else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            self.effectLayer.contents = image
            self.effectLayer.isHidden = false
            self.preview.isHidden = true
            CATransaction.commit()
        }
        background = CameraBackground.current
        applyBackground()
    }

    /// The plain preview stays until the first changed frame is ready, so switching never flashes black.
    private func applyBackground() {
        let effect = BackgroundEffect(background)
        sink.use(effect)
        if effect == nil {
            preview.isHidden = false
            effectLayer.isHidden = true
            effectLayer.contents = nil
        }
    }

    func show() {
        panel.orderFrontRegardless()
        let session = self.session
        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
        }
    }

    func close() {
        panel.orderOut(nil)
        let session = self.session
        DispatchQueue.global(qos: .utility).async {
            session.stopRunning()
        }
    }

    private func cycleSize() {
        sizeIndex = (sizeIndex + 1) % CameraBubble.sizes.count
        let side = CameraBubble.sizes[sizeIndex]
        let old = panel.frame
        let frame = NSRect(x: old.midX - side / 2, y: old.midY - side / 2, width: side, height: side)
        view.layer?.cornerRadius = side / 2
        panel.setFrame(frame, display: true, animate: true)
    }
}
