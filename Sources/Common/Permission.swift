import AppKit
import AVFoundation

enum Permission {
    static func request(_ type: AVMediaType, _ done: @escaping (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: type) {
        case .authorized:
            done(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: type) { granted in
                DispatchQueue.main.async { done(granted) }
            }
        default:
            done(false)
        }
    }
}
