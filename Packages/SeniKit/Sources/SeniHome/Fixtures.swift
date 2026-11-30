#if os(iOS) && DEBUG
import Foundation
import SeniCloud
import SeniCore

/// Local snapshots for screenshots and edge cases (`-seniFixture <name>`), no network:
///   pair · waiting · crew3 · crew6 · crewWaiting · long · empty · reunionToday · noLocation · bff
enum Fixtures {
    static func snapshot(_ name: String) -> CornerSnapshot? {
        let now = Date()
        let me = UUID()
        func ago(_ minutes: Double) -> Date { now.addingTimeInterval(-minutes * 60) }
        func member(_ name: String, _ state: String?, _ minutes: Double = 25, auto: Bool = true, km: Double? = nil,
                    battery: Double? = nil, steps: Int? = nil, alarm: Date? = nil, id: UUID = UUID()) -> CornerSnapshot.Member {
            .init(id: id, name: name, joinedAt: ago(60 * 24 * 30),
                  status: state.map { .init(state: $0, source: auto ? "auto" : "manual", since: ago(minutes), updatedAt: ago(1),
                                            battery: battery, nextAlarm: alarm, steps: steps) },
                  km: km)
        }
        func trackers(_ kind: ConnectionKind, _ ids: [String], counts: [String: [UUID: Int]] = [:]) -> [CornerSnapshot.TrackerState] {
            TrackerCatalog.suggestions(for: kind).filter { ids.contains($0.id) }.map { t in
                .init(id: t.id, title: t.title, style: t.style, isCustom: t.isCustom,
                      counts: (counts[t.id] ?? [:]).reduce(into: [:]) { $0[$1.key.uuidString.lowercased()] = $1.value })
            }
        }
        func corner(_ kind: ConnectionKind, name: String? = nil, members: [CornerSnapshot.Member], trackers: [CornerSnapshot.TrackerState],
                    reunion: Date? = nil, sinceDays: Double = 411, nudge: CornerSnapshot.Nudge? = nil) -> CornerSnapshot {
            CornerSnapshot(id: UUID(), kind: kind, name: name, since: now.addingTimeInterval(-sinceDays * 86400), reunion: reunion,
                           inviteCode: "KXR7M2QP", createdBy: me, premiumUntil: now.addingTimeInterval(3 * 86400), me: me, now: now,
                           members: members, trackers: trackers, lastNudge: nudge)
        }
        let ece = UUID()
        let all = ["together", "reunion", "poop", "distance", "steps"]

        switch name {
        case "pair":
            return corner(.love, members: [member("Kaan", "home", 40, steps: 6240, id: me),
                                           member("Ece", "onTheWay", 12, km: 348, battery: 0.16, steps: 8102, id: ece)],
                          trackers: trackers(.love, all, counts: ["poop": [me: 3, ece: 5]]),
                          reunion: now.addingTimeInterval(12 * 86400),
                          nudge: .init(from: ece, kind: "miss", at: ago(5)))
        case "noLocation":
            return corner(.love, members: [member("Kaan", "out", 40, id: me), member("Ece", "sleeping", 300, auto: false,
                                                                                        alarm: now.addingTimeInterval(7 * 60), id: ece)],
                          trackers: trackers(.love, all, counts: ["poop": [me: 4, ece: 4]]))
        case "reunionToday":
            return corner(.love, members: [member("Kaan", "onTheWay", 8, id: me), member("Ece", "home", 90, km: 2.4, id: ece)],
                          trackers: trackers(.love, ["together", "reunion", "poop"], counts: ["poop": [me: 9, ece: 2]]),
                          reunion: now, sinceDays: 1180, nudge: .init(from: ece, kind: "beat", at: ago(1)))
        case "waiting":
            return corner(.love, members: [member("Kaan", "home", 3, auto: false, id: me)],
                          trackers: trackers(.love, ["together", "reunion", "poop"]), sinceDays: 411)
        case "long":
            return corner(.love, members: [member("Muhammed Emirhan", "working", 130, id: me),
                                           member("Anastasia Konstantinidou", "studying", 64, auto: false, km: 2310, id: ece)],
                          trackers: [.init(id: "custom-1", title: "Kim bulaşıkları yıkamadan yattı", style: .versus, isCustom: true,
                                           counts: [me.uuidString.lowercased(): 128, ece.uuidString.lowercased(): 1043])]
                            + trackers(.love, ["together", "steps"]),
                          sinceDays: 4100)
        case "empty":
            return corner(.love, members: [member("Kaan", nil, id: me), member("Ece", nil, id: ece)], trackers: [], sinceDays: 0)
        case "bff":
            return corner(.bff, members: [member("Kaan", "coffee", 20, auto: false, id: me), member("Zeynep", "studying", 45, auto: false, id: ece)],
                          trackers: trackers(.bff, ["friends-since", "meetup", "late", "coffee"], counts: ["late": [me: 7, ece: 2], "coffee": [me: 12, ece: 12]]),
                          reunion: now.addingTimeInterval(3 * 86400), sinceDays: 2400,
                          nudge: .init(from: ece, kind: "poke", at: ago(30)))
        case "crew3", "crew6", "crewWaiting":
            let count = name == "crew6" ? 5 : (name == "crew3" ? 2 : 0)
            let people = [("Ece", "home"), ("Mert", "onTheWay"), ("Deniz", "out"), ("Selin", "sleeping"), ("Arda", "working")]
            let others = people.prefix(count).enumerated().map { i, p in member(p.0, p.1, Double(10 + i * 37), auto: i % 2 == 0) }
            let mert = others.dropFirst().first?.id ?? ece
            return corner(.crew, name: "Kuzenler", members: [member("Kaan", "coffee", 15, auto: false, id: me)] + others,
                          trackers: trackers(.crew, ["crew-since", "meetup", "late", "bill"], counts: ["late": [me: 2, mert: 6], "bill": [me: 4]]),
                          reunion: now.addingTimeInterval(5 * 86400), sinceDays: 2900,
                          nudge: others.isEmpty ? nil : .init(from: mert, kind: "call", at: ago(14)))
        default:
            return nil
        }
    }
}
#endif
