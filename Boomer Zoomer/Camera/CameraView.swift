import SwiftUI

// MARK: - Captured media wrappers (Identifiable for fullScreenCover)

struct CapturedPhoto: Identifiable {
    let id = UUID()
    let image: UIImage
}

struct CapturedVideo: Identifiable {
    let id = UUID()
    let url: URL
}

enum CaptureMode: Hashable { case photo, video }

// MARK: - CameraView

struct CameraView: View {
    @Environment(Settings.self) private var settings
    @State private var camera = CameraModel()
    @AppStorage("onboardingComplete") private var onboardingComplete = false

    @State private var mode: CaptureMode = .photo
    @State private var liveFilter: FilterType = .none
    @State private var showFilterStrip = false
    @State private var captureFlash = false
    @State private var captured: CapturedPhoto?
    @State private var capturedVideo: CapturedVideo?
    @State private var isCapturing = false
    @State private var pinchBaseZoom: CGFloat?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            CameraPreviewView(session: camera.session)
                .ignoresSafeArea()
                .gesture(swipeFilterGesture)
                .simultaneousGesture(zoomGesture)

            LiveFilterOverlay(filter: liveFilter, intensity: 0.7)
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.2), value: liveFilter)

            if captureFlash {
                Color.white.ignoresSafeArea().transition(.opacity)
            }

            if camera.permissionDenied {
                permissionDeniedOverlay
            }

            controls
        }
        .statusBarHidden()
        .onAppear {
            // Don't trigger the system permission dialog underneath the
            // onboarding cover — wait until onboarding is done.
            if onboardingComplete { camera.start() }
        }
        .onChange(of: onboardingComplete) {
            if onboardingComplete { camera.start() }
        }
        .onDisappear { camera.stop() }
        .fullScreenCover(item: $captured) { photo in
            EditorView(model: EditorModel(image: photo.image,
                                          initialFilter: liveFilter)) {
                captured = nil
            }
        }
        .fullScreenCover(item: $capturedVideo) { video in
            VideoEditorView(model: VideoEditorModel(sourceURL: video.url,
                                                    initialFilter: liveFilter)) {
                capturedVideo = nil
            }
        }
    }

    // MARK: - Controls

    private var controls: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack {
                Button { camera.toggleFlash() } label: {
                    Image(systemName: camera.flashOn ? "bolt.fill" : "bolt.slash")
                        .cameraControlStyle()
                }
                .opacity(camera.isFrontCamera ? 0.4 : 1)

                Spacer()

                if camera.isRecording {
                    recordingTimer
                } else {
                    Button { camera.cycleZoomStage() } label: {
                        ZoomBadge(zoomFactor: camera.zoomFactor,
                                  stageLabel: CameraModel.stageLabels[camera.zoomStageIndex])
                    }
                }

                Spacer()

                Button { camera.switchCamera() } label: {
                    Image(systemName: "arrow.triangle.2.circlepath.camera")
                        .cameraControlStyle()
                }
                .disabled(camera.isRecording)
                .opacity(camera.isRecording ? 0.4 : 1)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)

            Spacer()

            // Active filter label
            if liveFilter != .none {
                Text("\(liveFilter.previewEmoji) \(liveFilter.displayName(settings.code))")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(.black.opacity(0.55)))
                    .padding(.bottom, 10)
                    .transition(.opacity)
            }

            // Filter strip
            if showFilterStrip {
                FilterStrip(selection: $liveFilter)
                    .background(.black.opacity(0.35))
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // Mode switch (Photo / Video)
            if !camera.isRecording {
                modeSwitch
                    .padding(.bottom, 14)
                    .transition(.opacity)
            }

            // Bottom bar
            HStack {
                Button {
                    withAnimation(.spring(response: 0.3)) {
                        showFilterStrip.toggle()
                    }
                } label: {
                    Image(systemName: "camera.filters")
                        .cameraControlStyle()
                }
                .disabled(camera.isRecording)
                .opacity(camera.isRecording ? 0.4 : 1)

                Spacer()

                captureButton

                Spacer()

                // Placeholder for symmetry
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 24)
        }
    }

    private var modeSwitch: some View {
        HStack(spacing: 0) {
            ForEach([CaptureMode.photo, CaptureMode.video], id: \.self) { m in
                let isOn = mode == m
                Text(m == .photo ? settings.t(.modePhoto) : settings.t(.modeVideo))
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(isOn ? Theme.orange : .white.opacity(0.7))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 7)
                    .background(
                        Capsule().fill(isOn ? .white.opacity(0.18) : .clear)
                    )
                    .onTapGesture {
                        withAnimation(.spring(response: 0.3)) { mode = m }
                    }
            }
        }
        .padding(4)
        .background(Capsule().fill(.black.opacity(0.45)))
    }

    private var recordingTimer: some View {
        HStack(spacing: 7) {
            Circle().fill(.red).frame(width: 11, height: 11)
            Text(String(format: "0:%02d", Int(camera.recordSeconds.rounded())))
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .monospacedDigit()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Capsule().fill(.black.opacity(0.55)))
    }

    private var captureButton: some View {
        Button(action: shutterTapped) {
            ZStack {
                Circle()
                    .strokeBorder(camera.isRecording ? .red : Theme.orange, lineWidth: 5)
                    .frame(width: 80, height: 80)
                if camera.isRecording {
                    // Progress ring toward the 10-second cap.
                    Circle()
                        .trim(from: 0, to: camera.recordSeconds / CameraModel.maxRecordSeconds)
                        .stroke(.red, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .frame(width: 80, height: 80)
                        .rotationEffect(.degrees(-90))
                    RoundedRectangle(cornerRadius: 6)
                        .fill(.red)
                        .frame(width: 30, height: 30)
                } else {
                    Circle()
                        .fill(mode == .video ? .red : .white)
                        .frame(width: 64, height: 64)
                }
            }
        }
        .disabled(!camera.isReady || isCapturing || camera.permissionDenied)
        .opacity(camera.isReady && !camera.permissionDenied ? 1 : 0.4)
    }

    private var permissionDeniedOverlay: some View {
        VStack(spacing: 14) {
            Image(systemName: "video.slash.fill")
                .font(.system(size: 42))
                .foregroundStyle(.white.opacity(0.8))
            Text(settings.t(.noCameraAccess))
                .font(.headline)
                .foregroundStyle(.white)
            Button(settings.t(.openSettings)) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.orange)
        }
    }

    // MARK: - Gestures & actions

    /// Two-finger pinch: scales from the zoom held when the pinch began, all
    /// the way up to the device maximum (CameraModel clamps the value).
    private var zoomGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let base = pinchBaseZoom ?? camera.zoomFactor
                if pinchBaseZoom == nil { pinchBaseZoom = base }
                camera.setZoom(base * value.magnification)
            }
            .onEnded { _ in pinchBaseZoom = nil }
    }

    private var swipeFilterGesture: some Gesture {
        DragGesture(minimumDistance: 40).onEnded { value in
            withAnimation(.spring(response: 0.28)) {
                if value.translation.width < 0 {
                    liveFilter = liveFilter.next()
                } else {
                    liveFilter = liveFilter.previous()
                }
            }
        }
    }

    private func shutterTapped() {
        switch mode {
        case .photo: capture()
        case .video: toggleRecording()
        }
    }

    private func capture() {
        guard !isCapturing else { return }
        isCapturing = true

        withAnimation(.easeIn(duration: 0.08)) { captureFlash = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(.easeOut(duration: 0.2)) { captureFlash = false }
        }

        camera.capturePhoto { image in
            captured = CapturedPhoto(image: image)
            isCapturing = false
        }

        // Safety: never leave the button stuck if the capture silently fails.
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            isCapturing = false
        }
    }

    private func toggleRecording() {
        if camera.isRecording {
            camera.stopRecording()
        } else {
            withAnimation { showFilterStrip = false }
            camera.startRecording { url in
                if let url { capturedVideo = CapturedVideo(url: url) }
            }
        }
    }
}

// MARK: - ZoomBadge
// Tap to cycle through the zoom stages (5× / 10× / MAX).

struct ZoomBadge: View {
    let zoomFactor: CGFloat
    let stageLabel: String

    private var liveLabel: String {
        zoomFactor < 2
            ? String(format: "%.1f×", zoomFactor)
            : String(format: "%.0f×", zoomFactor.rounded())
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "plus.magnifyingglass")
                .font(.system(size: 12, weight: .bold))
            Text(liveLabel)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
            // Stage label only where it adds info (at 5×/10× it would
            // just repeat the live factor).
            if stageLabel == "MAX" {
                Text(stageLabel)
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.orange)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(.black.opacity(0.55))
                .overlay(Capsule().strokeBorder(Theme.orange.opacity(0.8), lineWidth: 1.5))
        )
        .animation(.spring(response: 0.35), value: zoomFactor)
    }
}
