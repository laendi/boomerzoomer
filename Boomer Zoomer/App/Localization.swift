import SwiftUI

// MARK: - AppLanguage

enum AppLanguage: String, CaseIterable, Identifiable {
    case system, de, en
    var id: String { rawValue }

    func displayName(_ code: String) -> String {
        switch self {
        case .system: return code == "de" ? "System" : "System"
        case .de:     return "Deutsch"
        case .en:     return "English"
        }
    }
}

// MARK: - Settings
// App-wide settings (currently just language). Persisted to UserDefaults.
// Injected into the environment so the whole UI re-renders on change.

@Observable
@MainActor
final class Settings {
    var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: "appLanguage")
        }
    }

    init() {
        let raw = UserDefaults.standard.string(forKey: "appLanguage") ?? "system"
        self.language = AppLanguage(rawValue: raw) ?? .system
    }

    /// Resolved language code, "de" or "en".
    var code: String {
        switch language {
        case .de: return "de"
        case .en: return "en"
        case .system:
            let pref = Locale.preferredLanguages.first ?? "en"
            return pref.lowercased().hasPrefix("de") ? "de" : "en"
        }
    }

    /// Localized string for a key.
    func t(_ key: Loc) -> String { key.value(code) }
}

// MARK: - Loc
// All user-facing strings. Each case returns (de, en).

enum Loc {
    case tabCamera, tabGallery
    case onbTagline, onbFeature1, onbFeature2, onbFeature3, onbFeature4
    case onbStart, onbContinueAnyway, onbAllowInSettings
    case noCameraAccess, openSettings
    case modePhoto, modeVideo
    case filterLabel, quoteLabel, quoteNewLabel, textLabel
    case share, shareStatus, saved
    case yourText, quotePlaceholder, textPlaceholder
    case font, color, cancel, done
    case titleQuote, titleManual
    case galleryTitle, galleryEmptyTitle, galleryEmptySubtitle, all
    case deletePhoto, deleteVideo, delete, edit, toPhotos
    case savedToPhotos, noPhotoAccess
    case settings, language, recordingTooLong
    case quoteStyleHeader, randomize
    case slideshow, slideshowPlay, slideshowPause, slideshowPrevious, slideshowNext

    func value(_ code: String) -> String {
        let de = code == "de"
        switch self {
        case .tabCamera:          return de ? "Kamera" : "Camera"
        case .tabGallery:         return de ? "Fotos" : "Photos"
        case .onbTagline:         return de ? "Maximaler Zoom.\nMinimale Ahnung.\n100% Spass."
                                            : "Maximum zoom.\nZero clue.\n100% fun."
        case .onbFeature1:        return de ? "Automatisch auf Maximum reinzoomen"
                                            : "Zooms in to the max automatically"
        case .onbFeature2:        return de ? "Boomer-Filter: Finger, Linse, Daumen…"
                                            : "Boomer filters: finger, lens, thumb…"
        case .onbFeature3:        return de ? "Klassische Kalendersprüche als Overlay"
                                            : "Classic calendar wisdom on top"
        case .onbFeature4:        return de ? "Direkt teilen – auch im Status-Format"
                                            : "Share straight away – status format too"
        case .onbStart:           return de ? "Los geht's!" : "Let's go!"
        case .onbContinueAnyway:  return de ? "Trotzdem loslegen" : "Continue anyway"
        case .onbAllowInSettings: return de ? "Kamerazugriff in den Einstellungen erlauben"
                                            : "Allow camera access in Settings"
        case .noCameraAccess:     return de ? "Kein Kamerazugriff" : "No camera access"
        case .openSettings:       return de ? "Einstellungen öffnen" : "Open Settings"
        case .modePhoto:          return de ? "Foto" : "Photo"
        case .modeVideo:          return de ? "Video" : "Video"
        case .filterLabel:        return de ? "Filter" : "Filter"
        case .quoteLabel:         return de ? "Spruch" : "Quote"
        case .quoteNewLabel:      return de ? "Neuer Spruch" : "New quote"
        case .textLabel:          return de ? "Text" : "Text"
        case .share:              return de ? "Teilen…" : "Share…"
        case .shareStatus:        return de ? "Als Status-Format (9:16)" : "As status format (9:16)"
        case .saved:              return de ? "Gespeichert!" : "Saved!"
        case .yourText:           return de ? "Dein Text" : "Your text"
        case .quotePlaceholder:   return de ? "Dein Kalenderspruch" : "Your calendar quote"
        case .textPlaceholder:    return de ? "z. B. Grüsse vom Balkon!" : "e.g. Hello from the balcony!"
        case .font:               return de ? "Schriftart" : "Font"
        case .color:              return de ? "Farbe" : "Color"
        case .cancel:             return de ? "Abbrechen" : "Cancel"
        case .done:               return de ? "Fertig" : "Done"
        case .titleQuote:         return de ? "Spruch" : "Quote"
        case .titleManual:        return de ? "Eigener Text" : "Custom text"
        case .galleryTitle:       return de ? "Fotos" : "Photos"
        case .galleryEmptyTitle:  return de ? "Noch keine Fotos" : "No photos yet"
        case .galleryEmptySubtitle: return de ? "Mach dein erstes maximal\nreingezoomtes Meisterwerk!"
                                              : "Make your first fully\nzoomed-in masterpiece!"
        case .all:                return de ? "Alle" : "All"
        case .deletePhoto:        return de ? "Foto löschen?" : "Delete photo?"
        case .deleteVideo:        return de ? "Video löschen?" : "Delete video?"
        case .delete:             return de ? "Löschen" : "Delete"
        case .edit:               return de ? "Bearbeiten" : "Edit"
        case .toPhotos:           return de ? "In Fotos" : "To Photos"
        case .savedToPhotos:      return de ? "In Fotos gesichert" : "Saved to Photos"
        case .noPhotoAccess:      return de ? "Kein Zugriff auf Fotos" : "No access to Photos"
        case .settings:           return de ? "Einstellungen" : "Settings"
        case .language:           return de ? "Sprache" : "Language"
        case .recordingTooLong:   return de ? "Maximal 10 Sekunden" : "Max 10 seconds"
        case .quoteStyleHeader:   return de ? "Spruch-Stil" : "Quote style"
        case .randomize:          return de ? "Zufällig" : "Shuffle"
        case .slideshow:          return de ? "Dia-Abend" : "Slide show"
        case .slideshowPlay:      return de ? "Abspielen" : "Play"
        case .slideshowPause:     return de ? "Pause" : "Pause"
        case .slideshowPrevious:  return de ? "Vorheriges Bild" : "Previous picture"
        case .slideshowNext:      return de ? "Nächstes Bild" : "Next picture"
        }
    }
}
