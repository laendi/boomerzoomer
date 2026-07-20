import AVFoundation
import UIKit
import Combine

// MARK: - VideoEditorModel
// Drives the video editor: a looping AVPlayer preview with the live color
// filter, plus interactive text/mistake overlays that are burned in on export
// through the same FilterRenderer code as photos.

// Small nonisolated holder that removes its NotificationCenter observer on
// dealloc — keeps the @MainActor model free of any deinit isolation issues.
private final class ObserverBox {
    var token: NSObjectProtocol?
    deinit {
        if let token { NotificationCenter.default.removeObserver(token) }
    }
}

@Observable
@MainActor
final class VideoEditorModel {

    let player = AVPlayer()
    private(set) var videoSize: CGSize = CGSize(width: 9, height: 16)
    private(set) var isPreparing = true
    private(set) var isExporting = false

    var filter: FilterType {
        didSet { Task { await updateComposition() } }
    }
    var intensity: Double = 0.7 {
        didSet { Task { await updateComposition() } }
    }
    var quote: TextItem?
    var manualText: TextItem?

    /// Scene categories detected in the first frame (content-aware quotes).
    private(set) var sceneCategories: Set<QuoteCategory> = []

    /// Tracks shown quotes so each appears once per video and shaking goes back.
    private var cycler = QuoteCycler()

    let sourceURL: URL
    private var asset: AVURLAsset
    private var playerItem: AVPlayerItem?
    /// Holds the loop observer; it removes itself when the model deallocates,
    /// so the model's own deinit never has to touch isolated state.
    private let loop = ObserverBox()

    init(sourceURL: URL, initialFilter: FilterType) {
        self.sourceURL = sourceURL
        self.filter = initialFilter
        self.asset = AVURLAsset(url: sourceURL)
        Task { await prepare() }
    }

    // MARK: - Setup

    private func prepare() async {
        guard let track = try? await asset.loadTracks(withMediaType: .video).first else {
            isPreparing = false
            return
        }
        videoSize = await VideoTools.renderSize(of: track)

        let item = AVPlayerItem(asset: asset)
        item.videoComposition = await VideoTools.colorComposition(
            for: asset, filter: filter, intensity: intensity)
        playerItem = item
        player.replaceCurrentItem(with: item)

        // Loop playback.
        loop.token = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item, queue: .main) { [weak self] _ in
                self?.player.seek(to: .zero)
                self?.player.play()
            }

        isPreparing = false
        player.play()

        // Classify the first frame for content-aware quotes. The detached work
        // lives in a static helper so `self` isn't captured in concurrent code.
        let url = sourceURL
        Task { self.sceneCategories = await Self.detectCategories(url: url) }
    }

    private static func detectCategories(url: URL) async -> Set<QuoteCategory> {
        let thumb = await Task.detached(priority: .utility) {
            VideoTools.thumbnail(for: url, maxDimension: 800)
        }.value
        guard let thumb else { return [] }
        return await SceneClassifier.classify(thumb)
    }

    private func updateComposition() async {
        guard let item = playerItem else { return }
        let comp = await VideoTools.colorComposition(
            for: asset, filter: filter, intensity: intensity)
        item.videoComposition = comp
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
        guard !trimmed.isEmpty else { manualText = nil; return }
        var item = manualText ?? TextItem(text: "", position: CGPoint(x: 0.5, y: 0.18))
        item.text = trimmed
        manualText = item
    }

    var activeTexts: [TextItem] { [quote, manualText].compactMap { $0 } }

    // MARK: - Playback control

    func pause() { player.pause() }
    func resume() { player.play() }

    // MARK: - Export

    func exportVideo() async -> URL? {
        guard !isExporting else { return nil }
        isExporting = true
        defer { isExporting = false }
        return try? await VideoExporter.export(
            sourceURL: sourceURL,
            filter: filter,
            intensity: intensity,
            texts: activeTexts)
    }
}
