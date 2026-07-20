import AVFoundation
import UIKit
import CoreImage

// MARK: - VideoExporter
// Burns the color filter + mistake overlay + texts into a video file,
// using the SAME FilterRenderer code as the photo pipeline so video output
// matches the editor preview.

nonisolated enum VideoExporter {

    enum ExportError: Error { case noVideoTrack, exportFailed }

    /// Renders `sourceURL` with the given edits and returns a new temp file URL.
    static func export(sourceURL: URL,
                       filter: FilterType,
                       intensity: Double,
                       texts: [TextItem]) async throws -> URL {
        let asset = AVURLAsset(url: sourceURL)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw ExportError.noVideoTrack
        }

        let renderSize = await VideoTools.renderSize(of: track)
        guard renderSize.width > 1, renderSize.height > 1 else {
            throw ExportError.noVideoTrack
        }

        // Static overlay (mistake + texts) rendered once at video resolution.
        // A CIImage created from a CGImage is already upright, exactly like the
        // handler's sourceImage — so no flip is needed; we only align its origin
        // to the source frame's extent before compositing.
        let overlayCI: CIImage? = FilterRenderer.burnInOverlayImage(
            filter: filter, intensity: intensity, texts: texts, size: renderSize)
            .flatMap { $0.cgImage }
            .map { CIImage(cgImage: $0) }

        let composition = try await AVVideoComposition.videoComposition(
            with: asset,
            applyingCIFiltersWithHandler: { request in
                var image = FilterRenderer.colorFilteredCIImage(
                    request.sourceImage, filter: filter, intensity: intensity)
                if let overlayCI {
                    // Both the overlay (from a CGImage) and the source frame are
                    // already upright in CIImage space, so we just align the
                    // overlay's origin to the frame and composite — no flip.
                    let origin = request.sourceImage.extent.origin
                    let placed = overlayCI.transformed(
                        by: CGAffineTransform(translationX: origin.x, y: origin.y))
                    image = placed.composited(over: image)
                }
                request.finish(with: image.cropped(to: request.sourceImage.extent),
                               context: nil)
            })

        guard let export = AVAssetExportSession(
            asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
            throw ExportError.exportFailed
        }
        let outURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("bz-export-\(UUID().uuidString).mov")
        export.outputURL = outURL
        export.outputFileType = .mov
        export.videoComposition = composition
        export.shouldOptimizeForNetworkUse = true

        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            export.exportAsynchronously { cont.resume() }
        }
        guard export.status == .completed else {
            throw export.error ?? ExportError.exportFailed
        }
        return outURL
    }
}
