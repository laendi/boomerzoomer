import SwiftUI

// MARK: - SlideshowView ("Dia-Abend")
// Full-screen slide show of the saved masterpieces. This is what a book-style
// foldable is good for: propped half-open it stands on its own, so the inner
// display becomes a little picture frame — Opas Dia-Abend, ohne Projektor.
//
// Quotes are already burned into the stored photos by FilterRenderer, so the
// pictures simply get the stage; nothing is drawn on top again.

struct SlideshowView: View {
    @Environment(GalleryStore.self) private var store
    @Environment(Settings.self) private var settings

    /// Photos only — videos are skipped (they bring their own timing).
    let photos: [StoredPhoto]
    let onClose: () -> Void

    @State private var index = 0
    @State private var image: UIImage?
    @State private var isPaused = false
    @State private var showControls = true
    @State private var hideWorkItem: Task<Void, Never>?

    private let slideDuration: Double = 4.5

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            ZStack {
                if let image {
                    SlideImage(image: image, zoomDuration: slideDuration + 1.5)
                        .id(index)
                        .transition(.opacity)
                } else {
                    ProgressView().tint(.white)
                }
            }
            .ignoresSafeArea()

            if showControls {
                controls.transition(.opacity)
            }
        }
        .statusBarHidden()
        .contentShape(Rectangle())
        .onTapGesture { toggleControls() }
        .gesture(
            DragGesture(minimumDistance: 40).onEnded { value in
                if value.translation.width < 0 { step(+1) } else { step(-1) }
            }
        )
        // Load the picture for the current slide.
        .task(id: index) {
            guard photos.indices.contains(index) else { return }
            image = await store.fullImage(for: photos[index])
        }
        // Advance on its own; restarts whenever the slide or pause state changes.
        .task(id: "\(index)-\(isPaused)") {
            guard !isPaused, photos.count > 1 else { return }
            try? await Task.sleep(for: .seconds(slideDuration))
            guard !Task.isCancelled else { return }
            step(+1)
        }
        // A picture frame that dims itself would miss the point.
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            scheduleControlsHide()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            hideWorkItem?.cancel()
        }
    }

    // MARK: - Controls

    private var controls: some View {
        VStack {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark").cameraControlStyle()
                }
                .accessibilityLabel(settings.t(.done))

                Spacer()

                if photos.count > 1 {
                    Text("\(index + 1) / \(photos.count)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(.black.opacity(0.55)))
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)

            Spacer()

            HStack(spacing: 34) {
                Button { step(-1) } label: {
                    Image(systemName: "backward.fill").cameraControlStyle()
                }
                .accessibilityLabel(settings.t(.slideshowPrevious))

                Button {
                    isPaused.toggle()
                    scheduleControlsHide()
                } label: {
                    Image(systemName: isPaused ? "play.fill" : "pause.fill")
                        .cameraControlStyle()
                }
                .accessibilityLabel(settings.t(isPaused ? .slideshowPlay : .slideshowPause))

                Button { step(+1) } label: {
                    Image(systemName: "forward.fill").cameraControlStyle()
                }
                .accessibilityLabel(settings.t(.slideshowNext))
            }
            .padding(.bottom, 28)
        }
    }

    // MARK: - Actions

    private func step(_ delta: Int) {
        guard !photos.isEmpty else { return }
        withAnimation(.easeInOut(duration: 0.55)) {
            index = (index + delta + photos.count) % photos.count
        }
    }

    private func toggleControls() {
        withAnimation(.easeInOut(duration: 0.2)) { showControls.toggle() }
        if showControls { scheduleControlsHide() }
    }

    /// Controls fade out on their own so the picture is left alone.
    private func scheduleControlsHide() {
        hideWorkItem?.cancel()
        hideWorkItem = Task {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.3)) { showControls = false }
        }
    }
}

// MARK: - SlideImage
// One slide with a slow Ken Burns push-in. Each slide gets a fresh identity
// from the caller, so `onAppear` restarts the zoom from the beginning.

private struct SlideImage: View {
    let image: UIImage
    let zoomDuration: Double

    @State private var zoomedIn = false

    var body: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFit()
            // Deliberately gentle: the picture is drawn to fit, so any zoom
            // crops the edges — and a quote the user dragged to the bottom
            // must not get cut off. 4% drift reads as movement, 8% risked
            // clipping the punchline.
            .scaleEffect(zoomedIn ? 1.04 : 1.0)
            .onAppear {
                withAnimation(.easeInOut(duration: zoomDuration)) { zoomedIn = true }
            }
    }
}
