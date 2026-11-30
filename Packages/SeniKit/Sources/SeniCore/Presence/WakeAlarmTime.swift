import Foundation

/// Pure helpers for seni's own wake-up alarms (AlarmKit, iOS 26+).
public enum WakeAlarmTime {
    /// Next time an alarm at `hour:minute` fires after `now`. `weekdays` uses Calendar numbering
    /// (1 = Sunday … 7 = Saturday); empty = one-off (today if still ahead, else tomorrow).
    public static func nextFire(
        hour: Int,
        minute: Int,
        weekdays: Set<Int> = [],
        after now: Date,
        calendar: Calendar = .current
    ) -> Date? {
        let time = DateComponents(hour: hour, minute: minute, second: 0)
        guard !weekdays.isEmpty else {
            return calendar.nextDate(after: now, matching: time, matchingPolicy: .nextTime)
        }
        return weekdays.compactMap { day -> Date? in
            var c = time
            c.weekday = day
            return calendar.nextDate(after: now, matching: c, matchingPolicy: .nextTime)
        }.min()
    }

    /// "alarmına 7 dk var", "alarmına 1 sa 20 dk var". nil once the alarm is due.
    public static func countdownPhrase(to alarm: Date, now: Date) -> String? {
        let minutes = Int((alarm.timeIntervalSince(now) / 60).rounded(.up))
        guard minutes > 0 else { return nil }
        if minutes < 60 { return "alarmına \(minutes) dk var" }
        let h = minutes / 60, m = minutes % 60
        return m == 0 ? "alarmına \(h) sa var" : "alarmına \(h) sa \(m) dk var"
    }
}
