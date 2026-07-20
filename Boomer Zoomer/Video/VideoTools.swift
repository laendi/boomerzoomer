import AVFoundation
import UIKit
import CoreImage

// MARK: - VideoTools
// Shared helpers for thumbnails, render size and the live color composition.

nonisolated enum VideoTools {

    /// First-frame thumbnail for the gallery, downsampled to `maxDimension`.
    static func thumbnail(for url: URL, maxDimension: CGFloat) -> UIImage? {
        let asset = AVURLAsset(url: url)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.maximumSize = CGSize(width: maxDimension, height: maxDimension)
        let time = CMTime(seconds: 0.1, preferredTimescale: 600)
        guard let cg = try? gen.copyCGImage(at: time, actualTime: nil) else { return nil }
        return UIImage(cgImage: cg)
    }

    /// Oriented render size of a video (after applying its preferred transform).
    static func renderSize(of track: AVAssetTrack) async -> CGSize {
        let naturalSize = (try? await track.load(.naturalSize)) ?? .zero
        let transform = (try? await track.load(.preferredTransform)) ?? .identity
        let t = naturalSize.applying(transform)
        return CGSize(width: abs(t.width), height: abs(t.height))
    }

    /// Builds an AVVideoComposition that applies just the color filter — used
    /// for the live editor preview (text/mistake overlays are drawn on top in
    /// SwiftUI and only burned in on export).
    static func colorComposition(for asset: AVAsset,
                                 filter: FilterType,
                                 intensity: Double) async -> AVVideoComposition? {
        guard filter.isColor else { return nil }
        return try? await AVVideoComposition.videoComposition(
            with: asset,
            applyingCIFiltersWithHandler: { request in
                let out = FilterRenderer.colorFilteredCIImage(
                    request.sourceImage, filter: filter, intensity: intensity)
                request.finish(with: out.cropped(to: request.sourceImage.extent),
                               context: nil)
            })
    }
}
