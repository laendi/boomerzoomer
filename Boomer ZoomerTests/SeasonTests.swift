import Testing
import Foundation
@testable import Boomer_Zoomer

struct SeasonTests {
    private func date(_ s: String) -> Date {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.date(from: s)!
    }

    @Test(arguments: [("2026-11-30", false), ("2026-12-01", true), ("2026-12-24", true),
                      ("2027-01-01", true), ("2027-01-04", true), ("2027-01-05", false),
                      ("2027-06-15", false)])
    func winterWindow(day: String, expected: Bool) {
        #expect(Season.isWinterEdition(date(day)) == expected)
    }

    @Test func festiveStyleOnlyInSeason() {
        #expect(QuoteStyle.available(on: date("2026-12-24")).contains(.festive))
        #expect(!QuoteStyle.available(on: date("2027-01-05")).contains(.festive))
        #expect(QuoteStyle.festive.resolved(on: date("2027-01-05")) == .mixed)
        #expect(QuoteStyle.festive.resolved(on: date("2026-12-24")) == .festive)
    }

    @Test func festivePoolsAreFilled() {
        for code in ["de", "en"] {
            let pool = QuoteStore.stylePool(.festive, code: code)
            #expect(pool.count >= 20)
            #expect(Set(pool).count == pool.count)
        }
    }
}
