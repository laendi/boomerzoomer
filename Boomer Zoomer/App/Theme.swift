import SwiftUI

// MARK: - Theme

nonisolated enum Theme {
    static let orange     = Color(red: 1.0, green: 0.42, blue: 0.21)
    static let darkBrown  = Color(red: 0.24, green: 0.12, blue: 0.0)

    struct FontOption: Identifiable {
        let name: String
        let postScript: String
        var id: String { postScript }
    }

    /// Fonts offered in the text editor. Names are universal enough to read in
    /// both languages, so they don't need translating.
    static let fonts: [FontOption] = [
        FontOption(name: "Tafel",     postScript: "ChalkboardSE-Bold"),
        FontOption(name: "Marker",    postScript: "MarkerFelt-Wide"),
        FontOption(name: "Schnörkel", postScript: "SnellRoundhand-Bold"),
        FontOption(name: "Typewriter", postScript: "AmericanTypewriter-Bold"),
        // Serif / classic (like a printed calendar)
        FontOption(name: "Klassisch", postScript: "Georgia-Bold"),
        FontOption(name: "Elegant",   postScript: "Didot-Bold"),
        // Narrow / modern
        FontOption(name: "Modern",    postScript: "AvenirNextCondensed-Bold"),
        FontOption(name: "Futura",    postScript: "Futura-CondensedExtraBold")
    ]

    static let defaultFont = "ChalkboardSE-Bold"

    /// Text colors offered in the editor.
    struct TextColor: Identifiable {
        let hex: String
        var id: String { hex }
        var color: Color { Color(hex: hex) }
    }

    static let textColors: [TextColor] = [
        TextColor(hex: "FFFFFF"), // white
        TextColor(hex: "000000"), // black
        TextColor(hex: "FF6B36"), // boomer orange
        TextColor(hex: "FFD23F"), // sunny yellow
        TextColor(hex: "F25F5C"), // coral red
        TextColor(hex: "59CD90"), // mint green
        TextColor(hex: "4D9DE0"), // sky blue
        TextColor(hex: "C77DFF")  // soft purple
    ]

    static let defaultTextColor = "FFFFFF"
}

// MARK: - Color / UIColor hex helpers

extension Color {
    nonisolated init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r = Double((v & 0xFF0000) >> 16) / 255
        let g = Double((v & 0x00FF00) >> 8) / 255
        let b = Double(v & 0x0000FF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

extension UIColor {
    nonisolated convenience init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r = CGFloat((v & 0xFF0000) >> 16) / 255
        let g = CGFloat((v & 0x00FF00) >> 8) / 255
        let b = CGFloat(v & 0x0000FF) / 255
        self.init(red: r, green: g, blue: b, alpha: 1)
    }

    /// True for light colors (used to pick a contrasting shadow).
    nonisolated var isLight: Bool {
        var w: CGFloat = 0
        getWhite(&w, alpha: nil)
        return w > 0.55
    }
}

// MARK: - Shared control style

extension Image {
    /// Round translucent control used on top of the camera / editor.
    func cameraControlStyle() -> some View {
        self
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(Circle().fill(.black.opacity(0.45)))
    }
}

// MARK: - Toast

struct ToastView: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "checkmark.circle.fill")
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Capsule().fill(.black.opacity(0.75)))
            .transition(.move(edge: .top).combined(with: .opacity))
    }
}
