import Foundation
import UserNotifications

/// Daily local reminders. Each of the next two weeks gets its own notification so the text can name
/// that day's real hand. They are rescheduled whenever practice or settings change.
enum Reminders {
    private static let prefix = "mv-"

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func reschedule(_ state: AppState, now: Date = Date()) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
        guard state.settings.reminderEnabled else { return }
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        let profile = state.active
        let today = Schedule.calendarDay(now)
        let calendar = Calendar.current
        for offset in 0..<14 {
            let day = today + offset
            let hand = profile.hand(on: day)
            guard let first = hand.first else { continue }
            if offset == 0 && hand.allSatisfy({ $0.studied(on: day) }) { continue }
            let minutes = state.settings.reminderMinutes
            guard let base = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                  let fire = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: base),
                  fire > now else { continue }
            let content = UNMutableNotificationContent()
            content.title = "Time for your verses"
            content.body = hand.count == 1 ? "\(first.ref) is in today’s hand."
                : "\(hand.count) cards in today’s hand, starting with \(first.ref)."
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let request = UNNotificationRequest(identifier: prefix + String(day), content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
            try? await center.add(request)
        }
    }
}
