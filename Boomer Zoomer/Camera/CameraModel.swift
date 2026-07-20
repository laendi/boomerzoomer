import AVFoundation
import UIKit

// MARK: - CameraModel
// Owns the AVCaptureSession. All session mutations happen on a dedicated
// serial queue; published state is always updated on the main thread.
//
// `nonisolated`: this class manages its own threading (sessionQueue for all
// AVCaptureSession work, DispatchQueue.main for published state) and the
// AVCapturePhotoCaptureDelegate callbacks arrive on a background queue.
// `@unchecked Sendable` is justified by exactly that queue discipline.

@Observable
nonisolated final class CameraModel: NSObject, AVCapturePhotoCaptureDelegate,
                                     AVCaptureFileOutputRecordingDelegate, @unchecked Sendable {

    // Observed by the UI
    private(set) var zoomFactor: CGFloat = 1.0
    // Tap cycles 5× → 10× → MAX. The *default* zoom on launch is NOT a stage
    // but a random factor (see `desiredZoom`); the first tap jumps to 10×.
    private(set) var zoomStageIndex: Int = 0
    private(set) var isReady = false
    private(set) var permissionDenied = false
    private(set) var flashOn = false
    private(set) var isFrontCamera = false
    private(set) var isRecording = false
    private(set) var recordSeconds: Double = 0

    let session = AVCaptureSession()

    /// Hard cap on video length.
    static let maxRecordSeconds: Double = 10

    /// Zoom stages: 5× (subtly pixelated), 10× (properly grainy), MAX.
    /// 25× is the most extreme digital zoom current iPhones offer — beyond
    /// that nothing is usable, which is exactly the point.
    static let stageLabels = ["5×", "10×", "MAX"]
    static let zoomHardCap: CGFloat = 25.0

    // Private session state (touched only on sessionQueue)
    private let sessionQueue = DispatchQueue(label: "bz.camera.session", qos: .userInitiated)
    private let photoOutput  = AVCapturePhotoOutput()
    private let movieOutput  = AVCaptureMovieFileOutput()
    private var currentInput: AVCaptureDeviceInput?
    private var currentDevice: AVCaptureDevice?
    private var zoomObservation: NSKeyValueObservation?
    /// The current logical zoom target (sessionQueue only). Starts at a random
    /// "not-quite-boomer" factor and is updated by pinch and stage taps, so a
    /// camera switch preserves whatever zoom the user last had.
    private var desiredZoom: CGFloat = CGFloat.random(in: 1.9...3.5)
    private var position: AVCaptureDevice.Position = .back
    private var isConfigured = false
    private var didPlayIntro = false
    private var photoHandler: ((UIImage) -> Void)?
    private var videoHandler: ((URL?) -> Void)?
    private var recordTimer: DispatchSourceTimer?
    private var recordStart: Date?

    // MARK: - Lifecycle

    /// Idempotent: configures once, then just resumes the session.
    func start() {
        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            guard let self else { return }
            guard granted else {
                DispatchQueue.main.async {
                    self.permissionDenied = true
                    self.isReady = true
                }
                return
            }
            self.sessionQueue.async {
                if self.isConfigured {
                    if !self.session.isRunning { self.session.startRunning() }
                } else {
                    self.configureSession()
                }
            }
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self, self.session.isRunning else { return }
            self.session.stopRunning()
        }
    }

    // MARK: - Controls

    func toggleFlash() {
        guard !isFrontCamera else { return }
        flashOn.toggle()
    }

    /// Cycles 5× → 10× → MAX with a quick animated ramp.
    func cycleZoomStage() {
        let next = (zoomStageIndex + 1) % Self.stageLabels.count
        zoomStageIndex = next
        sessionQueue.async { [weak self] in
            guard let self else { return }
            let target = self.stageTarget(next)
            self.desiredZoom = target
            self.rampOnQueue(to: target, rate: 6.0)
        }
    }

    /// Absolute pinch-to-zoom: sets the zoom directly (clamped to the device
    /// maximum). Used by the two-finger magnify gesture, which can push the
    /// zoom all the way up to the hard cap.
    func setZoom(_ factor: CGFloat) {
        sessionQueue.async { [weak self] in
            guard let self, let device = self.currentDevice else { return }
            let maxZoom = min(device.activeFormat.videoMaxZoomFactor, Self.zoomHardCap)
            let clamped = max(1, min(factor, maxZoom))
            self.desiredZoom = clamped
            do {
                try device.lockForConfiguration()
                device.videoZoomFactor = clamped
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func switchCamera() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            let newPosition: AVCaptureDevice.Position = (self.position == .back) ? .front : .back

            self.session.beginConfiguration()
            if let input = self.currentInput {
                self.session.removeInput(input)
                self.currentInput = nil
            }
            self.addInput(position: newPosition)
            self.updatePhotoConnection()
            self.updateMovieConnection()
            self.session.commitConfiguration()

            DispatchQueue.main.async {
                self.isFrontCamera = newPosition == .front
                if newPosition == .front { self.flashOn = false }
            }
        }
    }

    func capturePhoto(completion: @escaping (UIImage) -> Void) {
        let wantsFlash = flashOn
        sessionQueue.async { [weak self] in
            guard let self, self.session.isRunning else { return }
            self.photoHandler = completion

            let settings = AVCapturePhotoSettings()
            settings.photoQualityPrioritization = .speed
            let flashMode: AVCaptureDevice.FlashMode = wantsFlash ? .on : .off
            if self.photoOutput.supportedFlashModes.contains(flashMode) {
                settings.flashMode = flashMode
            }
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    // MARK: - Video recording

    func startRecording(completion: @escaping (URL?) -> Void) {
        let wantsTorch = flashOn && !isFrontCamera
        sessionQueue.async { [weak self] in
            guard let self, self.session.isRunning, !self.movieOutput.isRecording else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            self.videoHandler = completion
            self.updateMovieConnection()
            self.setTorch(wantsTorch)

            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("bz-rec-\(UUID().uuidString).mov")
            self.movieOutput.startRecording(to: url, recordingDelegate: self)

            DispatchQueue.main.async {
                self.isRecording = true
                self.recordSeconds = 0
                self.startRecordTimer()
            }
        }
    }

    func stopRecording() {
        sessionQueue.async { [weak self] in
            guard let self, self.movieOutput.isRecording else { return }
            self.movieOutput.stopRecording()
        }
    }

    private func startRecordTimer() {
        recordStart = Date()
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + 0.1, repeating: 0.1)
        timer.setEventHandler { [weak self] in
            guard let self, let start = self.recordStart else { return }
            self.recordSeconds = min(Date().timeIntervalSince(start), Self.maxRecordSeconds)
        }
        recordTimer = timer
        timer.resume()
    }

    private func stopRecordTimer() {
        recordTimer?.cancel()
        recordTimer = nil
        recordStart = nil
    }

    /// Configures the shared audio session to record video sound while letting
    /// other apps' audio keep playing (`.mixWithOthers`). Called once, on the
    /// session queue, before the capture session starts running.
    private func configureAudioSession() {
        let audio = AVAudioSession.sharedInstance()
        do {
            try audio.setCategory(.playAndRecord,
                                  mode: .videoRecording,
                                  options: [.mixWithOthers, .allowBluetoothHFP, .defaultToSpeaker])
            try audio.setActive(true)
        } catch {}
    }

    private func setTorch(_ on: Bool) {
        guard let device = currentDevice, device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            device.torchMode = on ? .on : .off
            device.unlockForConfiguration()
        } catch {}
    }

    // MARK: - AVCaptureFileOutputRecordingDelegate

    func fileOutput(_ output: AVCaptureFileOutput,
                    didFinishRecordingTo outputFileURL: URL,
                    from connections: [AVCaptureConnection],
                    error: Error?) {
        setTorch(false)
        // A "maximum duration reached" error still leaves a valid file — treat
        // it as success so the 10-second auto-stop works seamlessly.
        let reachedMax = (error as? AVError)?.code == .maximumDurationReached
        let success = error == nil || reachedMax

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.stopRecordTimer()
            self.isRecording = false
            self.recordSeconds = 0
            self.videoHandler?(success ? outputFileURL : nil)
            self.videoHandler = nil
        }
    }

    // MARK: - AVCapturePhotoCaptureDelegate

    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        guard error == nil,
              let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            DispatchQueue.main.async { [weak self] in self?.photoHandler = nil }
            return
        }
        DispatchQueue.main.async { [weak self] in
            self?.photoHandler?(image)
            self?.photoHandler = nil
        }
    }

    // MARK: - Session configuration (sessionQueue only)

    private func configureSession() {
        // Take over audio-session management so opening the app does NOT stop
        // whatever the user is already listening to (Music, podcasts, …).
        // With the default automatic setup, adding the mic input activates a
        // `.playAndRecord` session that interrupts other audio.
        session.automaticallyConfiguresApplicationAudioSession = false
        configureAudioSession()

        session.beginConfiguration()
        // .high supports both still capture and movie recording, so we can keep
        // one session for photo and video without reconfiguring presets.
        session.sessionPreset = .high

        addInput(position: .back)

        if session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
        }
        photoOutput.maxPhotoQualityPrioritization = .speed

        // Audio input so recorded videos have sound.
        if let mic = AVCaptureDevice.default(for: .audio),
           let audioInput = try? AVCaptureDeviceInput(device: mic),
           session.canAddInput(audioInput) {
            session.addInput(audioInput)
        }

        if session.canAddOutput(movieOutput) {
            session.addOutput(movieOutput)
            movieOutput.maxRecordedDuration = CMTime(seconds: Self.maxRecordSeconds,
                                                     preferredTimescale: 600)
        }
        updatePhotoConnection()
        updateMovieConnection()

        session.commitConfiguration()
        isConfigured = true
        session.startRunning()

        DispatchQueue.main.async { [weak self] in
            self?.isReady = true
        }

        playIntroIfNeeded()
    }

    /// Dramatic auto-zoom intro: the preview starts at 1× and ramps
    /// to the random default zoom right after launch.
    private func playIntroIfNeeded() {
        guard !didPlayIntro else { return }
        didPlayIntro = true
        sessionQueue.asyncAfter(deadline: .now() + 0.7) { [weak self] in
            guard let self else { return }
            self.rampOnQueue(to: self.desiredZoom, rate: 2.2)
        }
    }

    /// Adds the camera input for `position` and applies the initial zoom
    /// (1× before the intro ramp, otherwise straight to the current stage).
    private func addInput(position: AVCaptureDevice.Position) {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera,
                                                   for: .video,
                                                   position: position),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            return
        }
        session.addInput(input)
        currentInput  = input
        currentDevice = device
        self.position = position
        observeZoom(device)

        let initial: CGFloat = didPlayIntro ? desiredZoom : 1.0
        do {
            try device.lockForConfiguration()
            device.videoZoomFactor = min(max(1, initial),
                                         device.activeFormat.videoMaxZoomFactor)
            device.unlockForConfiguration()
        } catch {}
    }

    /// Resolves a stage index to an actual zoom factor for the current device.
    private func stageTarget(_ index: Int, device: AVCaptureDevice? = nil) -> CGFloat {
        let dev = device ?? currentDevice
        let deviceMax = dev?.activeFormat.videoMaxZoomFactor ?? Self.zoomHardCap
        let maxZoom = min(deviceMax, Self.zoomHardCap)
        switch index {
        case 0:  return min(5, maxZoom)
        case 1:  return min(10, maxZoom)
        default: return maxZoom
        }
    }

    /// Smoothly ramps the zoom (sessionQueue only).
    private func rampOnQueue(to factor: CGFloat, rate: Float) {
        guard let device = currentDevice else { return }
        let target = max(1, min(factor, device.activeFormat.videoMaxZoomFactor))
        do {
            try device.lockForConfiguration()
            device.ramp(toVideoZoomFactor: target, withRate: rate)
            device.unlockForConfiguration()
        } catch {}
    }

    /// Mirrors the device's live zoom factor into observable state,
    /// so the badge animates along with ramps.
    private func observeZoom(_ device: AVCaptureDevice) {
        zoomObservation = device.observe(\.videoZoomFactor,
                                         options: [.initial, .new]) { [weak self] dev, _ in
            let value = dev.videoZoomFactor
            DispatchQueue.main.async { self?.zoomFactor = value }
        }
    }

    /// Keeps the photo output connection in portrait orientation.
    private func updatePhotoConnection() {
        configure(photoOutput.connection(with: .video))
    }

    /// Keeps the movie output connection in portrait orientation.
    private func updateMovieConnection() {
        configure(movieOutput.connection(with: .video))
    }

    private func configure(_ connection: AVCaptureConnection?) {
        guard let connection else { return }
        if connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }
        if connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = (position == .front)
        }
    }
}
