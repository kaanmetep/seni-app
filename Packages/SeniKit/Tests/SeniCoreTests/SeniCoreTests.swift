import XCTest
@testable import SeniCore

final class SeniCoreTests: XCTestCase {
    func testAccusativeFollowsVowelHarmony() {
        XCTAssertEqual(TurkishSuffix.accusative("Ece"), "Ece'yi")
        XCTAssertEqual(TurkishSuffix.accusative("Kaan"), "Kaan'ı")
        XCTAssertEqual(TurkishSuffix.accusative("Umut"), "Umut'u")
        XCTAssertEqual(TurkishSuffix.accusative("Gül"), "Gül'ü")
        XCTAssertEqual(TurkishSuffix.accusative("Deniz"), "Deniz'i")
        XCTAssertEqual(TurkishSuffix.accusative("Burcu"), "Burcu'yu")
        XCTAssertEqual(TurkishSuffix.accusative(" İpek "), "İpek'i")
    }

    func testComitative() {
        XCTAssertEqual(TurkishSuffix.comitative("Ece"), "Ece'yle")
        XCTAssertEqual(TurkishSuffix.comitative("Kaan"), "Kaan'la")
        XCTAssertEqual(TurkishSuffix.comitative("Umut"), "Umut'la")
        XCTAssertEqual(TurkishSuffix.comitative("Deniz"), "Deniz'le")
        XCTAssertEqual(TurkishSuffix.comitative("Gül"), "Gül'le")
        XCTAssertEqual(TurkishSuffix.comitative("Burcu"), "Burcu'yla")
    }

    func testDayCount() {
        let cal = Calendar(identifier: .gregorian)
        let start = cal.date(from: DateComponents(year: 2025, month: 10, day: 14))!
        let end = cal.date(from: DateComponents(year: 2026, month: 11, day: 29))!
        XCTAssertEqual(DayCount.days(from: start, to: end, calendar: cal), 411)
        XCTAssertEqual(DayCount.days(from: end, to: start, calendar: cal), 0)
    }

    func testInviteCode() {
        let code = InviteCode.make()
        XCTAssertEqual(code.count, 8)
        XCTAssertFalse(code.contains { "01OIL".contains($0) })
        XCTAssertEqual(InviteCode.display("4F2QK8"), "4F2Q K8")
    }

    func testDraftDefaultsAndRoundTrip() throws {
        let draft = OnboardingDraft(kind: .love)
        XCTAssertEqual(draft.trackerIDs, TrackerCatalog.defaultSelection(for: .love))
        let data = try JSONEncoder().encode(draft)
        XCTAssertEqual(try JSONDecoder().decode(OnboardingDraft.self, from: data), draft)
    }

    func testCatalogHasUniqueIDsPerKind() {
        for kind in ConnectionKind.allCases {
            let ids = TrackerCatalog.suggestions(for: kind).map(\.id)
            XCTAssertEqual(ids.count, Set(ids).count, "\(kind)")
        }
    }

    func testGenitive() {
        XCTAssertEqual(TurkishSuffix.genitive("Elif"), "Elif'in")
        XCTAssertEqual(TurkishSuffix.genitive("Ece"), "Ece'nin")
        XCTAssertEqual(TurkishSuffix.genitive("Kaan"), "Kaan'ın")
        XCTAssertEqual(TurkishSuffix.genitive("Umut"), "Umut'un")
        XCTAssertEqual(TurkishSuffix.genitive("Gül"), "Gül'ün")
        XCTAssertEqual(TurkishSuffix.accusative("Ece"), "Ece'yi")
    }
}
