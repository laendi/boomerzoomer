import SwiftUI
import AVFoundation

// MARK: - EditorView
// Shown after capture (or from the gallery). Filter, Kalenderspruch and
// custom text; everything is rendered through FilterRenderer on export.

struct EditorView: View {
    @Environment(GalleryStore.self) private var store
    @Environment(Settings.self) private var settings
    @Environment(\.horizontalSizeClass) private var hSize

    @State var model: EditorModel
    let onDone: () -> Void

    /// Which text item the edit sheet is working on.
    private enum TextTarget: String, Identifiable {
        case quote, manual
        var id: String { rawValue }
    }

    // Panels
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

    // Output
    @State private var shareImage: UIImage?
    @State private var toast: String?
    @State private var didSave = false

    /// Side panel instead of a bottom bar once the screen is genuinely wide
    /// (foldable inner display, iPhone landscape on the big models, iPad).
    /// 640 pt floor: the Duo's inner display measures 669 pt across.
    private func isWide(_ width: CGFloat) -> Bool {
        hSize == .regular && width >= 640
    }

    /// A fixed 320 pt panel would eat half of a 669 pt inner display, so it
    /// gives way on narrower screens and the picture keeps the room.
    private func panelWidth(_ width: CGFloat) -> CGFloat {
        min(320, max(240, width * 0.34))
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.ignoresSafeArea()

                if isWide(geo.size.width) {
                    HStack(spacing: 0) {
                        ZStack {
                            photoArea
                            VStack(spacing: 0) {
                                topBar
                                Spacer()
                                if let toast {
                                    ToastView(text: toast).padding(.bottom, 16)
                                }
                            }
                        }
                        sidePanel
                            .frame(width: panelWidth(geo.size.width))
                    }
                } else {
                    photoArea

                    VStack(spacing: 0) {
                        topBar
                        Spacer()
                        if let toast {
                            ToastView(text: toast).padding(.bottom, 16)
                        }
                        bottomControls
                    }
                }
            }
        }
        .statusBarHidden()
        .onShake { if model.quote != nil { model.previousQuote() } }
        .onChange(of: model.filter) { model.refreshPreview() }
        .onChange(of: model.intensity) { model.refreshPreview() }
        .sheet(item: $editTarget) { target in textSheet(for: target) }
        .sheet(isPresented: Binding(
            get: { shareImage != nil },
            set: { if !$0 { shareImage = nil } }
        )) {
            if let shareImage {
                ShareSheet(items: [shareImage])
            }
        }
    }

    // MARK: - Photo + overlays

    private var photoArea: some View {
        GeometryReader { geo in
            if let preview = model.preview {
                let fitted = AVMakeRect(aspectRatio: preview.size,
                                        insideRect: CGRect(origin: .zero, size: geo.size))
                ZStack {
                    Image(uiImage: preview)
                        .resizable()
                        .frame(width: fitted.width, height: fitted.height)
                        .position(x: fitted.midX, y: fitted.midY)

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
                            onDelete: {
                                withAnimation { model.quote = nil }
                            })
                    }
                    if let manual = model.manualText {
                        EditableTextOverlay(
                            item: Binding(get: { model.manualText ?? manual },
                                          set: { model.manualText = $0 }),
                            imageRect: fitted,
                            onTap: { openTextEditor(.manual) },
                            onShuffle: nil,
                            onDelete: {
                                withAnimation { model.manualText = nil }
                            })
                    }
                }
            } else {
                ProgressView()
                    .tint(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                    ProgressView()
                        .tint(.white)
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
        Menu {
            Button {
                exportThen { shareImage = $0 }
            } label: {
                Label(settings.t(.share), systemImage: "square.and.arrow.up")
            }
            Button {
                exportThen { shareImage = ShareHelper.formatForWhatsAppStatus($0) }
            } label: {
                Label(settings.t(.shareStatus), systemImage: "rectangle.portrait")
            }
        } label: {
            Image(systemName: "square.and.arrow.up").cameraControlStyle()
        }
        .disabled(model.isPreparing || model.isExporting)
    }

    // MARK: - Bottom controls

    private var filterBinding: Binding<FilterType> {
        Binding(get: { model.filter }, set: { model.filter = $0 })
    }

    @ViewBuilder
    private var intensitySlider: some View {
        if model.filter != .none {
            HStack(spacing: 12) {
                Image(systemName: "dial.low")
                    .foregroundStyle(.white.opacity(0.8))
                Slider(value: Binding(
                    get: { model.intensity },
                    set: { model.intensity = $0 }
                ), in: 0.15...1)
                .tint(Theme.orange)
            }
        }
    }

    /// Quote style chips appear while a quote is on screen.
    @ViewBuilder
    private var quoteStyleChips: some View {
        if model.quote != nil {
            QuoteStyleStrip(selection: quoteStyle) {
                withAnimation(.spring(response: 0.35)) {
                    model.addRandomQuote(code: settings.code,
                                         style: quoteStyle.wrappedValue)
                }
            }
            .transition(.opacity)
        }
    }

    private var filterToggleControl: some View {
        controlButton(icon: "camera.filters",
                      label: settings.t(.filterLabel),
                      active: showFilterStrip) {
            withAnimation(.spring(response: 0.3)) {
                showFilterStrip.toggle()
            }
        }
    }

    private var textControl: some View {
        controlButton(icon: "textformat",
                      label: settings.t(.textLabel),
                      active: model.manualText != nil) {
            openTextEditor(.manual)
        }
    }

    // MARK: - Side panel (wide screens)
    // There is room here, so the filters stay visible instead of hiding
    // behind a toggle — the picture keeps the stage, the tools sit next to it.

    private var sidePanel: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                quoteButton
                textControl
            }
            .padding(.top, 14)

            intensitySlider
            quoteStyleChips

            Divider().overlay(.white.opacity(0.15))

            FilterRail(selection: filterBinding)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .background(.black.opacity(0.35))
    }

    // MARK: - Bottom controls (phone / outer display)

    private var bottomControls: some View {
        VStack(spacing: 10) {
            intensitySlider
                .padding(.horizontal, 24)

            if showFilterStrip {
                FilterStrip(selection: filterBinding)
            }

            quoteStyleChips
                .padding(.bottom, 2)

            HStack(spacing: 14) {
                filterToggleControl
                quoteButton
                textControl
            }
            .padding(.bottom, 18)
        }
        .background(
            LinearGradient(colors: [.clear, .black.opacity(0.6)],
                           startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
        )
    }

    /// Tap: insert a random Kalenderspruch — tap again for a new one.
    /// Editing and removal happen directly on the sticker (Instagram-style).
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
            controlLabel(icon: icon, label: label, active: active)
        }
    }

    private func controlLabel(icon: String, label: String, active: Bool) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(.white)
        .frame(width: 84, height: 54)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(active ? Theme.orange.opacity(0.85) : .white.opacity(0.14))
        )
    }

    // MARK: - Text sheet (shared by quote and custom text)

    private func textSheet(for target: TextTarget) -> some View {
        TextEditSheet(
            title: target == .quote ? settings.t(.titleQuote) : settings.t(.titleManual),
            placeholder: target == .quote ? settings.t(.quotePlaceholder)
                                          : settings.t(.textPlaceholder),
            text: $textDraft,
            fontName: $textFont,
            colorHex: $textColor,
            onDone: { applyTextEdit(for: target) }
        )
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
                item.fontName = textFont
                item.colorHex = textColor
                model.manualText = item
            }
        case .quote:
            if trimmed.isEmpty {
                model.quote = nil
            } else {
                var item = model.quote ?? TextItem(text: "",
                                                   position: CGPoint(x: 0.5, y: 0.78))
                item.text = trimmed
                item.fontName = textFont
                item.colorHex = textColor
                model.quote = item
            }
        }
        editTarget = nil
    }

    // MARK: - Actions

    private func exportThen(_ handler: @escaping (UIImage) -> Void) {
        Task {
            if let image = await model.exportImage() {
                handler(image)
            }
        }
    }

    private func save() {
        guard !didSave else { onDone(); return }
        Task {
            guard let image = await model.exportImage() else { return }
            await store.save(image: image, filter: model.filter)
            // Best effort: also drop a copy into the system Photos library.
            _ = await GalleryStore.exportToPhotosLibrary(image)

            didSave = true
            withAnimation { toast = settings.t(.saved) }
            try? await Task.sleep(for: .seconds(1.1))
            onDone()
        }
    }
}
