import SwiftUI
import AVFoundation

// MARK: - PlayerLayerView (AVPlayerLayer, aspect-fit, no controls)

struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerUIView {
        let v = PlayerUIView()
        v.playerLayer.player = player
        v.playerLayer.videoGravity = .resizeAspect
        return v
    }

    func updateUIView(_ uiView: PlayerUIView, context: Context) {
        if uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
    }

    final class PlayerUIView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}

// MARK: - VideoEditorView

struct VideoEditorView: View {
    @Environment(GalleryStore.self) private var store
    @Environment(Settings.self) private var settings

    @State var model: VideoEditorModel
    let onDone: () -> Void

    private enum TextTarget: String, Identifiable {
        case quote, manual
        var id: String { rawValue }
    }

    @State private var showFilterStrip = false
    @State private var editTarget: TextTarget?
    @State private var textDraft = ""
    @State private var textFont = Theme.defaultFont
    @State private var textColor = Theme.defaultTextColor
    @AppStorage("quoteStyle") private var quoteStyleRaw = QuoteStyle.mixed.rawValue
    private var quoteStyle: Binding<QuoteStyle> {
        Binding(get: { (QuoteStyle(rawValue: quoteStyleRaw) ?? .mixed).resolved() },
                set: { quoteStyleRaw = $0.rawValue })
    }

    @State private var shareURL: URL?
    @State private var toast: String?
    @State private var didSave = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            videoArea
            VStack(spacing: 0) {
                topBar
                Spacer()
                if let toast {
                    ToastView(text: toast).padding(.bottom, 16)
                }
                bottomControls
            }
        }
        .statusBarHidden()
        .onShake { if model.quote != nil { model.previousQuote() } }
        .sheet(item: $editTarget) { target in textSheet(for: target) }
        .sheet(isPresented: Binding(
            get: { shareURL != nil },
            set: { if !$0 { shareURL = nil } }
        )) {
            if let shareURL { ShareSheet(items: [shareURL]) }
        }
    }

    // MARK: - Video + overlays

    private var videoArea: some View {
        GeometryReader { geo in
            if model.isPreparing {
                ProgressView().tint(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let fitted = AVMakeRect(aspectRatio: model.videoSize,
                                        insideRect: CGRect(origin: .zero, size: geo.size))
                ZStack {
                    PlayerLayerView(player: model.player)
                        .frame(width: fitted.width, height: fitted.height)
                        .position(x: fitted.midX, y: fitted.midY)

                    if model.filter.isMistake {
                        MistakeOverlayView(filter: model.filter, intensity: model.intensity)
                            .frame(width: fitted.width, height: fitted.height)
                            .position(x: fitted.midX, y: fitted.midY)
                            .allowsHitTesting(false)
                    }

                    if let quote = model.quote {
                        EditableTextOverlay(
                            item: Binding(get: { model.quote ?? quote },
                                          set: { model.quote = $0 }),
                            imageRect: fitted,
                            onTap: { openTextEditor(.quote) },
                            onShuffle: {
                                withAnimation(.spring(response: 0.35)) {
                                    model.addRandomQuote(code: settings.code,
                                                         style: quoteStyle.wrappedValue)
                                }
                            },
                            onPrevious: model.canUndoQuote ? {
                                withAnimation(.spring(response: 0.35)) {
                                    model.previousQuote()
                                }
                            } : nil,
                            onDelete: { withAnimation { model.quote = nil } })
                    }
                    if let manual = model.manualText {
                        EditableTextOverlay(
                            item: Binding(get: { model.manualText ?? manual },
                                          set: { model.manualText = $0 }),
                            imageRect: fitted,
                            onTap: { openTextEditor(.manual) },
                            onShuffle: nil,
                            onDelete: { withAnimation { model.manualText = nil } })
                    }
                }
            }
        }
        .padding(.vertical, 60)
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack {
            Button { onDone() } label: {
                Image(systemName: "xmark").cameraControlStyle()
            }
            Spacer()
            shareMenu
            Button(action: save) {
                if model.isExporting {
                    ProgressView().tint(.white)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(.black.opacity(0.45)))
                } else {
                    Image(systemName: didSave ? "checkmark" : "square.and.arrow.down")
                        .cameraControlStyle()
                }
            }
            .disabled(model.isPreparing || model.isExporting)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var shareMenu: some View {
        Button {
            exportThen { shareURL = $0 }
        } label: {
            Image(systemName: "square.and.arrow.up").cameraControlStyle()
        }
        .disabled(model.isPreparing || model.isExporting)
    }

    // MARK: - Bottom controls

    private var bottomControls: some View {
        VStack(spacing: 10) {
            if model.filter != .none {
                HStack(spacing: 12) {
                    Image(systemName: "dial.low").foregroundStyle(.white.opacity(0.8))
                    Slider(value: Binding(get: { model.intensity },
                                          set: { model.intensity = $0 }), in: 0.15...1)
                        .tint(Theme.orange)
                }
                .padding(.horizontal, 24)
            }

            if showFilterStrip {
                FilterStrip(selection: Binding(get: { model.filter },
                                               set: { model.filter = $0 }))
            }

            if model.quote != nil {
                QuoteStyleStrip(selection: quoteStyle) {
                    withAnimation(.spring(response: 0.35)) {
                        model.addRandomQuote(code: settings.code,
                                             style: quoteStyle.wrappedValue)
                    }
                }
                .padding(.bottom, 2)
                .transition(.opacity)
            }

            HStack(spacing: 14) {
                controlButton(icon: "camera.filters", label: settings.t(.filterLabel),
                              active: showFilterStrip) {
                    withAnimation(.spring(response: 0.3)) { showFilterStrip.toggle() }
                }
                quoteButton
                controlButton(icon: "textformat", label: settings.t(.textLabel),
                              active: model.manualText != nil) {
                    openTextEditor(.manual)
                }
            }
            .padding(.bottom, 18)
        }
        .background(
            LinearGradient(colors: [.clear, .black.opacity(0.6)],
                           startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
        )
    }

    private var quoteButton: some View {
        controlButton(icon: "text.quote",
                      label: model.quote == nil ? settings.t(.quoteLabel) : settings.t(.quoteNewLabel),
                      active: model.quote != nil) {
            withAnimation(.spring(response: 0.35)) {
                model.addRandomQuote(code: settings.code, style: quoteStyle.wrappedValue)
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: model.quote?.text)
    }

    private func controlButton(icon: String, label: String, active: Bool,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold))
                Text(label).font(.system(size: 11, weight: .semibold, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            .foregroundStyle(.white)
            .frame(width: 84, height: 54)
            .background(RoundedRectangle(cornerRadius: 12)
                .fill(active ? Theme.orange.opacity(0.85) : .white.opacity(0.14)))
        }
    }

    // MARK: - Text sheet

    private func textSheet(for target: TextTarget) -> some View {
        TextEditSheet(
            title: target == .quote ? settings.t(.titleQuote) : settings.t(.titleManual),
            placeholder: target == .quote ? settings.t(.quotePlaceholder)
                                          : settings.t(.textPlaceholder),
            text: $textDraft, fontName: $textFont, colorHex: $textColor,
            onDone: { applyTextEdit(for: target) })
    }

    private func openTextEditor(_ target: TextTarget) {
        let item = (target == .quote) ? model.quote : model.manualText
        textDraft  = item?.text ?? ""
        textFont   = item?.fontName ?? Theme.defaultFont
        textColor  = item?.colorHex ?? Theme.defaultTextColor
        editTarget = target
    }

    private func applyTextEdit(for target: TextTarget) {
        let trimmed = textDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        switch target {
        case .manual:
            model.setManualText(trimmed)
            if var item = model.manualText {
                item.fontName = textFont; item.colorHex = textColor
                model.manualText = item
            }
        case .quote:
            if trimmed.isEmpty {
                model.quote = nil
            } else {
                var item = model.quote ?? TextItem(text: "", position: CGPoint(x: 0.5, y: 0.78))
                item.text = trimmed; item.fontName = textFont; item.colorHex = textColor
                model.quote = item
            }
        }
        editTarget = nil
    }

    // MARK: - Actions

    private func exportThen(_ handler: @escaping (URL) -> Void) {
        Task {
            if let url = await model.exportVideo() { handler(url) }
        }
    }

    private func save() {
        guard !didSave else { onDone(); return }
        Task {
            guard let url = await model.exportVideo() else { return }
            // Save into the gallery (moves the temp file), and a copy to Photos.
            _ = await GalleryStore.exportVideoToPhotosLibrary(url)
            await store.saveVideo(from: url, filter: model.filter)

            didSave = true
            withAnimation { toast = settings.t(.saved) }
            try? await Task.sleep(for: .seconds(1.1))
            onDone()
        }
    }
}

// MARK: - MistakeOverlayView (live mistake overlay over the video preview)

private struct MistakeOverlayView: View {
    let filter: FilterType
    let intensity: Double

    @State private var image: UIImage?
    @State private var renderedKey = ""

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let image {
                    Image(uiImage: image).resizable()
                        .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            .onAppear { refresh(geo.size) }
            .onChange(of: filter) { refresh(geo.size) }
            .onChange(of: intensity) { refresh(geo.size) }
            .onChange(of: geo.size) { refresh(geo.size) }
        }
    }

    private func refresh(_ size: CGSize) {
        guard size.width > 1, size.height > 1 else { return }
        let key = "\(filter.rawValue)-\(Int(intensity * 100))-\(Int(size.width))x\(Int(size.height))"
        guard key != renderedKey else { return }
        renderedKey = key
        let f = filter, i = intensity
        Task.detached(priority: .userInitiated) {
            let img = FilterRenderer.mistakeOverlayImage(filter: f, intensity: i, size: size)
            await MainActor.run { if renderedKey == key { image = img } }
        }
    }
}
