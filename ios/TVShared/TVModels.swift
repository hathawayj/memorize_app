import Foundation

struct TVWord: Equatable, Codable {
    enum State: String, Codable { case shown, hidden, glow, done, jumbled }
    var text: String
    var state: State = .shown
}

/// One choice on the TV: a phrase to pick from, then who wrote it and how many votes it got.
struct TVOption: Equatable, Codable {
    enum State: String, Codable { case normal, real, fake }
    var text: String
    var state: State = .normal
    var votes = 0
    var author = ""
}

/// A line on the TV: a person or team, with a status and an optional bar.
struct TVRow: Equatable, Codable {
    enum State: String, Codable { case normal, active, good, bad, out }
    var label: String
    var detail = ""
    var fraction: Double?
    var state: State = .normal
}

struct Reaction: Identifiable, Equatable {
    let id = UUID()
    var emoji: String
    var name: String
    var at = Date()
}

/// What the TV draws for the question on screen. Pure data: the TV view has no rules of its own.
struct TVBoard: Equatable, Codable {
    var kicker = ""
    var reference = ""
    var words: [TVWord] = []
    var headline = ""
    var detail = ""
    var answered: Set<UUID> = []
    var speaker: UUID?
    var reveal = false
    var options: [TVOption] = []
    var rows: [TVRow] = []
    /// When set, the TV shows a countdown to this moment.
    var deadline: Date?
    /// A player's drawing (PNG), for Draw the Verse.
    var drawing: Data?
}

/// One game on the menu the group picks from.
struct TVGame: Equatable, Codable, Identifiable {
    var id: String
    var title: String
    var blurb: String
    var icon: String
    var minPlayers: Int
    var picked: Bool
    /// The menu group it sits in, such as "Fill the Blanks".
    var category: String = ""
    var categoryIcon: String = ""
    /// Key rules, a few short lines, and how many people and how long.
    var rules: [String] = []
    var facts: String = ""
}

/// One verse on the menu: from the host's box or shared by a player's phone.
struct TVVerse: Equatable, Codable, Identifiable {
    var id: String
    var ref: String
    var preview: String
    /// Who shared it. Empty for the host's own.
    var owner: String
    var picked: Bool
}

/// One person who is here for game night, and whether they are in the games.
struct TVSeat: Equatable, Codable, Identifiable {
    var id: String
    var label: String
    var onPhone: String
    var playing: Bool
}

struct TVPlayer: Equatable, Codable, Identifiable { var id: UUID; var name: String; var label: String }

/// Everything the big screen needs to draw one moment of the game. The phone builds it and the TV only draws it,
/// whether the TV is a second screen of the phone or the Apple TV app.
struct TVState: Equatable, Codable {
    enum Phase: String, Codable { case lobby, board, wrap }
    var phase: Phase = .lobby
    var between = false
    var playing = false
    var code = ""
    var players: [TVPlayer] = []
    var scores: [UUID: Int] = [:]
    var showsMeter = false
    var meter = 0
    var meterGoal = 10
    var verseRef = ""
    var verseText = ""
    var showsMeterAtWrap = false
    var showsScoresAtWrap = false
    var awards: [String] = []
    var board = TVBoard()
    /// Lobby only: every game, with the ones picked so far.
    var menu: [TVGame] = []
    var verseMenu: [TVVerse] = []
    var seats: [TVSeat] = []
    var canStart = false
    var lobbyNote = ""
    /// Whether the Apple TV plays its quiet background music.
    var music = true
}

/// Messages between the phone and the Apple TV.
enum TVMsg: Codable {
    /// The state to draw, and how many seconds are left on the countdown (so a TV clock that differs doesn't matter).
    case state(TVState, deadlineLeft: Double?)
    case reaction(emoji: String, name: String)
    case hello(String)
    /// From the TV: the group tapped a game on the menu, or pressed Start.
    case toggle(String)
    case start
    case toggleVerse(String)
    case togglePlayer(String)
}
