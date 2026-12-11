import AppKit
import AVFoundation
import ScreenCaptureKit

extension Recorder {
    // MARK: Capture

    func beginCapture() {
        SCShareableContent.getExcludingDesktopWindows(false, onScreenWindowsOnly: true) { [weak self] content, _ in
            DispatchQueue.main.async {
                guard let self, self.phase == .countdown else { return }
                guard let content, let display = content.displays.first(where: { $0.displayID == self.displayID }) else {
                    Toast.show("Allow Screen Recording for Memento in System Settings", symbol: "lock")
                    self.close()
                    return
                }
                do {
                    try self.startStream(content: content, display: display)
                } catch {
                    Toast.show(tr("Could not start recording: %@", error.localizedDescription), symbol: "exclamationmark.triangle")
                    self.close()
                }
            }
        }
    }

    private func startStream(content: SCShareableContent, display: SCDisplay) throws {
        try FileManager.default.createDirectory(at: Storage.videoFolder, withIntermediateDirectories: true)
        // Memento's own windows stay out of the video, except the camera bubble.
        let me = ProcessInfo.processInfo.processIdentifier
        let bubbleID = camera.map { CGWindowID($0.panel.windowNumber) }
        let filter: SCContentFilter
        if let window {
            // The app's own menus, sheets and popovers are in the video; other apps' windows are not, even on top.
            guard
                content.windows.contains(where: { $0.windowID == window.id }),
                let app = content.applications.first(where: { $0.processID == window.processID })
            else {
                throw RecorderError(errorDescription: tr("The window is no longer open"))
            }
            filter = SCContentFilter(
                display: display,
                including: [app] + content.applications.filter { $0.processID == me },
                exceptingWindows: content.windows.filter { $0.owningApplication?.processID == me && $0.windowID != bubbleID }
            )
        } else {
            filter = SCContentFilter(
                display: display,
                excludingApplications: content.applications.filter { $0.processID == me },
                exceptingWindows: content.windows.filter { $0.windowID == bubbleID }
            )
        }

        let config = SCStreamConfiguration()
        var points = screen.frame.size
        if let area {
            config.sourceRect = CGRect(
                x: area.minX - screen.frame.minX,
                y: screen.frame.maxY - area.maxY,
                width: area.width,
                height: area.height
            )
            points = area.size
        }
        // Sharp but light: the longer side at most 2560 pixels, even sizes for the encoder.
        let scale = screen.backingScaleFactor
        let fit = min(1, 2560 / (max(points.width, points.height) * scale))
        config.width = max(2, Int(points.width * scale * fit) / 2 * 2)
        config.height = max(2, Int(points.height * scale * fit) / 2 * 2)
        config.minimumFrameInterval = CMTime(value: 1, timescale: 30)
        config.showsCursor = true
        config.showMouseClicks = true
        config.capturesAudio = soundToggle.isOn
        config.excludesCurrentProcessAudio = true
        let microphone = microphoneToggle.isOn ? Devices.microphone : nil
        config.captureMicrophone = microphone != nil
        config.microphoneCaptureDeviceID = microphone?.uniqueID

        let stream = SCStream(filter: filter, configuration: config, delegate: self)
        try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
        if config.capturesAudio {
            try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
        }
        if config.captureMicrophone {
            try stream.addStreamOutput(self, type: .microphone, sampleHandlerQueue: queue)
        }
        let recordingConfig = SCRecordingOutputConfiguration()
        recordingConfig.outputURL = url
        recordingConfig.outputFileType = .mp4
        recordingConfig.videoCodecType = .h264
        let output = SCRecordingOutput(configuration: recordingConfig, delegate: self)
        try stream.addRecordingOutput(output)
        self.stream = stream
        recording = output

        stream.startCapture { [weak self] error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let error {
                    Toast.show(tr("Could not start recording: %@", error.localizedDescription), symbol: "exclamationmark.triangle")
                    self.close()
                    return
                }
                self.recordingStarted()
            }
        }
    }

    private func recordingStarted() {
        guard phase == .countdown else { return }
        phase = .recording
        started = Date()
        setupRow.isHidden = true
        recordingRow.isHidden = false
        ticker = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.tick()
        }
        tick()
        Recorder.onChange?()
    }

    private func tick() {
        guard let started else { return }
        let seconds = Int(Date().timeIntervalSince(started))
        timeLabel.stringValue = String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    func stopOrCancel() {
        switch phase {
        case .setup, .countdown:
            close()
        case .recording:
            stop()
        case .finishing:
            break
        }
    }

    @objc func stopTapped() {
        stop()
    }

    @objc func cancelTapped() {
        close()
    }

    @objc func discardTapped() {
        discarding = true
        if phase == .recording {
            stop()
        } else {
            close()
        }
    }

    func stop() {
        guard phase == .recording, let stream else { return }
        phase = .finishing
        ticker?.invalidate()
        timeLabel.stringValue = tr("Saving video…")
        stream.stopCapture { [weak self] _ in
            // The recording output reports the finished file; this is the fallback if it stays silent.
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                self?.finish()
            }
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        close()
        if discarding {
            try? FileManager.default.removeItem(at: url)
            Toast.show("Recording discarded", symbol: "trash")
            return
        }
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        guard size > 0 else {
            Toast.show("Could not save the recording", symbol: "exclamationmark.triangle")
            return
        }
        let file = url
        VideoPoster.make(file) { poster, duration in
            QuickAccess.showVideo(file, poster: poster, duration: duration)
        }
    }

    func close() {
        ticker?.invalidate()
        controls.orderOut(nil)
        border?.orderOut(nil)
        camera?.close()
        camera = nil
        if phase == .setup || phase == .countdown {
            phase = .finishing
        }
        if Recorder.current === self {
            Recorder.current = nil
        }
        Recorder.onChange?()
    }

    // MARK: Stream callbacks

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {}

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        DispatchQueue.main.async {
            guard self.phase == .recording else { return }
            Toast.show(tr("Recording stopped: %@", error.localizedDescription), symbol: "exclamationmark.triangle")
            self.phase = .finishing
            self.ticker?.invalidate()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                self.finish()
            }
        }
    }

    func recordingOutputDidFinishRecording(_ recordingOutput: SCRecordingOutput) {
        DispatchQueue.main.async {
            self.finish()
        }
    }

    func recordingOutput(_ recordingOutput: SCRecordingOutput, didFailWithError error: Error) {
        DispatchQueue.main.async {
            Toast.show(tr("Recording failed: %@", error.localizedDescription), symbol: "exclamationmark.triangle")
            if self.phase == .recording {
                self.stop()
            }
        }
    }
}
