import Foundation

/// Calendar days are whole days since 1970-01-01 in the user's local calendar, matching schedule.mjs in the web app.
enum Schedule {
    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    static func calendarDay(_ date: Date = Date()) -> Int {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        let midnight = utc.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day))!
        return Int(midnight.timeIntervalSince1970 / 86_400)
    }

    static func date(_ day: Int) -> Date { Date(timeIntervalSince1970: Double(day) * 86_400) }

    enum Phase: String { case daily = "Daily", weekly = "Weekly", monthly = "Monthly" }

    /// Daily on days 0–6, weekly on days 7, 14, 21, 28, then monthly on the original day of the month.
    static func phase(start: Int, today: Int) -> Phase? {
        let age = today - start
        if age < 0 { return nil }
        if age < 7 { return .daily }
        if age <= 28 { return age % 7 == 0 ? .weekly : nil }
        if age <= 35 { return nil }
        let now = utc.dateComponents([.year, .month, .day], from: date(today))
        let anchor = utc.component(.day, from: date(start))
        let last = utc.range(of: .day, in: .month, for: date(today))!.count
        return now.day == min(anchor, last) ? .monthly : nil
    }

    static func format(_ day: Int, style: Date.FormatStyle = .dateTime.month(.abbreviated).day().year()) -> String {
        var style = style
        style.timeZone = TimeZone(secondsFromGMT: 0)!
        return date(day).formatted(style)
    }

    /// 0 = Sunday.
    static func weekday(_ day: Int) -> Int { utc.component(.weekday, from: date(day)) - 1 }
    static func dayOfMonth(_ day: Int) -> Int { utc.component(.day, from: date(day)) }
    /// "2026-01" style key for grouping by month.
    static func monthKey(_ day: Int) -> String {
        let c = utc.dateComponents([.year, .month], from: date(day))
        return String(format: "%04d-%02d", c.year!, c.month!)
    }
    static func monthShort(_ day: Int) -> String { format(day, style: .dateTime.month(.abbreviated)) }
    static func monthLong(_ day: Int) -> String { format(day, style: .dateTime.month(.wide).year()) }

    static func monday(of day: Int) -> Int {
        let weekday = utc.component(.weekday, from: date(day)) // 1 = Sunday
        return day - (weekday + 5) % 7
    }
}
