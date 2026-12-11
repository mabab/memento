import AppKit
import AVFoundation
import ScreenCaptureKit

/// Records the screen or an area to an MP4, with the camera bubble, the microphone and the system sound.
final class Recorder: NSObject, SCStreamDelegate, SCStreamOutput, SCRecordingOutputDelegate {
    static var current: Recorder?
    /// Tells the menu bar icon and menu to follow the recording.
    static var onChange: (() -> Void)?

    enum Phase {
        case setup, countdown, recording, finishing
    }

    var phase = Phase.setup
    let screen: NSScreen
    let area: NSRect?
    let displayID: CGDirectDisplayID
    let url: URL
    var camera: CameraBubble?
    let controls = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    var border: NSPanel?
    let cameraToggle = SourceToggle(on: "video.fill", off: "video.slash.fill", tip: "Camera")
    let microphoneToggle = SourceToggle(on: "mic.fill", off: "mic.slash.fill", tip: "Microphone")
    let soundToggle = SourceToggle(on: "speaker.wave.2.fill", off: "speaker.slash.fill", tip: "System sound")
    var devicesButton: NSButton?
    let status = NSTextField(labelWithString: "")
    let timeLabel = NSTextField(labelWithString: "0:00")
    var setupRow = NSStackView()
    var recordingRow = NSStackView()
    var stream: SCStream?
    var recording: SCRecordingOutput?
    var started: Date?
    var ticker: Timer?
    var finished = false
    var discarding = false
    let queue = DispatchQueue(label: "memento.record")

    static var isRecording: Bool {
        current?.phase == .recording
    }

    static func toggle(area: Bool) {
        if let current {
            current.stopOrCancel()
            return
        }
        guard area else {
            let mouse = NSEvent.mouseLocation
            let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens[0]
            begin(area: nil, screen: screen)
            return
        }
        let previous = NSWorkspace.shared.frontmostApplication
        Selection.pick(hint: tr("Drag over the area to record  ·  Esc cancels"), { rect, screen in
            previous?.activate()
            begin(area: rect, screen: screen)
        }, cancelled: {
            previous?.activate()
        })
    }

    private static func begin(area: NSRect?, screen: NSScreen) {
        guard let recorder = Recorder(area: area, screen: screen) else {
            Toast.show("Could not start recording", symbol: "exclamationmark.triangle")
            return
        }
        current = recorder
        recorder.showSetup()
        onChange?()
    }

    private init?(area: NSRect?, screen: NSScreen) {
        let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        guard let id = number?.uint32Value else { return nil }
        displayID = id
        self.screen = screen
        self.area = area
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        url = Storage.videoFolder.appendingPathComponent("Memento \(formatter.string(from: Date())).mp4")
        super.init()
        if let area {
            let frame = NSPanel(contentRect: area.insetBy(dx: -6, dy: -6), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            frame.isOpaque = false
            frame.backgroundColor = .clear
            frame.ignoresMouseEvents = true
            frame.hasShadow = false
            frame.level = .statusBar
            frame.isReleasedWhenClosed = false
            frame.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            frame.contentView = DashedBorder()
            border = frame
        }
        buildControls()
    }
}
