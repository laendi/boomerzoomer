import SwiftUI

// MARK: - FilterType

nonisolated enum FilterType: String, CaseIterable, Identifiable, Codable {
    case none        = "Kein Filter"
    // Winter 2026 (1.5)
    case foggy       = "Beschlagen"
    case snow        = "Schneegestöber"
    case mulledWine  = "Glühwein"
    case powderSnow  = "Pulverschnee"
    case finger      = "Finger drauf"
    case caseFlap    = "Handyhülle"
    case partialLens = "Linse halb"
    case thumbSmear  = "Daumenfleck"
    case sepia       = "Sepia Senior"
    case warm        = "Schlager Warm"
    case cool        = "Kellerkalt"
    case faded       = "Fax Grau"
    case sunny       = "Sonnenbank"
    case mint        = "Minzbonbon"

    var id: String { rawValue }

    // NOTE: rawValue stays German — it is the stable Codable/persistence key
    // for already-saved gallery photos. The displayed name comes from
    // `displayName(_:)` so the UI can be localized without breaking old data.

    /// Localized display name ("de" / "en").
    func displayName(_ code: String) -> String {
        let de = code == "de"
        switch self {
        case .none:        return de ? "Kein Filter" : "No filter"
        case .foggy:       return de ? "Beschlagen" : "Fogged Up"
        case .snow:        return de ? "Schneegestöber" : "Snow Flurry"
        case .mulledWine:  return de ? "Glühwein" : "Mulled Wine"
        case .powderSnow:  return de ? "Pulverschnee" : "Powder Day"
        case .finger:      return de ? "Opas Finger" : "Grandpa's Finger"
        case .caseFlap:    return de ? "Hülle im Weg" : "Case in the Way"
        case .partialLens: return de ? "Halb verdeckt" : "Half Covered"
        case .thumbSmear:  return de ? "Wurstfinger" : "Greasy Thumb"
        case .sepia:       return de ? "Sepia Senior" : "Sepia Senior"
        case .warm:        return de ? "Schlagersonne" : "Schlager Glow"
        case .cool:        return de ? "Kellerkalt" : "Ice Cold"
        case .faded:       return de ? "Fax-Grau" : "Faxed Gray"
        case .sunny:       return de ? "Sonnenbank" : "Tanning Bed"
        case .mint:        return de ? "Minzbonbon" : "Mint Candy"
        }
    }

    var previewEmoji: String {
        switch self {
        case .none:        return "✕"
        case .foggy:       return "👓"
        case .snow:        return "❄️"
        case .mulledWine:  return "🍷"
        case .powderSnow:  return "⛷️"
        case .finger:      return "👆"
        case .caseFlap:    return "📱"
        case .partialLens: return "🌑"
        case .thumbSmear:  return "👍"
        case .sepia:       return "🟤"
        case .warm:        return "🟠"
        case .cool:        return "🔵"
        case .faded:       return "🩶"
        case .sunny:       return "☀️"
        case .mint:        return "🟢"
        }
    }

    /// Filters that simulate classic beginner mistakes (drawn as overlays).
    var isMistake: Bool {
        switch self {
        case .finger, .caseFlap, .partialLens, .thumbSmear,
             .foggy, .snow: return true
        default: return false
        }
    }

    /// Filters that change the colors of the image (Core Image).
    var isColor: Bool { self != .none && !isMistake }

    /// Gradient colors for the picker chips.
    var chipGradient: [Color] {
        switch self {
        case .none:        return [Color(white: 0.30), Color(white: 0.16)]
        case .foggy:       return [Color(red: 0.92, green: 0.94, blue: 0.96),
                                   Color(red: 0.62, green: 0.68, blue: 0.74)]
        case .snow:        return [Color(red: 0.80, green: 0.90, blue: 1.00),
                                   Color(red: 0.32, green: 0.46, blue: 0.68)]
        case .mulledWine:  return [Color(red: 0.86, green: 0.30, blue: 0.30),
                                   Color(red: 0.42, green: 0.06, blue: 0.14)]
        case .powderSnow:  return [Color(red: 1.00, green: 1.00, blue: 1.00),
                                   Color(red: 0.66, green: 0.80, blue: 0.95)]
        case .finger:      return [Color(red: 0.95, green: 0.76, blue: 0.62),
                                   Color(red: 0.74, green: 0.51, blue: 0.40)]
        case .caseFlap:    return [Color(white: 0.38), Color(white: 0.10)]
        case .partialLens: return [Color(white: 0.32), .black]
        case .thumbSmear:  return [Color(red: 0.92, green: 0.88, blue: 0.82),
                                   Color(red: 0.62, green: 0.57, blue: 0.51)]
        case .sepia:       return [Color(red: 0.74, green: 0.57, blue: 0.36),
                                   Color(red: 0.45, green: 0.32, blue: 0.18)]
        case .warm:        return [Color(red: 1.00, green: 0.62, blue: 0.26),
                                   Color(red: 0.80, green: 0.30, blue: 0.10)]
        case .cool:        return [Color(red: 0.42, green: 0.66, blue: 0.95),
                                   Color(red: 0.14, green: 0.28, blue: 0.58)]
        case .faded:       return [Color(white: 0.78), Color(white: 0.48)]
        case .sunny:       return [Color(red: 1.00, green: 0.86, blue: 0.42),
                                   Color(red: 0.95, green: 0.58, blue: 0.20)]
        case .mint:        return [Color(red: 0.56, green: 0.90, blue: 0.71),
                                   Color(red: 0.18, green: 0.58, blue: 0.43)]
        }
    }

    func next() -> FilterType {
        let all = Self.allCases
        let idx = all.firstIndex(of: self) ?? 0
        return all[(idx + 1) % all.count]
    }

    func previous() -> FilterType {
        let all = Self.allCases
        let idx = all.firstIndex(of: self) ?? 0
        return all[(idx + all.count - 1) % all.count]
    }

    static func random() -> FilterType {
        allCases.filter { $0 != .none }.randomElement() ?? .finger
    }
}
