import AppKit
import AVFoundation
import CoreImage
import Vision

/// What the camera bubble shows behind the person: the room as it is, blurred, a gradient or a picture.
/// Remembered between recordings.
enum CameraBackground: Equatable {
    case original
    case blur
    case gradient(Int)
    case picture(URL)

    static let gradientNames = ["Violet", "Blue", "Sunset", "Green", "Orange", "Night", "Graphite", "Light"]

    private static let key = "cameraBackground"
    private static let pictureKey = "cameraBackgroundPicture"

    static var current: CameraBackground {
        get {
            let value = UserDefaults.standard.string(forKey: key) ?? ""
            if value == "blur" {
                return .blur
            }
            if value.hasPrefix("gradient:"), let index = Int(value.dropFirst("gradient:".count)), Backdrop.gradients.indices.contains(index) {
                return .gradient(index)
            }
            if value == "picture", let path = UserDefaults.standard.string(forKey: pictureKey), FileManager.default.fileExists(atPath: path) {
                return .picture(URL(fileURLWithPath: path))
            }
            return .original
        }
        set {
            switch newValue {
            case .original:
                UserDefaults.standard.removeObject(forKey: key)
            case .blur:
                UserDefaults.standard.set("blur", forKey: key)
            case .gradient(let index):
                UserDefaults.standard.set("gradient:\(index)", forKey: key)
            case .picture(let url):
                UserDefaults.standard.set("picture", forKey: key)
                UserDefaults.standard.set(url.path, forKey: pictureKey)
            }
        }
    }

    /// The picture last chosen, offered again in the menu.
    static var lastPicture: URL? {
        guard let path = UserDefaults.standard.string(forKey: pictureKey), FileManager.default.fileExists(atPath: path) else { return nil }
        return URL(fileURLWithPath: path)
    }
}

/// Cuts the person out of each camera frame and puts them over the chosen background. Everything runs on
/// the Mac: Vision finds the person, Core Image blends.
final class BackgroundEffect {
    private let background: CameraBackground
    private let request = VNGeneratePersonSegmentationRequest()
    private let handler = VNSequenceRequestHandler()
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let replacement: CIImage?

    /// Nil for the original background, which needs no work.
    init?(_ background: CameraBackground) {
        self.background = background
        switch background {
        case .original:
            return nil
        case .blur:
            replacement = nil
        case .gradient(let index):
            replacement = BackgroundEffect.gradient(index)
        case .picture(let url):
            guard
                let image = CIImage(contentsOf: url, options: [.applyOrientationProperty: true]),
                let small = BackgroundEffect.prepared(image)
            else { return nil }
            replacement = small
        }
        request.qualityLevel = .balanced
        request.outputPixelFormat = kCVPixelFormatType_OneComponent8
    }

    func apply(to buffer: CVPixelBuffer) -> CGImage? {
        let frame = CIImage(cvPixelBuffer: buffer)
        let extent = frame.extent
        guard
            (try? handler.perform([request], on: buffer, orientation: .up)) != nil,
            let matte = request.results?.first?.pixelBuffer
        else {
            return context.createCGImage(frame, from: extent)
        }
        var mask = CIImage(cvPixelBuffer: matte)
        mask = mask.transformed(by: CGAffineTransform(scaleX: extent.width / mask.extent.width, y: extent.height / mask.extent.height))
        // A slightly soft edge hides the steps of the matte.
        mask = mask.clampedToExtent().applyingGaussianBlur(sigma: 2).cropped(to: extent)

        let behind: CIImage
        if let replacement {
            behind = BackgroundEffect.fill(replacement, extent)
        } else {
            behind = frame.clampedToExtent().applyingGaussianBlur(sigma: 22).cropped(to: extent)
        }
        let output = frame.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: behind,
            kCIInputMaskImageKey: mask,
        ])
        return context.createCGImage(output, from: extent)
    }

    /// A picture made small once, rather than scaled down from full size on every frame, and mirrored, since
    /// the bubble mirrors the whole frame like a mirror and the picture should still read the right way round.
    private static func prepared(_ image: CIImage) -> CIImage? {
        let shortSide = min(image.extent.width, image.extent.height)
        let scale = min(1, 720 / max(shortSide, 1))
        let mirrored = image
            .transformed(by: CGAffineTransform(scaleX: -scale, y: scale))
        let placed = mirrored.transformed(by: CGAffineTransform(translationX: -mirrored.extent.minX, y: -mirrored.extent.minY))
        guard let cg = CIContext().createCGImage(placed, from: placed.extent) else { return nil }
        return CIImage(cgImage: cg)
    }

    /// The image scaled to cover the frame, centred, like a photo filling a frame.
    private static func fill(_ image: CIImage, _ extent: CGRect) -> CIImage {
        let scale = max(extent.width / image.extent.width, extent.height / image.extent.height)
        let scaled = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let dx = extent.midX - scaled.extent.midX
        let dy = extent.midY - scaled.extent.midY
        return scaled.transformed(by: CGAffineTransform(translationX: dx, y: dy)).cropped(to: extent)
    }

    private static func gradient(_ index: Int) -> CIImage? {
        let colors = Backdrop.gradients[index]
        let size = NSSize(width: 640, height: 640)
        let image = NSImage(size: size, flipped: false) { rect in
            NSGradient(starting: colors.0, ending: colors.1)?.draw(in: rect, angle: -45)
            return true
        }
        return image.cgImage.map { CIImage(cgImage: $0) }
    }
}

/// Receives camera frames off the main thread and hands each one, with the background applied, to the bubble.
final class FrameSink: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let queue = DispatchQueue(label: "memento.camera.frames")
    /// Read and written only on `queue`.
    private var effect: BackgroundEffect?
    var onFrame: ((CGImage) -> Void)?

    func use(_ effect: BackgroundEffect?) {
        queue.async {
            self.effect = effect
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let effect, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer), let image = effect.apply(to: buffer) else { return }
        let onFrame = self.onFrame
        DispatchQueue.main.async {
            onFrame?(image)
        }
    }
}
