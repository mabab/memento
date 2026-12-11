import AppKit
import AVFoundation

enum VideoPoster {
    /// The first frame and the length of a video, for its thumbnail.
    static func make(_ url: URL, _ done: @escaping (NSImage?, Double) -> Void) {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 640, height: 640)
        Task {
            let duration = (try? await asset.load(.duration)).map { CMTimeGetSeconds($0) } ?? 0
            let at = CMTime(seconds: min(0.5, duration / 2), preferredTimescale: 600)
            let frame = try? await generator.image(at: at).image
            await MainActor.run {
                done(frame.map { NSImage(cgImage: $0, size: NSSize(width: $0.width, height: $0.height)) }, duration.isFinite ? duration : 0)
            }
        }
    }
}
