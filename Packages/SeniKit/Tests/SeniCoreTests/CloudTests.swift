import XCTest
@testable import SeniCloud
@testable import SeniCore

final class CloudTests: XCTestCase {
    /// A real `corner_snapshot()` response shape (dates as Postgres sends them).
    let json = """
    {"id":"6f0d5c64-6f0e-4b5c-9a43-6f3b7c8a1111","kind":"love","name":null,"since":"2025-01-01","reunion":"2026-12-24",
     "inviteCode":"Y46G7GGE","createdBy":"0b0b0b0b-0000-4000-8000-000000000001","premiumUntil":"2026-12-03T07:38:56.123456+00:00",
     "me":"0b0b0b0b-0000-4000-8000-000000000001","now":"2026-11-30T07:45:00.5+00:00",
     "members":[
       {"id":"0b0b0b0b-0000-4000-8000-000000000001","name":"Kaan","joinedAt":"2026-11-30T07:38:00+00:00",
        "status":{"state":"home","source":"manual","since":"2026-11-30T07:38:00+00:00","updatedAt":"2026-11-30T07:38:00+00:00","battery":null,"charging":null,"nextAlarm":null,"steps":null},"km":null},
       {"id":"0b0b0b0b-0000-4000-8000-000000000002","name":"Ece","joinedAt":"2026-11-30T07:40:00+00:00",
        "status":{"state":"onTheWay","source":"auto","since":"2026-11-30T07:42:00+00:00","updatedAt":"2026-11-30T07:42:00+00:00","battery":0.42,"charging":false,"nextAlarm":null,"steps":5320},"km":348.6}
     ],
     "trackers":[{"id":"poop","title":"Tuvalet ligi","style":"versus","isCustom":false,
                  "counts":{"0b0b0b0b-0000-4000-8000-000000000001":3,"0b0b0b0b-0000-4000-8000-000000000002":5}},
                 {"id":"distance","title":"Aranızda kaç km","style":"distance","isCustom":false,"counts":{}}],
     "lastNudge":{"from":"0b0b0b0b-0000-4000-8000-000000000002","kind":"miss","at":"2026-11-30T07:40:53.887383+00:00"}}
    """

    func testDecodesServerSnapshot() throws {
        let s = try CornerSnapshot.decoder().decode(CornerSnapshot.self, from: Data(json.utf8))
        XCTAssertEqual(s.kind, .love)
        XCTAssertEqual(s.members.count, 2)
        XCTAssertEqual(s.myself?.name, "Kaan")
        XCTAssertEqual(s.partner?.name, "Ece")
        XCTAssertEqual(s.partner?.km, 348.6)
        XCTAssertEqual(s.partner?.status?.presence, .onTheWay)
        XCTAssertEqual(s.partner?.status?.battery, 0.42)
        XCTAssertEqual(s.partner?.status?.steps, 5320)
        XCTAssertEqual(s.trackers.first?.count(for: s.me), 3)
        XCTAssertEqual(s.trackers.first?.count(for: s.partner!.id), 5)
        XCTAssertEqual(s.lastNudge?.kind, "miss")
        XCTAssertFalse(s.isWaitingForOthers)
        XCTAssertTrue(s.isFull)
        XCTAssertNotNil(s.premiumUntil)
    }

    func testRoundTripsThroughTheWidgetCache() throws {
        let s = try CornerSnapshot.decoder().decode(CornerSnapshot.self, from: Data(json.utf8))
        let data = try CornerSnapshot.encoder().encode(s)
        let back = try CornerSnapshot.decoder().decode(CornerSnapshot.self, from: data)
        XCTAssertEqual(back.members.map(\.name), s.members.map(\.name))
        XCTAssertEqual(back.trackers, s.trackers)
        XCTAssertEqual(back.since.timeIntervalSince1970, s.since.timeIntervalSince1970, accuracy: 1)
    }

    func testPremium() throws {
        var s = try CornerSnapshot.decoder().decode(CornerSnapshot.self, from: Data(json.utf8))
        XCTAssertTrue(s.isPremium(at: CornerSnapshot.parseDate("2026-12-01T00:00:00Z")!))
        XCTAssertFalse(s.isPremium(at: CornerSnapshot.parseDate("2026-12-04T00:00:00Z")!))
        s.premiumUntil = nil
        XCTAssertFalse(s.isPremium())
    }

    func testDateParsing() {
        XCTAssertNotNil(CornerSnapshot.parseDate("2025-01-01"))
        XCTAssertNotNil(CornerSnapshot.parseDate("2026-11-30T07:40:53.887383+00:00"))
        XCTAssertNotNil(CornerSnapshot.parseDate("2026-11-30T07:40:53Z"))
        XCTAssertNil(CornerSnapshot.parseDate("yesterday"))
        XCTAssertEqual(CornerSnapshot.dayString(CornerSnapshot.parseDate("2025-03-09")!), "2025-03-09")
    }

    func testWaitingCorner() throws {
        var s = try CornerSnapshot.decoder().decode(CornerSnapshot.self, from: Data(json.utf8))
        s.members.removeLast()
        XCTAssertTrue(s.isWaitingForOthers)
        XCTAssertNil(s.partner)
        s.kind = .crew
        XCTAssertEqual(s.capacity, 6)
        XCTAssertFalse(s.isFull)
    }

    func testErrorMessagesAreHuman() {
        for code in ["invite_not_found", "corner_full", "already_in_corner", "name_required", "anything_else"] {
            XCTAssertFalse(CloudError.server(code).message.isEmpty)
        }
        XCTAssertEqual(SeniCloud.errorCode(Data(#"{"message":"corner_full"}"#.utf8)), "corner_full")
        XCTAssertEqual(SeniCloud.errorCode(Data(#"{"error_code":"bad_jwt","msg":"x"}"#.utf8)), "bad_jwt")
        XCTAssertNil(SeniCloud.errorCode(Data("oops".utf8)))
    }

    func testCatalogMatchesBackendStyles() {
        let allowed: Set<String> = ["daysSince", "daysUntil", "versus", "distance", "steps"]
        for kind in ConnectionKind.allCases {
            for t in TrackerCatalog.suggestions(for: kind) {
                XCTAssertTrue(allowed.contains(t.style.rawValue), t.id)
                XCTAssertLessThanOrEqual(t.title.count, 60)
            }
            XCTAssertEqual(TrackerCatalog.defaultSelection(for: kind).count, 1)
        }
    }
}
