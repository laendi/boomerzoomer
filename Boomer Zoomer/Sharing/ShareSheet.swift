import SwiftUI
import UIKit

// MARK: - ShareSheet (UIActivityViewController wrapper)

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController,
                                context: Context) {}
}

// MARK: - ShareHelper

enum ShareHelper {

    /// Letterboxes the image onto a black 9:16 canvas (WhatsApp-Status format).
    static func formatForWhatsAppStatus(_ image: UIImage) -> UIImage {
        let targetRatio: CGFloat = 9.0 / 16.0
        let imageRatio = image.size.width / image.size.height

        let targetSize: CGSize
        if imageRatio > targetRatio {
            let w = image.size.width
            targetSize = CGSize(width: w, height: w / targetRatio)
        } else {
            let h = image.size.height
            targetSize = CGSize(width: h * targetRatio, height: h)
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale  = 1
        format.opaque = true

        return UIGraphicsImageRenderer(size: targetSize, format: format).image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(origin: .zero, size: targetSize))
            image.draw(at: CGPoint(x: (targetSize.width  - image.size.width)  / 2,
                                   y: (targetSize.height - image.size.height) / 2))
        }
    }
}
