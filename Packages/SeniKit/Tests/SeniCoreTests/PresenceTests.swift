import XCTest
@testable import SeniCore

final class PresenceTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private func at(_ minutes: Double) -> Date { t0.addingTimeInterval(minutes * 60) }
    private func resolve(_ s: PresenceSignals, now minutes: Double, previous: PresenceStatus? = nil) -> PresenceStatus? {
        PresenceResolver.resolve(s, previous: previous, now: at(minutes))
    }

    func testNothingKnownIsNil() {
        XCTAssertNil(resolve(PresenceSignals(), now: 0))
        XCTAssertNil(resolve(PresenceSignals(battery: .init(level: 0.5, isCharging: false)), now: 0))
    }

    func testGeofenceMapsHomeAndOut() {
        XCTAssertEqual(resolve(.init(place: .init(isHome: true, at: at(0))), now: 1)?.state, .home)
        XCTAssertEqual(resolve(.init(place: .init(isHome: false, at: at(0))), now: 1)?.state, .out)
        XCTAssertEqual(resolve(.init(place: .init(isHome: false, at: at(0))), now: 1)?.source, .auto)
    }

    func testConfidentVehicleMotionIsOnTheWay() {
        let s = PresenceSignals(place: .init(isHome: false, at: at(0)), motion: .init(activity: .automotive, isConfident: true, at: at(5)))
        XCTAssertEqual(resolve(s, now: 6)?.state, .onTheWay)
        // Stale motion falls back to the geofence.
        XCTAssertEqual(resolve(s, now: 30)?.state, .out)
        // Low confidence doesn't count.
        var low = s; low.motion?.isConfident = false
        XCTAssertEqual(resolve(low, now: 6)?.state, .out)
    }

    func testWalkingIsOnTheWayOnlyRightAfterLeavingHome() {
        let s = PresenceSignals(place: .init(isHome: false, at: at(0)), motion: .init(activity: .walking, isConfident: true, at: at(5)))
        XCTAssertEqual(resolve(s, now: 6)?.state, .onTheWay)
        var later = s
        later.motion?.at = at(40)
        XCTAssertEqual(resolve(later, now: 41)?.state, .out)
        var atHome = s; atHome.place?.isHome = true
        XCTAssertEqual(resolve(atHome, now: 6)?.state, .home)
    }

    func testFocusSleepAndWork() {
        let home = PresenceSignals.Place(isHome: true, at: at(0))
        XCTAssertEqual(resolve(.init(place: home, focus: .init(mode: .sleep, at: at(10))), now: 11)?.state, .sleeping)
        XCTAssertEqual(resolve(.init(place: home, focus: .init(mode: .work, at: at(10))), now: 11)?.state, .working)
        XCTAssertEqual(resolve(.init(place: home, focus: .init(mode: .off, at: at(10))), now: 11)?.state, .home)
        // Work focus while driving: the trip is more useful to show.
        let drive = PresenceSignals(motion: .init(activity: .automotive, isConfident: true, at: at(5)), focus: .init(mode: .work, at: at(0)))
        XCTAssertEqual(resolve(drive, now: 6)?.state, .onTheWay)
    }

    func testSleepBeatsDrivingAndAwakeEndsSleep() {
        var s = PresenceSignals(
            place: .init(isHome: true, at: at(0)),
            motion: .init(activity: .automotive, isConfident: true, at: at(5)),
            focus: .init(mode: .sleep, at: at(0))
        )
        XCTAssertEqual(resolve(s, now: 6)?.state, .sleeping)
        s.awakeAt = at(7)
        XCTAssertEqual(resolve(s, now: 8)?.state, .onTheWay)
        // A new sleep focus after waking counts again.
        s.focus = .init(mode: .sleep, at: at(60))
        XCTAssertEqual(resolve(s, now: 61)?.state, .sleeping)
    }

    func testManualWinsUntilContradictedOrExpired() {
        var s = PresenceSignals(place: .init(isHome: false, at: at(0)), manual: .init(state: .home, at: at(10)))
        XCTAssertEqual(resolve(s, now: 11)?.state, .home)
        XCTAssertEqual(resolve(s, now: 11)?.source, .manual)
        // Expires after 4 h.
        XCTAssertEqual(resolve(s, now: 10 + 4 * 60 + 1)?.state, .out)
        // A newer geofence crossing wins.
        s.place = .init(isHome: false, at: at(20))
        XCTAssertEqual(resolve(s, now: 21)?.state, .out)
        // A newer focus change wins.
        s = PresenceSignals(focus: .init(mode: .sleep, at: at(20)), manual: .init(state: .out, at: at(10)))
        XCTAssertEqual(resolve(s, now: 21)?.state, .sleeping)
        // A newer confident car trip wins, but not over a manual "yolda".
        s = PresenceSignals(motion: .init(activity: .automotive, isConfident: true, at: at(20)), manual: .init(state: .home, at: at(10)))
        XCTAssertEqual(resolve(s, now: 21)?.state, .onTheWay)
        XCTAssertEqual(resolve(s, now: 21)?.source, .auto)
    }

    func testSinceIsKeptForTheSameState() {
        let s = PresenceSignals(place: .init(isHome: true, at: at(0)))
        let first = resolve(s, now: 1)
        let second = resolve(s, now: 30, previous: first)
        XCTAssertEqual(second?.since, at(1))
        XCTAssertEqual(second?.updatedAt, at(30))
        var out = s; out.place = .init(isHome: false, at: at(40))
        XCTAssertEqual(resolve(out, now: 41, previous: second)?.since, at(41))
    }

    func testBatteryAndAlarmPassThrough() {
        let s = PresenceSignals(place: .init(isHome: true, at: at(0)), battery: .init(level: 0.15, isCharging: false), nextAlarm: at(30))
        let status = resolve(s, now: 1)
        XCTAssertEqual(status?.batteryLevel, 0.15)
        XCTAssertEqual(status?.isBatteryLow, true)
        XCTAssertEqual(status?.nextAlarm, at(30))
        XCTAssertNil(resolve(s, now: 31)?.nextAlarm, "past alarms are dropped")
    }

    func testActivityFlagPriority() {
        typealias A = PresenceSignals.Activity
        XCTAssertEqual(A.from(stationary: true, walking: false, running: false, cycling: false, automotive: true), .automotive)
        XCTAssertEqual(A.from(stationary: false, walking: true, running: true, cycling: false, automotive: false), .running)
        XCTAssertEqual(A.from(stationary: true, walking: false, running: false, cycling: false, automotive: false), .stationary)
        XCTAssertEqual(A.from(stationary: false, walking: false, running: false, cycling: false, automotive: false), .unknown)
    }

    func testAlarmNextFireAndPhrase() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        // Monday 2026-11-30 22:00
        let now = cal.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 22))!
        let tomorrow7 = cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 7))!
        XCTAssertEqual(WakeAlarmTime.nextFire(hour: 7, minute: 0, after: now, calendar: cal), tomorrow7)
        let today23 = cal.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 23, minute: 30))!
        XCTAssertEqual(WakeAlarmTime.nextFire(hour: 23, minute: 30, after: now, calendar: cal), today23)
        // Weekdays only (Mon=2…Fri=6) from Friday night → Monday.
        let friday = cal.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 22))!
        let monday7 = cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 7))!
        XCTAssertEqual(WakeAlarmTime.nextFire(hour: 7, minute: 0, weekdays: [2, 3, 4, 5, 6], after: friday, calendar: cal), monday7)

        XCTAssertEqual(WakeAlarmTime.countdownPhrase(to: now.addingTimeInterval(7 * 60), now: now), "alarmına 7 dk var")
        XCTAssertEqual(WakeAlarmTime.countdownPhrase(to: now.addingTimeInterval(80 * 60), now: now), "alarmına 1 sa 20 dk var")
        XCTAssertEqual(WakeAlarmTime.countdownPhrase(to: now.addingTimeInterval(120 * 60), now: now), "alarmına 2 sa var")
        XCTAssertNil(WakeAlarmTime.countdownPhrase(to: now, now: now))
    }

    func testStoreRoundTrip() {
        let suite = "presence.test.\(UUID().uuidString)"
        let store = PresenceStore(suiteName: suite)
        XCTAssertEqual(store.loadSignals(), PresenceSignals())
        store.updateSignals { $0.manual = .init(state: .home, at: self.t0) }
        XCTAssertEqual(store.loadSignals().manual?.state, .home)
        store.save(HomePlace(latitude: 41, longitude: 29))
        XCTAssertEqual(store.loadHome()?.radius, 150)
        store.reset()
        XCTAssertNil(store.loadHome())
        UserDefaults().removePersistentDomain(forName: suite)
    }
}
