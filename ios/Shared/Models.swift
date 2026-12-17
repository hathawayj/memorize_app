import Foundation

enum Stock: String {
    case ivory, cream, honey, amber
    /// Paper deepens with recorded study days.
    init(studyDays: Int) {
        switch studyDays {
        case 12...: self = .amber
        case 7...: self = .honey
        case 1...: self = .cream
        default: self = .ivory
        }
    }
}

struct Card: Codable, Identifiable, Hashable {
    var id: String
    var ref: String
    var bookName: String
    var chapter: Int
    var number: Int
    var edition: String
    var text: String
    var start: Int
    var studies: [Int] = []
    /// Keyed by the study day, as a string. Values are "Got it" or "Needs work".
    var ratings: [String: String] = [:]
    /// "Needs work" brings a card back the next day without touching its schedule.
    var retry: Int?

    var stock: Stock { Stock(studyDays: studies.count) }
    func isDue(on day: Int) -> Bool { Schedule.phase(start: start, today: day) != nil || retry == day }
    func studied(on day: Int) -> Bool { studies.contains(day) }
    var lastRating: String? { ratings.keys.compactMap { Int($0) }.max().flatMap { ratings[String($0)] } }
}

struct Profile: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var cards: [Card] = []
    var handIndex = 0
    var handDay = 0

    func hand(on day: Int) -> [Card] { cards.filter { $0.isDue(on: day) } }
    func reviewedCount(on day: Int) -> Int { hand(on: day).filter { $0.studied(on: day) }.count }

    /// The card to show on a widget or on opening the Hand: the saved position, kept in range.
    func currentCard(on day: Int) -> Card? {
        let due = hand(on: day)
        guard !due.isEmpty else { return nil }
        let index = handDay == day ? min(max(handIndex, 0), due.count - 1) : 0
        return due[index]
    }

    func nextHandDay(after day: Int) -> Int? {
        (day + 1...day + 400).first { d in cards.contains { $0.isDue(on: d) } }
    }
}

struct AppSettings: Codable, Hashable {
    enum Appearance: String, Codable, CaseIterable { case system, light, dark }
    var appearance: Appearance = .system
}

struct AppState: Codable {
    var profiles: [Profile]
    var activeID: UUID
    var settings = AppSettings()

    static func fresh() -> AppState {
        let me = Profile(name: "My profile")
        return AppState(profiles: [me], activeID: me.id)
    }

    var active: Profile {
        get { profiles.first { $0.id == activeID } ?? profiles[0] }
        set { if let i = profiles.firstIndex(where: { $0.id == newValue.id }) { profiles[i] = newValue } }
    }
}
