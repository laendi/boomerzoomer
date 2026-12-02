import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

// MARK: - TextItem
// A text overlay in image-relative coordinates so that the editor preview
// and the final export use exactly the same math.

nonisolated struct TextItem: Identifiable, Equatable {
    let id: UUID
    var text: String
    var fontName: String
    /// Font size as a fraction of the image width (resolution independent).
    var relSize: CGFloat
    /// Center position in unit coordinates (0...1 within the image).
    var position: CGPoint
    /// Rotation in degrees.
    var rotation: Double
    /// Text color as a hex string (e.g. "FFFFFF").
    var colorHex: String

    init(id: UUID = UUID(),
         text: String,
         fontName: String = Theme.defaultFont,
         relSize: CGFloat = 0.055,
         position: CGPoint = CGPoint(x: 0.5, y: 0.75),
         rotation: Double = 0,
         colorHex: String = Theme.defaultTextColor) {
        self.id = id
        self.text = text
        self.fontName = fontName
        self.relSize = relSize
        self.position = position
        self.rotation = rotation
        self.colorHex = colorHex
    }

    func uiFont(forImageWidth width: CGFloat) -> UIFont {
        let size = relSize * width
        return UIFont(name: fontName, size: size) ?? .systemFont(ofSize: size, weight: .bold)
    }

    var uiColor: UIColor { UIColor(hex: colorHex) }
}

// MARK: - FilterRenderer
// THE single rendering pipeline. The editor preview and the exported photo
// both go through `render(...)`, so what you see is exactly what gets saved.

nonisolated enum FilterRenderer {

    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    /// Max width a text block may occupy, as fraction of image width.
    static let textMaxWidthFraction: CGFloat = 0.85

    // MARK: - Public pipeline

    /// Renders the image with the color filter, mistake overlay and burned-in texts.
    static func render(base: UIImage,
                       filter: FilterType,
                       intensity: Double,
                       texts: [TextItem]) -> UIImage {
        let size = base.size
        guard size.width > 1, size.height > 1 else { return base }

        let colored = filter.isColor
            ? (applyColorFilter(to: base, filter: filter, intensity: intensity) ?? base)
            : base

        let format = UIGraphicsImageRendererFormat()
        format.scale  = 1
        format.opaque = true

        let mistake = filter.isMistake
            ? mistakeOverlayImage(filter: filter, intensity: intensity, size: size)
            : nil

        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            colored.draw(in: CGRect(origin: .zero, size: size))
            mistake?.draw(in: CGRect(origin: .zero, size: size))
            for item in texts where !item.text.isEmpty {
                drawText(item, in: ctx.cgContext, size: size)
            }
        }
    }

    /// Transparent overlay (mistake + burned-in texts) at the given size.
    /// Used by the video exporter to composite over each frame.
    static func burnInOverlayImage(filter: FilterType,
                                   intensity: Double,
                                   texts: [TextItem],
                                   size: CGSize) -> UIImage? {
        guard size.width > 1, size.height > 1 else { return nil }
        let hasContent = filter.isMistake || texts.contains { !$0.text.isEmpty }
        guard hasContent else { return nil }

        let mistake = filter.isMistake
            ? mistakeOverlayImage(filter: filter, intensity: intensity, size: size)
            : nil

        let format = UIGraphicsImageRendererFormat()
        format.scale  = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            mistake?.draw(in: CGRect(origin: .zero, size: size))
            for item in texts where !item.text.isEmpty {
                drawText(item, in: ctx.cgContext, size: size)
            }
        }
    }

    /// Normalizes orientation to `.up`, scale 1, and downsamples to `maxDimension` pixels.
    static func normalized(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let pixelW = image.size.width  * image.scale
        let pixelH = image.size.height * image.scale
        guard pixelW > 0, pixelH > 0 else { return image }
        let k = min(1, maxDimension / max(pixelW, pixelH))
        let target = CGSize(width: (pixelW * k).rounded(.down),
                            height: (pixelH * k).rounded(.down))

        let format = UIGraphicsImageRendererFormat()
        format.scale  = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    /// Standalone overlay image for the live camera preview (mistake filters only).
    /// Uses the same drawing code as the export, so live preview matches the photo.
    /// The overlay is softly blurred so the obstruction looks genuinely
    /// out-of-focus, the way a real finger/case on the lens would.
    static func mistakeOverlayImage(filter: FilterType,
                                    intensity: Double,
                                    size: CGSize) -> UIImage? {
        guard filter.isMistake, size.width > 1, size.height > 1 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale  = 1
        format.opaque = false
        let sharp = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            drawMistakeOverlay(filter, intensity: intensity,
                               in: ctx.cgContext, size: size)
        }
        let blurRadius = min(size.width, size.height) * 0.012
        return blurred(sharp, radius: blurRadius) ?? sharp
    }

    /// Gaussian-blurs an image while keeping its original extent (no growth).
    private static func blurred(_ image: UIImage, radius: CGFloat) -> UIImage? {
        guard radius > 0.5, let cg = image.cgImage else { return image }
        let input = CIImage(cgImage: cg)
        let f = CIFilter.gaussianBlur()
        f.inputImage = input
        f.radius = Float(radius)
        guard let out = f.outputImage,
              let outCG = ciContext.createCGImage(out, from: input.extent) else {
            return image
        }
        return UIImage(cgImage: outCG)
    }

    // MARK: - Color filters (Core Image)

    /// Public CIImage color filter — used by the video pipeline so video and
    /// photo share the exact same color math.
    static func colorFilteredCIImage(_ input: CIImage,
                                     filter: FilterType,
                                     intensity: Double) -> CIImage {
        guard filter.isColor else { return input }
        let k = CGFloat(max(0, min(1, intensity)))
        guard k > 0 else { return input }
        return colorFiltered(input, filter: filter, k: k) ?? input
    }

    private static func applyColorFilter(to image: UIImage,
                                         filter: FilterType,
                                         intensity: Double) -> UIImage? {
        let k = CGFloat(max(0, min(1, intensity)))
        guard k > 0, let cg = image.cgImage else { return nil }
        let input = CIImage(cgImage: cg)
        guard let output = colorFiltered(input, filter: filter, k: k),
              let outCG  = ciContext.createCGImage(output, from: input.extent) else {
            return nil
        }
        return UIImage(cgImage: outCG)
    }

    private static func colorFiltered(_ input: CIImage,
                                      filter: FilterType,
                                      k: CGFloat) -> CIImage? {
        switch filter {
        case .sepia:
            // Stronger: full sepia tone plus a contrast/warmth punch so it
            // reads clearly as an old print even at lower intensity.
            let s = CIFilter.sepiaTone()
            s.inputImage = input
            s.intensity  = Float(min(1, 0.7 + 0.3 * k))
            guard let toned = s.outputImage else { return nil }
            let c = CIFilter.colorControls()
            c.inputImage = toned
            c.contrast   = Float(1 + 0.14 * k)
            c.saturation = Float(1 + 0.10 * k)
            return c.outputImage

        case .warm:
            // Punchy golden-hour warmth with extra saturation.
            let t = tinted(input, r: 1 + 0.30 * k, g: 1 + 0.07 * k, b: 1 - 0.28 * k)
            return saturated(t, by: 1 + 0.22 * k)

        case .cool:
            // Cold blue cast with a slight contrast lift.
            let t = tinted(input, r: 1 - 0.26 * k, g: 1 - 0.02 * k, b: 1 + 0.30 * k)
            guard let tinted0 = t else { return nil }
            let c = CIFilter.colorControls()
            c.inputImage = tinted0
            c.saturation = Float(1 + 0.12 * k)
            c.contrast   = Float(1 + 0.08 * k)
            return c.outputImage

        case .faded:
            // Washed-out fax look: heavy desaturation + lifted blacks.
            let f = CIFilter.colorControls()
            f.inputImage = input
            f.saturation = Float(1 - 0.85 * k)
            f.contrast   = Float(1 - 0.30 * k)
            f.brightness = Float(0.12 * k)
            return f.outputImage

        case .sunny:
            // Overexposed tanning-bed glow: bright, punchy, golden.
            let c = CIFilter.colorControls()
            c.inputImage = input
            c.saturation = Float(1 + 0.45 * k)
            guard let saturated0 = c.outputImage else { return nil }
            let e = CIFilter.exposureAdjust()
            e.inputImage = saturated0
            e.ev = Float(0.8 * k)
            guard let exposed = e.outputImage else { return nil }
            return tinted(exposed, r: 1 + 0.18 * k, g: 1 + 0.06 * k, b: 1 - 0.14 * k)

        case .mint:
            // Bold minty cast with a fresh saturation lift.
            let t = tinted(input, r: 1 - 0.16 * k, g: 1 + 0.22 * k, b: 1 + 0.10 * k)
            return saturated(t, by: 1 + 0.18 * k)

        case .mulledWine:
            // Christmas-market glow: wine-red warmth, rosy cheeks and a
            // candle-lit vignette closing in from the edges.
            // Warm the highlights first (pulling blue out keeps skies from
            // turning lavender), then soft-light a wine red over it, which
            // mostly reddens shadows and midtones.
            let t = tinted(input, r: 1 + 0.20 * k, g: 1 - 0.06 * k, b: 1 - 0.22 * k)
            guard let warm = saturated(t, by: 1 + 0.18 * k) else { return nil }
            let wine = CIImage(color: CIColor(red: 0.62, green: 0.04, blue: 0.16,
                                              alpha: 0.90 * k))
                .cropped(to: input.extent)
            let blend = CIFilter.softLightBlendMode()
            blend.inputImage = wine
            blend.backgroundImage = warm
            guard let mulled = blend.outputImage else { return nil }
            let v = CIFilter.vignette()
            v.inputImage = mulled
            v.intensity  = Float(0.9 * k)
            v.radius     = 1.6
            return v.outputImage?.cropped(to: input.extent)

        case .powderSnow:
            // Bright ski-day light: slightly overexposed, desaturated and
            // tipped toward a clean, cold blue-white.
            let e = CIFilter.exposureAdjust()
            e.inputImage = input
            e.ev = Float(0.55 * k)
            guard let exposed = e.outputImage else { return nil }
            let c = CIFilter.colorControls()
            c.inputImage = exposed
            c.saturation = Float(1 - 0.30 * k)
            c.contrast   = Float(1 - 0.06 * k)
            guard let soft = c.outputImage else { return nil }
            return tinted(soft, r: 1 - 0.06 * k, g: 1 + 0.01 * k, b: 1 + 0.12 * k)

        default:
            return input
        }
    }

    private static func tinted(_ input: CIImage,
                               r: CGFloat, g: CGFloat, b: CGFloat) -> CIImage? {
        let f = CIFilter.colorMatrix()
        f.inputImage = input
        f.rVector = CIVector(x: r, y: 0, z: 0, w: 0)
        f.gVector = CIVector(x: 0, y: g, z: 0, w: 0)
        f.bVector = CIVector(x: 0, y: 0, z: b, w: 0)
        f.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        return f.outputImage
    }

    private static func saturated(_ input: CIImage?, by amount: CGFloat) -> CIImage? {
        guard let input else { return nil }
        let f = CIFilter.colorControls()
        f.inputImage = input
        f.saturation = Float(amount)
        return f.outputImage
    }

    // MARK: - Mistake overlays (Core Graphics)
    // Deterministic, layered drawing — parameterized only by size + intensity.

    private static func drawMistakeOverlay(_ filter: FilterType,
                                           intensity: Double,
                                           in ctx: CGContext,
                                           size: CGSize) {
        let k = CGFloat(max(0.25, min(1, intensity)))
        let w = size.width, h = size.height
        let minDim = min(w, h)

        switch filter {
        case .finger:
            drawFinger(in: ctx, size: size, k: k)

        case .thumbSmear:
            // Greasy diagonal smudge: several elongated, rotated soft blobs.
            // Turned up so the grease reads clearly — bigger, denser, wider.
            smearBlob(in: ctx,
                      center: CGPoint(x: 0.34 * w, y: 0.30 * h),
                      radius: minDim * (0.34 + 0.20 * k),
                      angle: -0.45, stretch: 2.1,
                      color: UIColor(red: 0.97, green: 0.93, blue: 0.87, alpha: 1),
                      coreAlpha: 0.58 + 0.32 * k)
            smearBlob(in: ctx,
                      center: CGPoint(x: 0.50 * w, y: 0.42 * h),
                      radius: minDim * (0.22 + 0.14 * k),
                      angle: -0.45, stretch: 2.6,
                      color: UIColor(red: 0.94, green: 0.90, blue: 0.85, alpha: 1),
                      coreAlpha: 0.40 + 0.26 * k)
            // A broad, faint haze tying the streaks together — that hazy
            // "wiped with a greasy thumb" bloom over the whole corner.
            smearBlob(in: ctx,
                      center: CGPoint(x: 0.40 * w, y: 0.34 * h),
                      radius: minDim * (0.42 + 0.22 * k),
                      angle: -0.45, stretch: 1.7,
                      color: UIColor(red: 0.96, green: 0.92, blue: 0.87, alpha: 1),
                      coreAlpha: 0.20 + 0.16 * k)

        case .partialLens:
            // Curved dark occlusion from below — like a finger tip lying
            // across the lens: a huge soft-edged circle centered below frame.
            let coverage = 0.28 + 0.22 * k
            let soft = 0.10 * h
            let center = CGPoint(x: 0.5 * w, y: 1.9 * h)
            let edgeDistance = center.y - h * (1 - coverage)
            let endRadius = edgeDistance + soft
            let solidStop = max(0, (edgeDistance - soft) / endRadius)
            radialBlob(in: ctx,
                       center: center,
                       radius: endRadius,
                       stops: [(UIColor.black.withAlphaComponent(0.98), 0),
                               (UIColor.black.withAlphaComponent(0.98), solidStop),
                               (UIColor.black.withAlphaComponent(0),    1)])

        case .caseFlap:
            drawCaseFlap(in: ctx, size: size, k: k)

        case .foggy:
            drawFog(in: ctx, size: size, k: k)

        case .snow:
            drawSnow(in: ctx, size: size, k: k)

        default:
            break
        }
    }

    // MARK: Winter overlays
    // Positions come from a fixed-seed generator in unit coordinates, so the
    // live preview, the photo and every video frame show the same flakes and
    // droplets at any resolution.

    /// Tiny deterministic PRNG (LCG) — same sequence on every run.
    private struct SeededRandom {
        private var state: UInt64
        init(seed: UInt64) { state = seed }
        mutating func next() -> CGFloat {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(state >> 33) / CGFloat(UInt32.max >> 1)
        }
    }

    /// Phone brought in from the cold: a milky condensation haze, thicker at
    /// the edges, with clear droplets and a few drips punched into it.
    private static func drawFog(in ctx: CGContext, size: CGSize, k: CGFloat) {
        let w = size.width, h = size.height
        let minDim = min(w, h)
        let center = CGPoint(x: w / 2, y: h / 2)
        let halfDiag = hypot(w, h) / 2
        let mist = UIColor(red: 0.92, green: 0.94, blue: 0.96, alpha: 1)

        // 1. Even haze over the whole frame.
        ctx.setFillColor(mist.withAlphaComponent(0.16 + 0.16 * k).cgColor)
        ctx.fill(CGRect(origin: .zero, size: size))

        // 2. Denser condensation toward the edges — the middle stays a bit clearer.
        radialBlob(in: ctx, center: center, radius: halfDiag,
                   stops: [(mist.withAlphaComponent(0), 0),
                           (mist.withAlphaComponent(0), 0.22),
                           (mist.withAlphaComponent(0.42 + 0.30 * k), 0.80),
                           (mist.withAlphaComponent(0.55 + 0.35 * k), 1)])

        // 3. Droplets and drips: punch clear holes into the haze.
        var rng = SeededRandom(seed: 0xF06)
        let dropCount = Int(22 + 26 * k)
        var drops: [(CGPoint, CGFloat)] = []
        ctx.saveGState()
        ctx.setBlendMode(.destinationOut)
        for _ in 0..<dropCount {
            let p = CGPoint(x: rng.next() * w, y: rng.next() * h)
            let r = minDim * (0.006 + 0.016 * rng.next())
            drops.append((p, r))
            radialBlob(in: ctx, center: p, radius: r,
                       stops: [(UIColor.black.withAlphaComponent(0.85), 0),
                               (UIColor.black.withAlphaComponent(0.75), 0.7),
                               (UIColor.black.withAlphaComponent(0), 1)])
        }
        // A few drops have run down and left a clear trail.
        ctx.setLineCap(.round)
        for (p, r) in drops.prefix(Int(3 + 3 * k)) {
            let length = h * (0.08 + 0.18 * rng.next())
            ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.6).cgColor)
            ctx.setLineWidth(r * 0.9)
            ctx.move(to: p)
            ctx.addCurve(to: CGPoint(x: p.x + r * (rng.next() - 0.5) * 2, y: p.y + length),
                         control1: CGPoint(x: p.x + r, y: p.y + length * 0.35),
                         control2: CGPoint(x: p.x - r, y: p.y + length * 0.7))
            ctx.strokePath()
        }
        ctx.restoreGState()

        // 4. A small glint on each droplet so they read as water, not holes.
        for (p, r) in drops {
            radialBlob(in: ctx,
                       center: CGPoint(x: p.x - r * 0.3, y: p.y - r * 0.35),
                       radius: r * 0.45,
                       stops: [(UIColor.white.withAlphaComponent(0.55), 0),
                               (UIColor.white.withAlphaComponent(0), 1)])
        }
    }

    /// Out-of-focus snowflakes right in front of the lens: a few huge, soft
    /// flakes up close and many small, crisper ones further away.
    private static func drawSnow(in ctx: CGContext, size: CGSize, k: CGFloat) {
        let w = size.width, h = size.height
        let minDim = min(w, h)

        // Faint winter-air haze so the flakes sit in the scene.
        ctx.setFillColor(UIColor(red: 0.90, green: 0.94, blue: 1, alpha: 0.06 + 0.06 * k).cgColor)
        ctx.fill(CGRect(origin: .zero, size: size))

        var rng = SeededRandom(seed: 0x5A0)
        let count = Int(70 + 110 * k)
        // Generate all flakes first, then draw far → near so close ones sit on top.
        var flakes: [(CGPoint, CGFloat)] = (0..<count).map { _ in
            (CGPoint(x: rng.next() * w, y: rng.next() * h), rng.next())
        }
        flakes.sort { $0.1 < $1.1 }

        for (p, depth) in flakes {
            let near = depth * depth * depth            // few big ones, many small
            let radius = minDim * (0.004 + 0.085 * near)
            let alpha = 0.92 - 0.45 * near              // close flakes are see-through
            let solid = 0.55 - 0.40 * near              // ... and much softer
            radialBlob(in: ctx, center: p, radius: radius,
                       stops: [(UIColor.white.withAlphaComponent(alpha), 0),
                               (UIColor.white.withAlphaComponent(alpha * 0.85), solid),
                               (UIColor.white.withAlphaComponent(0), 1)])
        }
    }

    // MARK: Finger

    /// A big, very out-of-focus fingertip pressing onto the lens from the
    /// bottom-right CORNER. It only occludes the corner with a soft curved
    /// edge — the way a real finger half over the lens looks — instead of
    /// sitting in the middle of the frame.
    private static func drawFinger(in ctx: CGContext, size: CGSize, k: CGFloat) {
        let w = size.width, h = size.height
        let diag = hypot(w, h)

        // The finger arc is part of a big circle whose center sits just outside
        // the bottom-right corner. Larger coverage → it reaches further in.
        let coverage = 0.42 + 0.22 * k
        let center = CGPoint(x: w * 1.06, y: h * 1.08)
        let endRadius = diag * (0.55 + 0.22 * coverage)
        // Solid skin out to ~70 % of the radius, then a soft (blurry) falloff.
        let solidStop: CGFloat = 0.70

        // 1. Contact shadow just inside the finger edge, on the photo.
        radialBlob(in: ctx, center: center, radius: endRadius * 1.04,
                   stops: [(UIColor.black.withAlphaComponent(0), 0),
                           (UIColor.black.withAlphaComponent(0), solidStop - 0.06),
                           (UIColor.black.withAlphaComponent(0.28 * k), solidStop + 0.02),
                           (UIColor.black.withAlphaComponent(0), 1)])

        // 2. The skin body: opaque skin in the corner, fading along the arc.
        radialBlob(in: ctx, center: center, radius: endRadius,
                   stops: [(UIColor(red: 0.95, green: 0.78, blue: 0.66, alpha: 0.99), 0.0),
                           (UIColor(red: 0.96, green: 0.79, blue: 0.67, alpha: 0.99), 0.45),
                           (UIColor(red: 0.90, green: 0.70, blue: 0.58, alpha: 0.99), solidStop),
                           (UIColor(red: 0.82, green: 0.60, blue: 0.50, alpha: 0.55), solidStop + 0.12),
                           (UIColor(red: 0.82, green: 0.60, blue: 0.50, alpha: 0.0), 1.0)])

        // 3. Greasy out-of-focus highlight where light catches the skin.
        radialBlob(in: ctx,
                   center: CGPoint(x: w * 0.82, y: h * 0.86),
                   radius: diag * 0.22,
                   stops: [(UIColor.white.withAlphaComponent(0.20), 0),
                           (UIColor.white.withAlphaComponent(0.05), 0.5),
                           (UIColor.white.withAlphaComponent(0), 1)])

        // 4. A faint, slightly lighter nail crescent near the leading edge.
        let nailCenter = CGPoint(
            x: center.x - cos(.pi / 4) * endRadius * solidStop,
            y: center.y - sin(.pi / 4) * endRadius * solidStop)
        radialBlob(in: ctx, center: nailCenter, radius: diag * 0.18,
                   stops: [(UIColor(red: 0.98, green: 0.90, blue: 0.85, alpha: 0.30), 0),
                           (UIColor(red: 0.98, green: 0.90, blue: 0.85, alpha: 0.0), 1)])
    }

    // MARK: Case flap

    /// A flip-case leather flap hanging in from the left, with leather grain
    /// shading, a stitched seam and a soft drop shadow.
    private static func drawCaseFlap(in ctx: CGContext, size: CGSize, k: CGFloat) {
        let w = size.width, h = size.height
        let cov = (0.22 + 0.16 * k) * w
        let corner = cov * 0.40

        // Drop shadow cast onto the photo to the right of the flap.
        linearGradient(in: ctx,
                       from: CGPoint(x: cov, y: 0),
                       to:   CGPoint(x: cov + 0.10 * w, y: 0),
                       stops: [(UIColor.black.withAlphaComponent(0.5 * k), 0),
                               (UIColor.black.withAlphaComponent(0),       1)])

        // Flap body (rounded rect bleeding off the top/bottom/left edges).
        let rect = CGRect(x: -corner, y: -corner,
                          width: cov + corner, height: h + 2 * corner)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: corner).cgPath
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        // Base leather tone: fully OPAQUE so no light leaks through the flap,
        // and near-black at the left/outer edge (the hinge side) so that side
        // of the frame stays properly dark. It only lifts to a dark leather
        // grey toward the inner (right) edge where it meets the photo.
        linearGradient(in: ctx,
                       from: CGPoint(x: 0, y: 0),
                       to:   CGPoint(x: cov, y: 0),
                       stops: [(UIColor(red: 0.02, green: 0.02, blue: 0.02, alpha: 1), 0),
                               (UIColor(red: 0.06, green: 0.055, blue: 0.05, alpha: 1), 0.6),
                               (UIColor(red: 0.10, green: 0.09, blue: 0.08, alpha: 1), 1)],
                       options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        // Subtle vertical leather-grain banding.
        for i in stride(from: 0, to: Int(h), by: max(8, Int(h / 60))) {
            let a = (i % 2 == 0) ? 0.04 : 0.0
            ctx.setFillColor(UIColor.white.withAlphaComponent(CGFloat(a)).cgColor)
            ctx.fill(CGRect(x: 0, y: CGFloat(i), width: cov, height: 2))
        }
        // Top edge highlight (light catching the leather).
        linearGradient(in: ctx,
                       from: CGPoint(x: 0, y: 0),
                       to:   CGPoint(x: 0, y: h * 0.12),
                       stops: [(UIColor.white.withAlphaComponent(0.10), 0),
                               (UIColor.white.withAlphaComponent(0),    1)])
        ctx.restoreGState()

        // Stitched seam: a dashed lighter line parallel to the inner edge.
        let seamX = cov - max(10, cov * 0.12)
        ctx.saveGState()
        ctx.setStrokeColor(UIColor(red: 0.62, green: 0.55, blue: 0.45, alpha: 0.8).cgColor)
        ctx.setLineWidth(max(2, w * 0.004))
        ctx.setLineDash(phase: 0, lengths: [max(8, w * 0.012), max(6, w * 0.009)])
        ctx.move(to: CGPoint(x: seamX, y: 0))
        ctx.addLine(to: CGPoint(x: seamX, y: h))
        ctx.strokePath()
        ctx.restoreGState()
    }

    // MARK: Gradient helpers

    /// Radial gradient with arbitrary color stops, fading as specified.
    private static func radialBlob(in ctx: CGContext,
                                   center: CGPoint,
                                   radius: CGFloat,
                                   stops: [(UIColor, CGFloat)]) {
        let colors = stops.map { $0.0.cgColor } as CFArray
        let locations = stops.map { $0.1 }
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                        colors: colors,
                                        locations: locations) else { return }
        ctx.saveGState()
        ctx.drawRadialGradient(gradient,
                               startCenter: center, startRadius: 0,
                               endCenter: center, endRadius: radius,
                               options: [])
        ctx.restoreGState()
    }

    /// Rotated, stretched radial blob — used for greasy smears.
    private static func smearBlob(in ctx: CGContext,
                                  center: CGPoint,
                                  radius: CGFloat,
                                  angle: CGFloat,
                                  stretch: CGFloat,
                                  color: UIColor,
                                  coreAlpha: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: angle)
        ctx.scaleBy(x: stretch, y: 1)
        radialBlob(in: ctx,
                   center: .zero,
                   radius: radius,
                   stops: [(color.withAlphaComponent(coreAlpha),       0),
                           (color.withAlphaComponent(coreAlpha * 0.7), 0.5),
                           (color.withAlphaComponent(0),               1)])
        ctx.restoreGState()
    }

    /// Linear gradient with arbitrary color stops.
    private static func linearGradient(in ctx: CGContext,
                                       from: CGPoint,
                                       to: CGPoint,
                                       stops: [(UIColor, CGFloat)],
                                       options: CGGradientDrawingOptions = []) {
        let colors = stops.map { $0.0.cgColor } as CFArray
        let locations = stops.map { $0.1 }
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                        colors: colors,
                                        locations: locations) else { return }
        ctx.saveGState()
        ctx.drawLinearGradient(gradient, start: from, end: to, options: options)
        ctx.restoreGState()
    }

    // MARK: - Text drawing

    private static func drawText(_ item: TextItem,
                                 in ctx: CGContext,
                                 size: CGSize) {
        let font = item.uiFont(forImageWidth: size.width)
        let textColor = item.uiColor

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center

        // Shadow contrasts with the text color so light text stays readable on
        // bright photos and dark text on dark photos.
        var brightness: CGFloat = 0
        textColor.getWhite(&brightness, alpha: nil)
        let shadow = NSShadow()
        shadow.shadowColor = (brightness > 0.55 ? UIColor.black : UIColor.white)
            .withAlphaComponent(0.6)
        shadow.shadowBlurRadius = font.pointSize * 0.12
        shadow.shadowOffset     = CGSize(width: 0, height: font.pointSize * 0.05)

        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: textColor,
            .paragraphStyle: paragraph,
            .shadow: shadow
        ]
        let string = NSAttributedString(string: item.text, attributes: attributes)

        let maxWidth = size.width * textMaxWidthFraction
        let bounds = string.boundingRect(
            with: CGSize(width: maxWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin],
            context: nil)

        let center = CGPoint(x: item.position.x * size.width,
                             y: item.position.y * size.height)

        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: CGFloat(item.rotation) * .pi / 180)
        string.draw(with: CGRect(x: -maxWidth / 2,
                                 y: -bounds.height / 2,
                                 width: maxWidth,
                                 height: bounds.height.rounded(.up) + font.pointSize),
                    options: [.usesLineFragmentOrigin],
                    context: nil)
        ctx.restoreGState()
    }
}
