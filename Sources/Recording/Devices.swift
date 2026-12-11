import AppKit
import AVFoundation

/// The camera and microphone chosen for recordings, remembered between them. A device that is gone falls
/// back to the system default.
enum Devices {
    static var cameras: [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera], mediaType: .video, position: .unspecified).devices
    }

    static var microphones: [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.microphone, .external], mediaType: .audio, position: .unspecified).devices
    }

    static var camera: AVCaptureDevice? {
        chosen(from: cameras, key: "camera") ?? AVCaptureDevice.default(for: .video)
    }

    static var microphone: AVCaptureDevice? {
        chosen(from: microphones, key: "microphone") ?? AVCaptureDevice.default(for: .audio)
    }

    static func choose(_ device: AVCaptureDevice) {
        UserDefaults.standard.set(device.uniqueID, forKey: device.hasMediaType(.video) ? "camera" : "microphone")
    }

    private static func chosen(from devices: [AVCaptureDevice], key: String) -> AVCaptureDevice? {
        guard let id = UserDefaults.standard.string(forKey: key) else { return nil }
        return devices.first { $0.uniqueID == id }
    }
}
