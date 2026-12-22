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
    case blankOut, scramble, whereIsIt, chain, sayIt, discuss, wordScramble
    case jumble, findFaker, quip, archaic, fakeFact, drawVerse, noSay, ark, bracket, talk
    case fakeVerse, duel, coverMe, remix, lastWord, beatClock
    var id: String { rawValue }
    var title: String {
        switch self {
        case .blankOut: "Blank Out"; case .scramble: "Scramble"; case .wordScramble: "Word Scramble"; case .whereIsIt: "Where Is It?"
        case .jumble: "Letter Jumble"; case .findFaker: "Find the Faker"; case .quip: "Verse Quip"; case .archaic: "Archaic Words"; case .fakeFact: "Fake Fact"
        case .drawVerse: "Draw the Verse"; case .noSay: "Say It Without Saying It"; case .ark: "Ark Escape"; case .bracket: "Top Verse Bracket"; case .talk: "Two-Minute Talk"
        case .chain: "Chain Recite"; case .sayIt: "Say It"; case .discuss: "Discuss"
        case .fakeVerse: "Fake Verse"; case .duel: "Verse Duel"; case .coverMe: "Cover Me"
        case .remix: "Say It Your Way"; case .lastWord: "Last Word Standing"; case .beatClock: "Beat the Clock"
        }
    }
    var blurb: String {
        switch self {
        case .blankOut: "Words vanish one at a time. Fill in the missing word."
        case .scramble: "Put the pieces of the verse back in order."
        case .wordScramble: "Every word is its own tile. Put the words back in order, a few at a time."
        case .jumble: "The letters of a word are mixed up. Unscramble it and the verse makes sense again."
        case .findFaker: "Everyone but one person sees the verse. Add a word, then find the faker."
        case .quip: "Funny prompts about scripture scenes. Write the best answer and vote."
        case .archaic: "A word from the King James Bible. Write a fake meaning, and spot the real one."
        case .fakeFact: "A scripture question. Write a fake answer, and spot the true one."
        case .drawVerse: "Draw a verse with no words. Can the others tell which verse it is?"
        case .noSay: "Give a clue for the verse without using its key words. Can they guess it?"
        case .ark: "Questions on your verses. Three wrong answers and the flood gets you. Last one aboard wins."
        case .bracket: "Your verses face off two at a time. Vote until one is the family favorite."
        case .talk: "Give a one-minute talk on a verse while surprise slides appear. Everyone rates it."
        case .whereIsIt: "Hear the verse, find where it comes from."
        case .chain: "The family says the verse together, a part each."
        case .sayIt: "One person at a time says it from memory."
        case .discuss: "A question to talk about. No points."
        case .fakeVerse: "Everyone writes a fake phrase. Can you spot the real one? Fool your friends."
        case .duel: "Two players race to rebuild the verse. The winner stays on."
        case .coverMe: "Teams. Each player knows a word their teammate is missing. Talk it out."
        case .remix: "Say the verse as a movie trailer, a weather report, a text message. Vote for the best."
        case .lastWord: "The verse goes around, one word each. Miss it or run out of time and you're out."
        case .beatClock: "Sixty seconds. Fill in as many missing words as you can."
        }
    }
    var icon: String {
        switch self {
        case .blankOut: "text.badge.minus"; case .scramble: "arrow.triangle.swap"; case .wordScramble: "textformat.abc"
        case .jumble: "shuffle"; case .findFaker: "person.fill.questionmark"; case .quip: "text.bubble"; case .archaic: "book.closed"; case .fakeFact: "questionmark.bubble"
        case .drawVerse: "scribble"; case .noSay: "hand.raised"; case .ark: "water.waves"; case .bracket: "trophy"; case .talk: "person.wave.2"; case .whereIsIt: "magnifyingglass"
        case .chain: "link"; case .sayIt: "mic"; case .discuss: "bubble.left.and.bubble.right"
        case .fakeVerse: "theatermasks"; case .duel: "bolt.horizontal"; case .coverMe: "person.2"
        case .remix: "wand.and.stars"; case .lastWord: "person.fill.xmark"; case .beatClock: "timer"
        }
    }
    /// The fewest people it makes sense with.
    var minPlayers: Int {
        switch self {
        case .fakeVerse, .remix, .findFaker, .quip, .archaic, .fakeFact, .drawVerse: 3
        case .duel, .coverMe, .lastWord, .noSay, .ark, .talk: 2
        default: 1 }
    }
    /// Games that need everyone to be reading and typing or tapping on their own phone.
    var isParty: Bool { switch self { case .blankOut, .scramble, .wordScramble, .whereIsIt, .chain, .sayIt, .discuss, .jumble: false; default: true } }
    /// Discuss never has points. Chain is a team game by nature.
    var scoreModes: [ScoreMode] {
        switch self { case .discuss: [.off]; case .chain: [.off, .team]; default: ScoreMode.allCases }
    }
}

/// How the game menu groups the games.
enum GameCategory: String, CaseIterable, Identifiable {
    case fill, order, whereIs, bluff, together
    var id: String { rawValue }
    var title: String {
        switch self {
        case .fill: "Fill the Blanks"; case .order: "Put It in Order"; case .whereIs: "Know the Word"
        case .bluff: "Bluff & Laugh"; case .together: "Together & Face-off"
        }
    }
    var icon: String {
        switch self {
        case .fill: "text.badge.minus"; case .order: "arrow.up.arrow.down"; case .whereIs: "magnifyingglass"
        case .bluff: "theatermasks"; case .together: "person.3"
        }
    }
}

extension GameKind {
    var category: GameCategory {
        switch self {
        case .blankOut, .beatClock, .lastWord, .jumble: .fill
        case .scramble, .wordScramble, .chain, .bracket: .order
        case .whereIsIt, .archaic, .fakeFact, .ark, .discuss: .whereIs
        case .fakeVerse, .remix, .quip, .findFaker, .drawVerse: .bluff
        case .coverMe, .duel, .noSay, .talk, .sayIt: .together
        }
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
    /// A face for the TV and the scoreboard.
    var emoji = ""
    /// The profile on that person's own phone, so a right answer counts as their review.
    var profileID: UUID?
    /// The phone it plays on, or nil for the host phone.
    var peer: String?
}

struct GameVerse: Codable, Hashable { var id: String; var ref: String; var text: String; var from: String? = nil }

struct Answer: Codable {
    var player: UUID
    var index: Int?
    var order: [Int]?
    var text: String?
    var done: Bool?
}

/// What one person's phone shows, drawn the same on the host phone and a joined phone.
struct PlayerScreen: Codable, Equatable {
    enum Mode: String, Codable { case wait, read, choose, order, type, say, info, draw }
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
    var placeholder: String?
    var action: String?
    /// Seconds this screen is open for, when it is timed (Draw the Verse).
    var limit: Int?
    /// Who is ahead, for the phone to show while it waits. Filled in when the screen is sent.
    var standings: [String]?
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

import AudioToolbox

/// Short system sounds on the host phone (and so on the TV when the phone is the TV).
enum GameSounds {
    enum Kind { case right, wrong, reveal }
    static var on: Bool { UserDefaults.standard.object(forKey: "mv.game.sounds") as? Bool ?? true }
    static func play(_ k: Kind) {
        guard on else { return }
        switch k {
        case .right: AudioServicesPlaySystemSound(1057)
        case .wrong: AudioServicesPlaySystemSound(1053)
        case .reveal: AudioServicesPlaySystemSound(1105)
        }
    }
}
