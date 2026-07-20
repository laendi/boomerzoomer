import UIKit
import Vision

// MARK: - SceneClassifier
// On-device scene recognition (Apple's Vision framework). Maps a photo to a
// small set of QuoteCategory values so the editor can pick a fitting quote.
// Runs entirely offline — no network, no data leaves the device.

nonisolated enum SceneClassifier {

    /// Vision identifier substrings → our quote categories.
    /// The classifier returns hierarchical labels like "outdoor", "plant",
    /// "dog", "beach"; we match by substring so related labels all count.
    private static let mapping: [(needle: String, category: QuoteCategory)] = [
        ("nature", .nature), ("outdoor", .nature), ("landscape", .nature),
        ("mountain", .nature), ("snow", .nature), ("forest", .nature),
        ("field", .nature), ("grass", .nature), ("park", .nature),

        ("animal", .animal), ("dog", .animal), ("cat", .animal),
        ("bird", .animal), ("horse", .animal), ("pet", .animal),
        ("wildlife", .animal), ("fish", .animal),

        ("food", .food), ("meal", .food), ("fruit", .food),
        ("vegetable", .food), ("drink", .food), ("dessert", .food),
        ("cake", .food), ("coffee", .food),

        ("people", .people), ("person", .people), ("face", .people),
        ("crowd", .people), ("portrait", .people), ("selfie", .people),
        ("group", .people), ("baby", .people),

        ("water", .water), ("sea", .water), ("ocean", .water),
        ("beach", .water), ("lake", .water), ("river", .water),
        ("pool", .water), ("waterfall", .water),

        ("sky", .sky), ("cloud", .sky), ("sunset", .sky),
        ("sunrise", .sky), ("sun", .sky), ("star", .sky),

        ("plant", .plant), ("flower", .plant), ("tree", .plant),
        ("garden", .plant), ("leaf", .plant), ("blossom", .plant),

        ("building", .city), ("architecture", .city), ("city", .city),
        ("street", .city), ("urban", .city), ("house", .city),
        ("bridge", .city), ("car", .city),

        ("indoor", .indoor), ("room", .indoor), ("furniture", .indoor),
        ("kitchen", .indoor), ("interior", .indoor),
    ]

    private static let minConfidence: Float = 0.12

    /// Classifies an image into quote categories (best effort, never throws).
    static func classify(_ image: UIImage) async -> Set<QuoteCategory> {
        guard let cg = image.cgImage else { return [] }
        return await Task.detached(priority: .utility) {
            let request = VNClassifyImageRequest()
            let handler = VNImageRequestHandler(cgImage: cg, orientation: .up)
            do {
                try handler.perform([request])
            } catch {
                return []
            }
            guard let results = request.results else { return [] }

            var categories: Set<QuoteCategory> = []
            for obs in results where obs.confidence >= minConfidence {
                let id = obs.identifier.lowercased()
                for entry in mapping where id.contains(entry.needle) {
                    categories.insert(entry.category)
                }
            }
            return categories
        }.value
    }
}
