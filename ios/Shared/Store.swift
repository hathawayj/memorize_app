import Foundation
import WidgetKit

/// One JSON file in the shared App Group container. The app and the widgets both read and write it.
enum Persistence {
    #if DEBUG
    /// Builds from Xcode keep their own data, apart from the TestFlight app's.
    static let groupID = "group.io.hathawayj.memoryverse.dev"
    #else
    static let groupID = "group.io.hathawayj.memoryverse"
    #endif

    static var url: URL {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("memoryverse-state.json")
    }

    static func load() -> AppState {
        guard let data = try? Data(contentsOf: url),
              let state = try? JSONDecoder().decode(AppState.self, from: data),
              !state.profiles.isEmpty else { return .fresh() }
        return state
    }

    static func save(_ state: AppState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: url, options: .atomic)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Read-modify-write, used by widget intents that run outside the app.
    static func update(_ change: (inout AppState) -> Void) {
        var state = load()
        change(&state)
        save(state)
    }
}

extension AppState {
    /// Counts today's review for a card and moves the hand on. Shared by the app and the widget button.
    mutating func countReview(cardID: String, day: Int, advance: Bool) {
        var profile = active
        if let i = profile.cards.firstIndex(where: { $0.id == cardID }), !profile.cards[i].studied(on: day) {
            profile.cards[i].studies.append(day)
        }
        if advance {
            let due = profile.hand(on: day)
            let current = profile.handDay == day ? profile.handIndex : 0
            profile.handIndex = due.isEmpty ? 0 : (current + 1) % due.count
        }
        profile.handDay = day
        active = profile
    }
}
