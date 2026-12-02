import Foundation
import UIKit

// MARK: - Season
// Date window for the winter edition: festive quotes and the winter app icon.
// Runs from 1 December up to and including 4 January, and is hidden again
// from 5 January on — every year, without a new release.

nonisolated enum Season {

    static func isWinterEdition(_ date: Date = .now,
                                calendar: Calendar = .current) -> Bool {
        let c = calendar.dateComponents([.month, .day], from: date)
        guard let month = c.month, let day = c.day else { return false }
        return month == 12 || (month == 1 && day < 5)
    }
}

// MARK: - SeasonalIcon
// Switches to the winter app icon during the winter edition and back to the
// regular icon afterwards. iOS confirms each switch with a short system
// notice, so we only call it when the icon actually needs to change.

@MainActor
enum SeasonalIcon {
    static let winterIconName = "AppIcon-Winter"

    static func applyIfNeeded(on date: Date = .now) {
        let app = UIApplication.shared
        guard app.supportsAlternateIcons else { return }
        let wanted: String? = Season.isWinterEdition(date) ? winterIconName : nil
        guard app.alternateIconName != wanted else { return }
        app.setAlternateIconName(wanted) { error in
            if let error { print("SeasonalIcon: \(error.localizedDescription)") }
        }
    }
}
