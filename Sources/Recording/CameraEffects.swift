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

/// A colour look for the whole camera picture.
enum CameraFilter: String, CaseIterable {
    case none, mono, noir, warm, faded, comic

    var title: String {
        switch self {
        case .none: return "None"
        case .mono: return "Mono"
        case .noir: return "Noir"
        case .warm: return "Warm"
        case .faded: return "Faded"
        case .comic: return "Comic"
        }
    }

    static var current: CameraFilter {
        get { UserDefaults.standard.string(forKey: "cameraFilter").flatMap(CameraFilter.init) ?? .none }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "cameraFilter") }
    }

    func apply(_ image: CIImage) -> CIImage {
        switch self {
        case .none:
            return image
        case .mono:
            return image.applyingFilter("CIPhotoEffectMono")
        case .noir:
            return image.applyingFilter("CIPhotoEffectNoir")
        case .warm:
            return image.applyingFilter("CITemperatureAndTint", parameters: [
                "inputNeutral": CIVector(x: 6500, y: 0),
                "inputTargetNeutral": CIVector(x: 4600, y: 0),
            ])
        case .faded:
            return image.applyingFilter("CIPhotoEffectFade")
        case .comic:
            return image.applyingFilter("CIComicEffect")
        }
    }
}

/// Something on the face: a sticker that follows the head, or the face hidden.
enum FaceEffect: String, CaseIterable {
    case none, sunglasses, mustache, topHat, crown, catEars, blur, pixelate

    var title: String {
        switch self {
        case .none: return "None"
        case .sunglasses: return "Sunglasses"
        case .mustache: return "Mustache"
        case .topHat: return "Top Hat"
        case .crown: return "Crown"
        case .catEars: return "Cat Ears"
        case .blur: return "Blur the Face"
        case .pixelate: return "Pixelate the Face"
        }
    }

    var hidesFace: Bool {
        self == .blur || self == .pixelate
    }

    static var current: FaceEffect {
        get { UserDefaults.standard.string(forKey: "cameraFace").flatMap(FaceEffect.init) ?? .none }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "cameraFace") }
    }
}

/// Where a face is in a frame, in its pixels with the origin at the bottom left, as Vision and Core Image count.
struct FaceGeometry {
    /// The eyes, the one more to the left first.
    var eyes: (CGPoint, CGPoint)
    /// Between the nose and the upper lip.
    var mustache: CGPoint
    var box: CGRect

    var eyeDistance: CGFloat {
        hypot(eyes.1.x - eyes.0.x, eyes.1.y - eyes.0.y)
    }

    var angle: CGFloat {
        atan2(eyes.1.y - eyes.0.y, eyes.1.x - eyes.0.x)
    }

    var between: CGPoint {
        CGPoint(x: (eyes.0.x + eyes.1.x) / 2, y: (eyes.0.y + eyes.1.y) / 2)
    }

    /// A point `distance` eye-widths above the eyes, along the face rather than the frame.
    func above(_ distance: CGFloat) -> CGPoint {
        let d = eyeDistance * distance
        return CGPoint(x: between.x - sin(angle) * d, y: between.y + cos(angle) * d)
    }

    /// Moves part of the way towards another reading, so stickers do not shake with every frame.
    func eased(towards next: FaceGeometry, by amount: CGFloat) -> FaceGeometry {
        func mix(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * amount, y: a.y + (b.y - a.y) * amount)
        }
        return FaceGeometry(
            eyes: (mix(eyes.0, next.eyes.0), mix(eyes.1, next.eyes.1)),
            mustache: mix(mustache, next.mustache),
            box: next.box
        )
    }
}

/// Applies the background, the colour and the face effect to each camera frame, in that order. Everything runs
/// on the Mac: Vision finds the person and the face, Core Image draws.
final class CameraEffect {
    private let filter: CameraFilter
    private let face: FaceEffect
    private let segmentation: VNGeneratePersonSegmentationRequest?
    private let landmarks = VNDetectFaceLandmarksRequest()
    private let handler = VNSequenceRequestHandler()
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let replacement: CIImage?
    private let sticker: Sticker?
    private var faces: [FaceGeometry] = []
    private var lastSeen = Date.distantPast

    /// Nil when nothing is chosen, so the plain preview shows at no cost.
    init?(background: CameraBackground, filter: CameraFilter, face: FaceEffect) {
        self.filter = filter
        self.face = face
        sticker = Sticker(face)
        switch background {
        case .original:
            replacement = nil
            segmentation = nil
            if filter == .none, face == .none {
                return nil
            }
        case .blur:
            replacement = nil
            segmentation = VNGeneratePersonSegmentationRequest()
        case .gradient(let index):
            replacement = CameraEffect.gradient(index)
            segmentation = VNGeneratePersonSegmentationRequest()
        case .picture(let url):
            guard
                let image = CIImage(contentsOf: url, options: [.applyOrientationProperty: true]),
                let small = CameraEffect.prepared(image)
            else { return nil }
            replacement = small
            segmentation = VNGeneratePersonSegmentationRequest()
        }
        segmentation?.qualityLevel = .balanced
        segmentation?.outputPixelFormat = kCVPixelFormatType_OneComponent8
    }

    func apply(to buffer: CVPixelBuffer) -> CGImage? {
        let frame = CIImage(cvPixelBuffer: buffer)
        let extent = frame.extent
        var requests: [VNRequest] = []
        if let segmentation { requests.append(segmentation) }
        if face != .none { requests.append(landmarks) }
        if !requests.isEmpty {
            try? handler.perform(requests, on: buffer, orientation: .up)
        }

        var output = frame
        if let segmentation, let matte = segmentation.results?.first?.pixelBuffer {
            output = replaceBackground(of: frame, matte: matte)
        }
        output = filter.apply(output).cropped(to: extent)
        if face != .none {
            track(landmarks.results ?? [], in: extent.size)
            for geometry in faces {
                output = draw(on: output, geometry, extent: extent)
            }
        }
        return context.createCGImage(output, from: extent)
    }

    private func replaceBackground(of frame: CIImage, matte: CVPixelBuffer) -> CIImage {
        let extent = frame.extent
        var mask = CIImage(cvPixelBuffer: matte)
        mask = mask.transformed(by: CGAffineTransform(scaleX: extent.width / mask.extent.width, y: extent.height / mask.extent.height))
        // A slightly soft edge hides the steps of the matte.
        mask = mask.clampedToExtent().applyingGaussianBlur(sigma: 2).cropped(to: extent)

        let behind: CIImage
        if let replacement {
            behind = CameraEffect.fill(replacement, extent)
        } else {
            behind = frame.clampedToExtent().applyingGaussianBlur(sigma: 22).cropped(to: extent)
        }
        return frame.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: behind,
            kCIInputMaskImageKey: mask,
        ])
    }

    /// Faces of this frame, eased from the last ones; a face missed for a moment keeps its sticker.
    private func track(_ observations: [VNFaceObservation], in size: CGSize) {
        let found = observations.compactMap { CameraEffect.geometry(of: $0, in: size) }
        guard !found.isEmpty else {
            if Date().timeIntervalSince(lastSeen) > 0.4 {
                faces = []
            }
            return
        }
        lastSeen = Date()
        if found.count == 1, faces.count == 1 {
            faces = [faces[0].eased(towards: found[0], by: 0.55)]
        } else {
            faces = found
        }
    }

    private static func geometry(of face: VNFaceObservation, in size: CGSize) -> FaceGeometry? {
        let box = VNImageRectForNormalizedRect(face.boundingBox, Int(size.width), Int(size.height))
        guard
            let landmarks = face.landmarks,
            let left = landmarks.leftPupil?.pointsInImage(imageSize: size).first ?? landmarks.leftEye.map({ center($0.pointsInImage(imageSize: size)) }),
            let right = landmarks.rightPupil?.pointsInImage(imageSize: size).first ?? landmarks.rightEye.map({ center($0.pointsInImage(imageSize: size)) })
        else { return nil }
        let eyes = left.x <= right.x ? (left, right) : (right, left)
        var geometry = FaceGeometry(eyes: eyes, mustache: .zero, box: box)
        let noseBottom = landmarks.nose?.pointsInImage(imageSize: size).min { $0.y < $1.y }
        let lipTop = landmarks.outerLips?.pointsInImage(imageSize: size).max { $0.y < $1.y }
        if let noseBottom, let lipTop {
            geometry.mustache = CGPoint(x: (noseBottom.x + lipTop.x) / 2, y: (noseBottom.y + lipTop.y) / 2)
        } else {
            geometry.mustache = geometry.above(-1)
        }
        return geometry
    }

    private static func center(_ points: [CGPoint]) -> CGPoint {
        guard !points.isEmpty else { return .zero }
        let sum = points.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
        return CGPoint(x: sum.x / CGFloat(points.count), y: sum.y / CGFloat(points.count))
    }

    private func draw(on image: CIImage, _ geometry: FaceGeometry, extent: CGRect) -> CIImage {
        if face.hidesFace {
            return hide(geometry, in: image, extent: extent)
        }
        guard let sticker else { return image }
        let anchor: CGPoint
        switch face {
        case .sunglasses: anchor = geometry.between
        case .mustache: anchor = geometry.mustache
        default: anchor = geometry.above(sticker.lift)
        }
        let width = geometry.eyeDistance * sticker.width
        let scale = width / sticker.image.extent.width
        let pin = CGPoint(x: sticker.image.extent.width * sticker.pin.x, y: sticker.image.extent.height * sticker.pin.y)
        let transform = CGAffineTransform(translationX: anchor.x, y: anchor.y)
            .rotated(by: geometry.angle)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: -pin.x, y: -pin.y)
        return sticker.image.transformed(by: transform).composited(over: image).cropped(to: extent)
    }

    /// The face covered by a soft oval of blur or big pixels.
    private func hide(_ geometry: FaceGeometry, in image: CIImage, extent: CGRect) -> CIImage {
        let center = CGPoint(x: geometry.box.midX, y: geometry.box.midY + geometry.box.height * 0.08)
        let radius = max(geometry.box.width, geometry.box.height) * 0.7
        let covered: CIImage
        if face == .pixelate {
            covered = image.applyingFilter("CIPixellate", parameters: [
                kCIInputScaleKey: max(8, radius / 5),
                kCIInputCenterKey: CIVector(cgPoint: center),
            ])
        } else {
            covered = image.clampedToExtent().applyingGaussianBlur(sigma: Double(radius / 5))
        }
        let mask = CIFilter(name: "CIRadialGradient", parameters: [
            kCIInputCenterKey: CIVector(cgPoint: center),
            "inputRadius0": radius * 0.85,
            "inputRadius1": radius,
            "inputColor0": CIColor.white,
            "inputColor1": CIColor.black,
        ])?.outputImage?.cropped(to: extent)
        guard let mask else { return image }
        return covered.cropped(to: extent).applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: image,
            kCIInputMaskImageKey: mask,
        ])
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

/// Receives camera frames off the main thread and hands each one, with the effects applied, to the bubble.
final class FrameSink: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let queue = DispatchQueue(label: "memento.camera.frames")
    /// Read and written only on `queue`.
    private var effect: CameraEffect?
    var onFrame: ((CGImage) -> Void)?

    func use(_ effect: CameraEffect?) {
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
