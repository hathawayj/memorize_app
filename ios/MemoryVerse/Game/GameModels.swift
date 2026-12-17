import Foundation

/// How much help a person gets. Set per person, never per game.
enum ReadingLevel: String, Codable, CaseIterable, Identifiable {
    case reader, learning, listener
    var id: String { rawValue }
    var title: String { switch self { case .reader: "Reader"; case .learning: "Learning"; case .listener: "Listener" } }
    var about: String {
        switch self {
        case .reader: "Reads fluently. Types answers."
        case .learning: "Reads with effort. Larger text, tap to choose, read-aloud."
        case .listener: "Doesn't read yet. Hears the verse, big buttons, a grown-up helps."
        }
    }
    /// The most a quick answer can add. Accuracy always counts most.
    var speedCap: Int { switch self { case .reader: 2; case .learning: 1; case .listener: 0 } }
    var choiceCount: Int { switch self { case .reader: 4; case .learning: 3; case .listener: 2 } }
    var textScale: Double { switch self { case .reader: 1; case .learning: 1.2; case .listener: 1.35 } }

    static func saved(for profile: UUID) -> ReadingLevel {
        ReadingLevel(rawValue: UserDefaults.standard.string(forKey: "mv.level.\(profile.uuidString)") ?? "") ?? .reader
    }
    static func save(_ level: ReadingLevel, for profile: UUID) {
        UserDefaults.standard.set(level.rawValue, forKey: "mv.level.\(profile.uuidString)")
    }
}

enum GameKind: String, Codable, CaseIterable, Identifiable {
    case blankOut, scramble, whereIsIt, chain, sayIt, discuss
    var id: String { rawValue }
    var title: String {
        switch self {
        case .blankOut: "Blank Out"; case .scramble: "Scramble"; case .whereIsIt: "Where Is It?"
        case .chain: "Chain Recite"; case .sayIt: "Say It"; case .discuss: "Discuss"
        }
    }
    var blurb: String {
        switch self {
        case .blankOut: "Words vanish one at a time. Fill in the missing word."
        case .scramble: "Put the pieces of the verse back in order."
        case .whereIsIt: "Hear the verse, find where it comes from."
        case .chain: "The family says the verse together, a part each."
        case .sayIt: "One person at a time says it from memory."
        case .discuss: "A question to talk about. No points."
        }
    }
    var icon: String {
        switch self {
        case .blankOut: "text.badge.minus"; case .scramble: "arrow.triangle.swap"; case .whereIsIt: "magnifyingglass"
        case .chain: "link"; case .sayIt: "mic"; case .discuss: "bubble.left.and.bubble.right"
        }
    }
    /// Discuss never has points. Chain is a team game by nature.
    var scoreModes: [ScoreMode] {
        switch self { case .discuss: [.off]; case .chain: [.off, .team]; default: ScoreMode.allCases }
    }
}

enum ScoreMode: String, Codable, CaseIterable, Identifiable {
    case off, team, individual, both
    var id: String { rawValue }
    var title: String { switch self { case .off: "Off"; case .team: "Team"; case .individual: "Individual"; case .both: "Both" } }
    var showsMeter: Bool { self == .team || self == .both }
    var showsScores: Bool { self == .individual || self == .both }
}

struct Player: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var level: ReadingLevel = .reader
    /// The profile on that person's own phone, so a right answer counts as their review.
    var profileID: UUID?
    /// The phone it plays on, or nil for the host phone.
    var peer: String?
}

struct GameVerse: Codable, Hashable { var id: String; var ref: String; var text: String }

struct Answer: Codable {
    var player: UUID
    var index: Int?
    var order: [Int]?
    var text: String?
    var done: Bool?
}

/// What one person's phone shows, drawn the same on the host phone and a joined phone.
struct PlayerScreen: Codable, Equatable {
    enum Mode: String, Codable { case wait, read, choose, order, type, say, info }
    var mode: Mode = .wait
    var title = ""
    var prompt = ""
    var passage: String?
    var choices: [String] = []
    var tiles: [String] = []
    var speak = ""
    var feedback: String?
    var good: Bool?
    var score: Int?
}

struct TVWord: Equatable {
    enum State { case shown, hidden, glow, done }
    var text: String
    var state: State = .shown
}

/// What the TV draws. Pure data: the TV view has no rules of its own.
struct TVBoard: Equatable {
    var kicker = ""
    var reference = ""
    var words: [TVWord] = []
    var headline = ""
    var detail = ""
    var answered: Set<UUID> = []
    var speaker: UUID?
    var reveal = false
}

struct Memento: Codable, Identifiable, Hashable {
    var id = UUID()
    var ref: String
    var text: String
    var date: Date
    var names: [String]
    var note = ""
}

enum MementoShelf {
    private static let key = "mv.mementos"
    static func load() -> [Memento] {
        guard let d = UserDefaults.standard.data(forKey: key), let m = try? JSONDecoder().decode([Memento].self, from: d) else { return [] }
        return m
    }
    static func save(_ items: [Memento]) { UserDefaults.standard.set(try? JSONEncoder().encode(items), forKey: key) }
    static func add(_ m: Memento) { save([m] + load()) }
}
