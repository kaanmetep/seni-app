import XCTest
@testable import SeniCore

final class SetupDiagnosisTests: XCTestCase {
    private let all: Set<LiveShare> = Set(LiveShare.allCases)

    private func codes(_ f: SetupFacts, _ shares: Set<LiveShare>? = nil) -> [SetupIssue.Code] {
        SetupDiagnosis.issues(f, shares: shares ?? all).map(\.code)
    }

    private var healthy: SetupFacts {
        var f = SetupFacts()
        f.notifications = .granted
        f.pushRegistered = true
        f.location = .always
        f.homeSet = true
        f.homeAccuracy = 30
        f.motion = .granted
        f.focusFilterSeenAt = Date()
        f.alarm = .granted
        f.homeWidget = true
        f.lockWidget = true
        return f
    }

    func testStepsFollowWhatWasPicked() {
        XCTAssertEqual(SetupDiagnosis.steps(for: [], alarmsSupported: true), [.notifications, .widget, .lockWidget])
        XCTAssertEqual(SetupDiagnosis.steps(for: [.battery], alarmsSupported: true), [.notifications, .widget, .lockWidget])
        XCTAssertEqual(SetupDiagnosis.steps(for: all, alarmsSupported: true),
                       [.notifications, .home, .always, .motion, .sleep, .alarm, .widget, .lockWidget])
        XCTAssertEqual(SetupDiagnosis.steps(for: [.sleep], alarmsSupported: false), [.notifications, .sleep, .widget, .lockWidget])
    }

    func testHealthyPhoneHasNoIssues() {
        XCTAssertEqual(codes(healthy), [])
        for step in SetupStep.allCases { XCTAssertTrue(SetupDiagnosis.isDone(step, healthy), "\(step)") }
    }

    func testNothingAskedYetIsNotAProblem() {
        // a fresh phone: only the unverified Focus filter (it can't be checked before the guide)
        XCTAssertEqual(codes(SetupFacts()), [.sleepFilterUnverified])
        XCTAssertEqual(codes(SetupFacts(), [.place, .moving]), [])
    }

    func testOnlyPickedSharesAreChecked() {
        var f = healthy
        f.motion = .denied
        f.location = .denied
        XCTAssertEqual(codes(f, [.battery]), [])
        XCTAssertEqual(codes(f, [.moving]), [.motionDenied])
    }

    func testLocationServicesOffHidesTheAppLevelProblems() {
        var f = healthy
        f.locationServicesOn = false
        f.location = .denied
        XCTAssertEqual(codes(f, [.place]), [.locationServicesOff])
    }

    func testWhileUsingIsDegradedAndImpreciseIsBlocking() {
        var f = healthy
        f.location = .whenInUse
        f.preciseLocation = false
        let issues = SetupDiagnosis.issues(f, shares: [.place])
        XCTAssertEqual(issues.map(\.code), [.impreciseLocation, .onlyWhileUsing])
        XCTAssertEqual(issues.first?.weight, .blocking)
        XCTAssertFalse(SetupDiagnosis.isDone(.home, f))
        XCTAssertTrue(SetupDiagnosis.isRelevant(.always, f))
    }

    func testHomeMissingAndInaccurate() {
        var f = healthy
        f.homeSet = false
        XCTAssertEqual(codes(f, [.place]), [.homeMissing])
        f.homeSet = true
        f.homeAccuracy = 400
        XCTAssertEqual(codes(f, [.place]), [.homeInaccurate])
    }

    func testFitnessTrackingOffIsItsOwnProblem() {
        var f = healthy
        f.motion = .restricted
        let issue = SetupDiagnosis.issues(f, shares: [.moving]).first
        XCTAssertEqual(issue?.code, .fitnessTrackingOff)
        XCTAssertEqual(issue?.fix, .explain)
    }

    func testPushFailureOnlyCountsWhenNotificationsAreOn() {
        var f = healthy
        f.pushRegistered = false
        XCTAssertEqual(codes(f, []), [.pushNotRegistered])
        f.notifications = .denied
        XCTAssertEqual(codes(f, []), [.notificationsOff])
    }

    func testWorstFirst() {
        var f = healthy
        f.lowPowerMode = true
        f.online = false
        f.location = .whenInUse
        f.motion = .denied
        let weights = SetupDiagnosis.issues(f, shares: all).map(\.weight)
        XCTAssertEqual(weights, weights.sorted(by: >))
        XCTAssertEqual(SetupDiagnosis.issues(f, shares: all).first?.code, .motionDenied)
    }

    func testAlwaysPageOnlyWhenItCanBeAsked() {
        var f = SetupFacts()
        XCTAssertFalse(SetupDiagnosis.isRelevant(.always, f))
        f.location = .always
        XCTAssertFalse(SetupDiagnosis.isRelevant(.always, f))
        f.location = .whenInUse
        XCTAssertTrue(SetupDiagnosis.isRelevant(.always, f))
        XCTAssertFalse(SetupDiagnosis.isRelevant(.alarm, SetupFacts()))
    }

    func testNewlyBrokenIgnoresKnownAndSoftIssues() {
        var f = healthy
        f.location = .denied
        f.lowPowerMode = true
        let now = SetupDiagnosis.issues(f, shares: all)
        XCTAssertEqual(SetupDiagnosis.newlyBroken(now, since: []).map(\.code), [.locationDenied])
        XCTAssertEqual(SetupDiagnosis.newlyBroken(now, since: [.locationDenied]), [])
    }

    func testWidgetIsAStepButNeverAnIssue() {
        var f = healthy
        f.homeWidget = false
        XCTAssertFalse(SetupDiagnosis.isDone(.widget, f))
        XCTAssertEqual(codes(f), [])
        f.homeWidget = true
        XCTAssertTrue(SetupDiagnosis.isDone(.widget, f))
    }

    func testLogKeepsTheLastLines() {
        let defaults = UserDefaults(suiteName: "setup-log-test")!
        defaults.removePersistentDomain(forName: "setup-log-test")
        let log = SetupLog(defaults: defaults)
        for i in 0..<(SetupLog.limit + 5) { log.add("line \(i)") }
        XCTAssertEqual(log.lines.count, SetupLog.limit)
        XCTAssertTrue(log.lines.last!.hasSuffix("line \(SetupLog.limit + 4)"))
    }
}
