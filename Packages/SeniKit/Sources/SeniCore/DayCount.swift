import Foundation

public enum DayCount {
    /// Whole calendar days from `start` to `end` (today counts as 0 on the first day).
    public static func days(from start: Date, to end: Date = .now, calendar: Calendar = .current) -> Int {
        let a = calendar.startOfDay(for: start)
        let b = calendar.startOfDay(for: end)
        return max(0, calendar.dateComponents([.day], from: a, to: b).day ?? 0)
    }
}
