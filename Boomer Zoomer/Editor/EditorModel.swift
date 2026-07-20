import UIKit

// MARK: - EditorModel
// Holds all edit state. The preview image is produced by the SAME pipeline
// as the export (FilterRenderer.render), just on a downsampled base image —
// so the saved photo always matches what's on screen.

@Observable
@MainActor
final class EditorModel {

    // MARK: State observed by the UI

    private(set) var preview: UIImage?
    private(set) var isPreparing = true
    private(set) var isExporting = false

    var filter: FilterType
    var intensity: Double = 0.7
    var quote: TextItem?
    var manualText: TextItem?

    /// Scene categories detected in the photo (drives content-aware quotes).
    private(set) var sceneCategories: Set<QuoteCategory> = []

    /// Tracks shown quotes so each appears once per image and shaking goes back.
    private var cycler = QuoteCycler()

    // MARK: Private

    private let rawImage: UIImage
    private var fullBase: UIImage?      // normalized full resolution (export)
    private var previewBase: UIImage?   // normalized small (interactive preview)
    private var previewTask: Task<Void, Never>?

    init(image: UIImage, initialFilter: FilterType) {
        self.rawImage = image
        self.filter = initialFilter
        Task { await prepare() }
    }

    // MARK: - Preparation

    private func prepare() async {
        let raw = rawImage
        let (full, small) = await Task.detached(priority: .userInitiated) {
            let full  = FilterRenderer.normalized(raw, maxDimension: 3200)
            let small = FilterRenderer.normalized(full, maxDimension: 1300)
            return (full, small)
        }.value
        fullBase = full
        previewBase = small
        preview = small
        isPreparing = false
        refreshPreview()

        // Classify the scene in the background for content-aware quotes.
        let toClassify = small
        Task { sceneCategories = await SceneClassifier.classify(toClassify) }
    }

    // MARK: - Preview

    /// Recomputes the filtered preview off the main thread (cancels stale work).
    func refreshPreview() {
        guard let base = previewBase else { return }
        previewTask?.cancel()
        let f = filter, i = intensity
        previewTask = Task.detached(priority: .userInitiated) { [weak self] in
            // Texts are NOT burned into the preview — they stay interactive
            // SwiftUI overlays until export.
            let rendered = FilterRenderer.render(base: base, filter: f,
                                                 intensity: i, texts: [])
            guard !Task.isCancelled else { return }
            await MainActor.run { [weak self] in
                guard let self, self.filter == f, self.intensity == i else { return }
                self.preview = rendered
            }
        }
    }

    // MARK: - Texts

    func addRandomQuote(code: String, style: QuoteStyle) {
        let text = cycler.next(style: style, matching: sceneCategories,
                               current: quote?.text, code: code)
        applyQuoteText(text)
    }

    /// Whether there is a previous quote to return to.
    var canUndoQuote: Bool { cycler.canGoBack }

    /// Shake / retour button: returns to the previously shown quote.
    func previousQuote() {
        guard let text = cycler.previous() else { return }
        applyQuoteText(text)
    }

    private func applyQuoteText(_ text: String) {
        var item = quote ?? TextItem(text: "", position: CGPoint(x: 0.5, y: 0.62))
        item.text = text
        quote = item
    }

    func setManualText(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            manualText = nil
            return
        }
        var item = manualText ?? TextItem(text: "", position: CGPoint(x: 0.5, y: 0.18))
        item.text = trimmed
        manualText = item
    }

    var activeTexts: [TextItem] {
        [quote, manualText].compactMap { $0 }
    }

    // MARK: - Export

    /// Full-resolution render through the exact same pipeline as the preview.
    func exportImage() async -> UIImage? {
        guard let base = fullBase, !isExporting else { return nil }
        isExporting = true
        defer { isExporting = false }

        let f = filter, i = intensity, texts = activeTexts
        return await Task.detached(priority: .userInitiated) {
            FilterRenderer.render(base: base, filter: f, intensity: i, texts: texts)
        }.value
    }
}
