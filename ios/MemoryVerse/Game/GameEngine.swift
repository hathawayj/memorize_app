import Foundation
import SwiftUI
import AudioToolbox

/// The host's rules for a game night. One source of truth; phones and the TV only draw what it publishes.
@MainActor
final class GameEngine: ObservableObject {
    static let shared = GameEngine()

    enum Phase: String { case lobby, read, play, between, discuss, wrap }

    @Published var players: [Player] = []
    @Published var verses: [GameVerse] = []
    @Published var plan: [GameKind] = [.blankOut, .whereIsIt, .discuss]
    /// Shown on the TV menu when Start can't go ahead (no verse picked, for example).
    @Published var lobbyNote = ""
    /// The Music switch on the host screen: quiet music on the Apple TV.
    @Published var musicOn = UserDefaults.standard.object(forKey: "mv.game.music") as? Bool ?? true
    /// Everyone here for game night, and the ones sitting this out. `players` is the roster minus those.
    @Published var roster: [Player] = []
    @Published var sitOut: Set<UUID> = []
    @Published var verseMenu: [TVVerse] = []
    @Published var modes: [GameKind: ScoreMode] = [:]
    @Published var phase: Phase = .lobby
    @Published var board = TVBoard()
    @Published var screens: [UUID: PlayerScreen] = [:]
    @Published var scores: [UUID: Int] = [:]
    @Published var meter = 0
    @Published var meterGoal = 10
    @Published var current: GameKind?
    @Published var round = 0
    @Published var roundOpen = false
    @Published var memento: Memento?
    @Published var code = String(Int.random(in: 1000...9999))
    @Published var reactions: [Reaction] = []
    /// True from the moment the host opens a game until they end it. The game keeps running if the host screen is minimized.
    @Published var hosting = false
    @Published var awards: [String] = []

    /// Called when a right answer should count as that person's review of the verse.
    var onCredit: ((Player, String) -> Void)?

    var gameIndex = 0
    var verseIndex = 0
    var streak: [UUID: Int] = [:]
    var credited = Set<String>()
    var answers: [UUID: Answer] = [:]
    var responders: [UUID] = []
    var roundStart = Date()
    var hidden: [Int] = []
    var target = ""
    var choicesFor: [UUID: [String]] = [:]
    var tilesFor: [UUID: [String]] = [:]
    var correctRef = ""
    var discussOrder: [Player] = []
    var sawPoints = false, sawMeter = false

    // Party games
    enum Stage { case write, vote }
    var stage: Stage = .write
    var isFake = true
    var realPhrase = ""
    var entries: [UUID: String] = [:]
    var optionList: [(text: String, owners: [UUID], real: Bool)] = []
    var voteMap: [UUID: [Int]] = [:]
    var votes: [UUID: Int] = [:]
    var fooled: [UUID: Int] = [:]
    var duelQueue: [Player] = []
    var king: Player?
    var kingRun = 0
    var duelPair: [Player] = []
    var duelTimes: [UUID: Double] = [:]
    var duelWinner: UUID?
    var duelWins: [UUID: Int] = [:]
    var team: [UUID: Int] = [:]
    var teamCorrect: [Int: Int] = [:]
    var targetFor: [UUID: String] = [:]
    var lwOrder: [UUID] = []
    var lwOut: Set<UUID> = []
    var lwTurn = 0
    var lwWord = 0
    var lwLap = 1
    var lwStep = UUID()
    var lwSurvived: [UUID: Int] = [:]
    var clockCount: [UUID: Int] = [:]
    var clockTarget: [UUID: String] = [:]
    var clockChoices: [UUID: [String]] = [:]
    var roundToken = UUID()
    var tally: [UUID: (right: Int, wrong: Int)] = [:]
    var verseTally: [String: [Int]] = [:]
    var gameLog: [GameSession.Played] = []
    var gameSnapshot: [UUID: Int] = [:]
    var playedRefs: [String] = []
    // More games
    var fkFaker: UUID?
    var fkStage = 0
    var fkWords: [UUID: String] = [:]
    var fkVotes: [UUID: UUID] = [:]
    var fkChoices: [String] = []
    var fkCaught = false
    var arkGhost: [UUID: Int] = [:]
    var autoToken = UUID()
    @Published var showRules: Bool = UserDefaults.standard.object(forKey: "mv.game.rules") as? Bool ?? true
    @Published var autoAdvance: Bool = UserDefaults.standard.bool(forKey: "mv.game.auto")
    var fkGuessed: Bool?
    var bankUsed: [String: Set<Int>] = [:]
    var drawings: [UUID: Data] = [:]
    var drawAssign: [UUID: GameVerse] = [:]
    var drawOrder: [UUID] = []
    var drawIndex = 0
    var drawStage = 0
    var drawChoices: [String] = []
    var drawGuessed: [UUID: Int] = [:]
    var nsGiver: UUID?
    var nsStage = 0
    var nsChoices: [String] = []
    var nsGuessed: [UUID: Int] = [:]
    var arkLives: [UUID: Int] = [:]
    var arkChoices: [String] = []
    var arkAnswer = 0
    var arkGiven: [UUID: Int] = [:]
    var brPool: [GameVerse] = []
    var brNext: [GameVerse] = []
    var brPair: [GameVerse] = []
    var brVotes: [UUID: Int] = [:]
    var talkPresenter: UUID?
    var talkStage = 0
    var talkRatings: [UUID: Int] = [:]
    var talkSlides: [String] = []
    var talkToken = UUID()
    static let faces = ["🦊", "🐼", "🦁", "🐸", "🐙", "🦄", "🐯", "🐧", "🦉", "🐢", "🦋", "🐬"]

    var verse: GameVerse { verses[min(verseIndex, max(0, verses.count - 1))] }
    var mode: ScoreMode { modes[current ?? .blankOut] ?? .team }
    func mode(for game: GameKind) -> ScoreMode { modes[game] ?? (game == .discuss ? .off : .team) }

    // MARK: Flow

    func reset() {
        phase = .lobby; current = nil; round = 0; roundOpen = false; memento = nil
        scores = [:]; meter = 0; streak = [:]; credited = []; board = TVBoard(); screens = [:]
        sawPoints = false; sawMeter = false; awards = []; reactions = []
        fooled = [:]; duelWins = [:]; lwSurvived = [:]; clockCount = [:]; roundToken = UUID(); lwStep = UUID()
        tally = [:]; verseTally = [:]; gameLog = []; gameSnapshot = [:]; playedRefs = []
        for p in players { screens[p.id] = PlayerScreen(mode: .wait, title: "Waiting", prompt: "The game will start soon.") }
    }

    func start() {
        guard !players.isEmpty, !verses.isEmpty, !plan.isEmpty else { return }
        reset()
        var used = Set(players.map(\.emoji).filter { !$0.isEmpty })
        for i in players.indices where players[i].emoji.isEmpty {
            let face = Self.faces.first { !used.contains($0) } ?? Self.faces.randomElement()!
            players[i].emoji = face; used.insert(face)
        }
        verseIndex = 0; gameIndex = -1
        let scored = plan.filter { $0 != .discuss }
        let rounds = scored.reduce(0) { $0 + roundsFor($1) }
        meterGoal = max(5, Int(Double(players.count * max(1, rounds)) * 0.75))
        phase = .read
        board = TVBoard(kicker: "Read it together", reference: verse.ref, words: words(verse.text).map { TVWord(text: $0) },
                        headline: "", detail: "Everyone reads it out loud.")
        for p in players {
            screens[p.id] = PlayerScreen(mode: .read, title: verse.ref, prompt: "Read it together, out loud.", passage: verse.text, speak: verse.text)
        }
    }

    /// Drop the game in progress and go to the next one on the list. Points already earned stay.
    func skipGame() {
        guard phase == .play || phase == .discuss || phase == .between, current != nil else { return }
        autoToken = UUID(); roundToken = UUID(); lwStep = UUID(); talkToken = UUID()
        roundOpen = false; board.deadline = nil
        advanceGame()
    }

    var nextGameTitle: String? {
        let i = gameIndex + 1
        return plan.indices.contains(i) ? plan[i].title : nil
    }

    /// Another round with the same people, verses and games.
    func playAgain() {
        guard phase == .wrap else { return }
        verses.shuffle()
        start()
    }

    /// Moves on by itself after a pause, when the host turned that on.
    func scheduleAuto(_ seconds: Double) {
        autoToken = UUID()
        guard autoAdvance, hosting else { return }
        let t = autoToken
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard let self, self.autoToken == t, self.autoAdvance else { return }
            if (self.phase == .play && !self.roundOpen) || self.phase == .between { self.next() }
        }
    }

    /// Before a game's first round: what it is and how it works, on every phone and the TV.
    func presentRules(_ g: GameKind) {
        phase = .play; roundOpen = false; round = 0
        board = TVBoard(kicker: g.category.title, reference: "", headline: g.title, detail: g.facts)
        board.rows = g.rules.enumerated().map { TVRow(label: "\($0.offset + 1). \($0.element)") }
        for p in players {
            screens[p.id] = PlayerScreen(mode: .info, title: g.title, prompt: g.rules.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n"), feedback: g.facts)
        }
        scheduleAuto(18)
    }

    /// The host's "Next".
    func next() {
        autoToken = UUID()
        switch phase {
        case .lobby: start()
        case .read: advanceGame()
        case .play: roundOpen ? reveal() : nextRound()
        case .between: advanceGame()
        case .discuss: nextRound()
        case .wrap: reset()
        }
    }

    func end() { reset() }

    func advanceGame() {
        gameIndex += 1
        guard gameIndex < plan.count else { wrap(); return }
        current = plan[gameIndex]; round = 0; hidden = []; gameSnapshot = scores
        phase = current == .discuss ? .discuss : .play
        if current == .discuss { discussOrder = players.sorted { rank($0.level) < rank($1.level) } }
        if current == .duel { duelQueue = players.shuffled(); king = duelQueue.first; kingRun = 0 }
        if current == .coverMe {
            let order = players.shuffled(), teams = players.count >= 4 ? 2 : 1
            team = [:]; for (i, p) in order.enumerated() { team[p.id] = i % teams }
        }
        if let g = current, g != .discuss, showRules, hosting, roundsFor(g) > 0 { presentRules(g); return }
        nextRound()
    }

    /// The top of the scoreboard as short lines, for phones to show while they wait. Empty until someone has points.
    func standingLines() -> [String] {
        guard scores.values.contains(where: { $0 > 0 }) else { return [] }
        let sorted = players.sorted { (scores[$0.id] ?? 0) > (scores[$1.id] ?? 0) }
        return sorted.prefix(5).enumerated().map { "\($0.offset + 1). \(label($0.element))  \(scores[$0.element.id] ?? 0)" }
    }

    func rank(_ l: ReadingLevel) -> Int { l == .listener ? 0 : l == .learning ? 1 : 2 }

    func roundsFor(_ g: GameKind) -> Int {
        switch g {
        case .blankOut: min(4, max(1, eligible(words(verse.text)).count))
        case .scramble: 2
        case .wordScramble: max(1, min(3, words(verse.text).count / 7))
        case .whereIsIt: 3
        case .chain: chunkParts(words(verse.text), count: max(2, min(6, words(verse.text).count / 4))).count
        case .sayIt: max(1, players.count)
        case .discuss: 2
        case .fakeVerse: players.count >= g.minPlayers ? 3 : 0
        case .remix: players.count >= g.minPlayers ? 2 : 0
        case .duel: players.count >= g.minPlayers ? min(4, players.count - 1) : 0
        case .coverMe: players.count >= g.minPlayers ? 3 : 0
        case .lastWord: players.count >= g.minPlayers ? 1 : 0
        case .beatClock: 1
        default: roundsForMore(g)
        }
    }

    func nextRound() {
        guard let g = current else { return }
        round += 1
        if round > roundsFor(g) { finishGame(); return }
        roundOpen = g != .discuss
        answers = [:]; roundStart = Date(); roundToken = UUID(); board.options = []; board.rows = []; board.deadline = nil
        responders = players.map(\.id)
        board.answered = []; board.speaker = nil; board.reveal = false
        board.kicker = "\(g.title) · \(round) of \(roundsFor(g))"
        board.reference = verse.ref
        switch g {
        case .blankOut: setupBlank()
        case .scramble, .wordScramble: setupScramble()
        case .whereIsIt: setupWhere()
        case .chain: setupChain()
        case .sayIt: setupSay()
        case .discuss: setupDiscuss()
        case .fakeVerse, .remix: setupWrite(g)
        case .duel: setupDuel()
        case .coverMe: setupCover()
        case .lastWord: setupLastWord()
        case .beatClock: setupClock()
        default: setupMore(g)
        }
    }

    func finishGame() {
        roundOpen = false
        if let g = current, g != .discuss, roundsFor(g) > 0 {
            var diff: [String: Int] = [:]
            for p in players { diff[p.id.uuidString] = (scores[p.id] ?? 0) - (gameSnapshot[p.id] ?? 0) }
            gameLog.append(GameSession.Played(game: g.rawValue, points: diff))
        }
        if let g = current, g != .discuss { sawPoints = sawPoints || mode(for: g).showsScores; sawMeter = sawMeter || mode(for: g).showsMeter }
        if let g = current, mode(for: g).showsScores, g != .discuss {
            phase = .between
            board = TVBoard(kicker: "\(g.title) done", reference: verse.ref, headline: "Scores", detail: "")
            for p in players { screens[p.id] = PlayerScreen(mode: .info, title: "Round over", prompt: "Look at the TV.", score: scores[p.id] ?? 0) }
            scheduleAuto(10)
        } else { advanceGame() }
    }

    func wrap() {
        phase = .wrap; roundOpen = false; current = nil; awards = makeAwards()
        if !gameLog.isEmpty {
            let people = players.map { p in
                GameSession.Person(key: p.profileID?.uuidString ?? "guest:\(p.name.lowercased())", name: p.name, emoji: p.emoji, points: scores[p.id] ?? 0,
                                   right: tally[p.id]?.right ?? 0, wrong: tally[p.id]?.wrong ?? 0)
            }
            GameHistory.add(GameSession(date: Date(), verses: playedRefs.isEmpty ? verses.map(\.ref) : playedRefs, people: people, games: gameLog, awards: awards, verseTally: verseTally))
        }
        let m = Memento(ref: verse.ref, text: verse.text, date: Date(), names: players.map(\.name))
        memento = m; MementoShelf.add(m)
        board = TVBoard(kicker: "Well done", reference: verse.ref, words: words(verse.text).map { TVWord(text: $0, state: .done) }, headline: "A memento for the attic")
        for p in players {
            screens[p.id] = PlayerScreen(mode: .info, title: "All done", prompt: "Thank you for playing. Say the verse once more together.", score: sawPoints ? scores[p.id] ?? 0 : nil)
        }
    }

    var showsMeterAtWrap: Bool { sawMeter }
    var showsScoresAtWrap: Bool { sawPoints }

    // MARK: Answers

    func submit(_ a: Answer) {
        if roundOpen, let g = current {
            switch g {
            case .fakeVerse, .remix, .quip, .archaic, .fakeFact: submitWrite(a, game: g); return
            case .findFaker, .drawVerse, .noSay, .ark, .bracket, .talk: submitMore(a, g); return
            case .lastWord: submitLast(a); return
            case .beatClock: submitClock(a); return
            default: break
            }
        }
        guard roundOpen, responders.contains(a.player), answers[a.player] == nil, let p = players.first(where: { $0.id == a.player }), let g = current else { return }
        answers[p.id] = a
        let ok = evaluate(a, for: p, game: g)
        award(ok, p)
        board.answered.insert(p.id)
        var s = PlayerScreen(mode: .wait, title: ok ? "Yes!" : "Not quite", prompt: ok ? "Nice work." : "The answer is shown on the TV.", good: ok, score: mode.showsScores ? scores[p.id] : nil)
        if !ok, g != .sayIt { s.feedback = "It was: \(answerText(for: g))" }
        if g == .sayIt || g == .chain { s.prompt = ok ? "Thank you!" : "Good try. We'll practice it again." }
        screens[p.id] = s
        if g == .coverMe, ok, let t = team[p.id] { teamCorrect[t, default: 0] += 1; updateCoverRows() }
        if g == .duel {
            duelTimes[p.id] = Date().timeIntervalSince(roundStart)
            if ok, duelWinner == nil { duelWinner = p.id; scores[p.id, default: 0] += 5 + 3 * kingRun; reveal(); return }
        }
        if answers.count >= responders.count { reveal() }
    }

    func evaluate(_ a: Answer, for p: Player, game: GameKind) -> Bool {
        switch game {
        case .blankOut:
            if let i = a.index, let c = choicesFor[p.id], c.indices.contains(i) { return norm(c[i]) == norm(target) }
            if let t = a.text { return norm(t) == norm(target) }
            return false
        case .scramble, .wordScramble:
            guard let o = a.order, let t = tilesFor[p.id], o.count == t.count, o.allSatisfy({ t.indices.contains($0) }) else { return false }
            return o.map { t[$0] }.joined(separator: " ") == (perPlayerParts[p.id] ?? []).joined(separator: " ")
        case .whereIsIt:
            if let i = a.index, let c = choicesFor[p.id], c.indices.contains(i) { return c[i] == correctRef }
            return false
        case .chain: return a.done == true
        case .sayIt: return a.index == 0
        case .discuss: return false
        case .duel:
            guard let o = a.order, let t = tilesFor[p.id], o.count == t.count, o.allSatisfy({ t.indices.contains($0) }) else { return false }
            return o.map { t[$0] }.joined(separator: " ") == (perPlayerParts[p.id] ?? []).joined(separator: " ")
        case .coverMe:
            let want = targetFor[p.id] ?? ""
            if let i = a.index, let c = choicesFor[p.id], c.indices.contains(i) { return norm(c[i]) == norm(want) }
            if let t = a.text { return norm(t) == norm(want) }
            return false
        default: return false
        }
    }

    func award(_ ok: Bool, _ p: Player) {
        note(p.id, ok: ok)
        guard ok else { streak[p.id] = 0; GameSounds.play(.wrong); return }
        GameSounds.play(.right)
        let run = (streak[p.id] ?? 0) + 1
        streak[p.id] = run
        let quick = Double(p.level.speedCap) * max(0, 1 - Date().timeIntervalSince(roundStart) / 20)
        scores[p.id, default: 0] += 10 + min(3, run - 1) * 2 + Int(quick.rounded())
        meter += 1
        credit(p)
    }

    func credit(_ p: Player) {
        guard current != .chain else { return }
        let key = "\(p.id)|\(verse.id)"
        if credited.insert(key).inserted { onCredit?(p, verse.id) }
    }

    func answerText(for g: GameKind) -> String {
        switch g {
        case .blankOut: targetShown
        case .whereIsIt: correctRef
        case .scramble, .wordScramble, .duel: verse.text
        default: ""
        }
    }

    func reveal() {
        guard roundOpen else { return }
        if let g = current, advanceStage(g) { return }
        if (current?.isWriteGame ?? false) && stage == .write { beginVote(); return }
        roundOpen = false
        board.reveal = true
        if let g = current {
            switch g {
            case .blankOut: board.words = words(verse.text).enumerated().map { TVWord(text: $0.element, state: hiddenTargets.contains($0.offset) ? .done : (hidden.contains($0.offset) ? .hidden : .shown)) }
                board.detail = targetShown
            case .whereIsIt: board.detail = correctRef
            case .scramble, .wordScramble: board.words = words(verse.text).map { TVWord(text: $0, state: .done) }
            case .sayIt: board.words = words(verse.text).map { TVWord(text: $0, state: .done) }
            case .chain:
                let parts = chunkParts(words(verse.text), count: max(2, min(6, words(verse.text).count / 4)))
                board.words = words(verse.text).enumerated().map { TVWord(text: $0.element, state: partIndex(of: $0.offset, parts: parts) <= round - 1 ? .done : .shown) }
            case .discuss: break
            case .fakeVerse, .remix, .quip, .archaic, .fakeFact: revealVotes()
            case .duel: revealDuel()
            case .coverMe: revealCover()
            case .lastWord: revealLast()
            case .beatClock: revealClock()
            default: revealMore(g)
            }
        }
        GameSounds.play(.reveal)
        if current != .chain { scheduleAuto(9) }
        if !(current?.isParty ?? false) { for p in players where answers[p.id] == nil && responders.contains(p.id) {
            screens[p.id] = PlayerScreen(mode: .wait, title: "Time", prompt: "The answer is on the TV.", feedback: current.map { "It was: \(answerText(for: $0))" })
        } }
        if current == .chain {
            if round >= roundsFor(.chain) { for p in players { creditAll(p) } }
            Task { try? await Task.sleep(nanoseconds: 900_000_000); if self.phase == .play, self.current == .chain, !self.roundOpen { self.next() } }
        }
    }

    func creditAll(_ p: Player) {
        let key = "\(p.id)|\(verse.id)"
        if credited.insert(key).inserted { onCredit?(p, verse.id) }
    }

    // MARK: Questions

    var hiddenTargets: Set<Int> = []
    var targetShown = ""

    func setupBlank() {
        let w = words(verse.text)
        // Two-word blanks only when everyone can type their answer.
        let pairs = players.allSatisfy { $0.level == .reader }
        guard let unit = blankUnit(w, excluding: Set(hidden), allowPair: pairs) else { finishGame(); return }
        hidden.append(contentsOf: unit); hiddenTargets = Set(unit)
        target = unit.map { core(w[$0]) }.joined()
        targetShown = unit.map { core(w[$0]) }.joined(separator: " ")
        board.words = w.enumerated().map { TVWord(text: $0.element, state: hiddenTargets.contains($0.offset) ? .glow : (hidden.contains($0.offset) ? .hidden : .shown)) }
        board.detail = ""; board.reveal = false; board.headline = unit.count > 1 ? "What are the missing words?" : "What is the missing word?"
        choicesFor = [:]
        for p in players {
            let text = blanked(w, hidden: Set(hidden), asking: hiddenTargets)
            var s = PlayerScreen(mode: .type, title: "Blank Out", prompt: unit.count > 1 ? "Type the missing words." : "Type the missing word.", passage: text, speak: text.replacingOccurrences(of: "____", with: "blank"))
            if p.level != .reader {
                let all = (distractors(for: target, in: w, count: p.level.choiceCount - 1) + [target]).shuffled()
                choicesFor[p.id] = all
                s.mode = .choose; s.choices = all; s.prompt = "Tap the missing word."
            }
            screens[p.id] = s
        }
    }

    /// Word Scramble: every word is its own tile. A few words at a time, a new stretch of the verse each round.
    func setupWordScramble() {
        let w = words(verse.text)
        let stretch = 7
        let start = min(max(0, (round - 1) * stretch), max(0, w.count - 1))
        let end = min(w.count, start + stretch)
        board.words = w.enumerated().map { TVWord(text: $0.element, state: ($0.offset >= start && $0.offset < end) ? .hidden : .shown) }
        board.detail = ""; board.reveal = false; board.headline = "Put the words back in order"
        tilesFor = [:]; perPlayerParts = [:]
        for p in players {
            let len = p.level == .reader ? end - start : min(end - start, p.level == .learning ? 5 : 4)
            let parts = Array(w[start..<(start + max(2, len) > end ? end : start + max(2, len))])
            var shuffled = parts.shuffled()
            if shuffled == parts, parts.count > 1 { shuffled.reverse() }
            tilesFor[p.id] = shuffled
            perPlayerParts[p.id] = parts
            let before = w[0..<start].joined(separator: " ")
            screens[p.id] = PlayerScreen(mode: .order, title: "Word Scramble", prompt: start > 0 ? "Tap the words in order. The verse so far: “\(before)”" : "Tap the words in order.", tiles: shuffled, speak: parts.joined(separator: " "))
        }
    }

    func setupScramble() {
        if current == .wordScramble { setupWordScramble(); return }
        let w = words(verse.text)
        let readerN = min(6, max(2, min(5, w.count / 3)) + round - 1)
        board.words = w.map { TVWord(text: $0, state: .hidden) }
        board.detail = ""; board.reveal = false; board.headline = "Put the verse back together"
        tilesFor = [:]; perPlayerParts = [:]
        for p in players {
            let n = p.level == .reader ? readerN : p.level == .learning ? min(readerN, 3) : 2
            let parts = chunkParts(w, count: n).map { $0.joined(separator: " ") }
            var shuffled = parts.shuffled()
            if shuffled == parts, parts.count > 1 { shuffled.reverse() }
            tilesFor[p.id] = shuffled
            perPlayerParts[p.id] = parts
            screens[p.id] = PlayerScreen(mode: .order, title: "Scramble", prompt: "Tap the pieces in order.", tiles: shuffled, speak: parts.joined(separator: " "))
        }
    }
    var perPlayerParts: [UUID: [String]] = [:]

    func setupWhere() {
        let v = verses[(round - 1) % verses.count]
        verseIndex = (round - 1) % verses.count
        correctRef = v.ref
        board.reference = "Where is it from?"
        board.words = words(v.text).map { TVWord(text: $0) }
        board.detail = ""; board.reveal = false; board.headline = ""
        choicesFor = [:]
        let pool = (verses.map(\.ref) + ["John 3:16", "Psalms 23:1", "Genesis 1:1", "Proverbs 3:5", "Matthew 5:16", "Romans 8:28", "Isaiah 40:31", "Alma 32:21", "Moroni 10:4", "1 Nephi 3:7"]).filter { $0 != v.ref }
        for p in players {
            let others = Array(Set(pool)).shuffled().prefix(p.level.choiceCount - 1)
            let all = (Array(others) + [v.ref]).shuffled()
            choicesFor[p.id] = all
            screens[p.id] = PlayerScreen(mode: .choose, title: "Where is it?", prompt: "Where is this verse from?", passage: v.text, choices: all, speak: v.text)
        }
    }

    func setupChain() {
        let w = words(verse.text)
        let parts = chunkParts(w, count: max(2, min(6, w.count / 4)))
        let step = min(round - 1, parts.count - 1)
        let speaker = players[(round - 1) % players.count]
        responders = [speaker.id]
        board.speaker = speaker.id
        board.words = w.enumerated().map { TVWord(text: $0.element, state: partIndex(of: $0.offset, parts: parts) < step ? .done : (partIndex(of: $0.offset, parts: parts) == step ? .glow : .shown)) }
        board.detail = ""; board.reveal = false; board.headline = "\(speaker.name), say the next part"
        let phrase = parts[step].joined(separator: " ")
        for p in players {
            screens[p.id] = p.id == speaker.id
                ? PlayerScreen(mode: .say, title: "Your part", prompt: "Say this part out loud, then tap Said it.", passage: p.level == .reader ? "\(parts[step].first ?? "") …" : phrase, choices: ["Said it"], speak: phrase)
                : PlayerScreen(mode: .wait, title: "Listen", prompt: "\(speaker.name) is saying the next part.")
        }
    }

    func setupSay() {
        let speaker = players[(round - 1) % players.count]
        responders = [speaker.id]
        board.speaker = speaker.id
        let w = words(verse.text)
        board.words = w.enumerated().map { i, t in
            switch speaker.level { case .reader: TVWord(text: t, state: .hidden); case .learning: TVWord(text: t, state: i % 2 == 0 ? .shown : .hidden); case .listener: TVWord(text: t) }
        }
        board.detail = ""; board.reveal = false; board.headline = "\(speaker.name), say it from memory"
        for p in players {
            if p.id == speaker.id {
                let shown = w.enumerated().map { i, t in speaker.level == .reader ? (i < 2 ? t : "…") : (speaker.level == .learning ? (i % 2 == 0 ? t : "…") : t) }.joined(separator: " ")
                screens[p.id] = PlayerScreen(mode: .choose, title: "Say it", prompt: "Say the verse out loud. A grown-up can tap the answer.", passage: shown, choices: ["Got it", "Needs work"], speak: verse.text)
            } else { screens[p.id] = PlayerScreen(mode: .wait, title: "Listen", prompt: "\(speaker.name) is saying the verse.") }
        }
    }

    func setupDiscuss() {
        let w = words(verse.text)
        let word = eligible(w).randomElement().map { core(w[$0]) } ?? "this"
        let prompts = [
            "What is the promise or the command in this verse?",
            "Pick a word, like \"\(word)\", and tell what it means.",
            "Who is speaking, and who is it for?",
            "When did you need this last week?",
            "What would you tell a friend about this verse?",
            "Where do you see this in your week?",
        ]
        let prompt = prompts[(round - 1 + abs(verse.id.hashValue)) % prompts.count]
        let asked = discussOrder.isEmpty ? players[0] : discussOrder[(round - 1) % discussOrder.count]
        board.detail = ""; board.reveal = false; board.headline = prompt
        board.detail = "\(asked.name) answers first"
        board.speaker = asked.id
        board.words = w.map { TVWord(text: $0) }
        for p in players {
            screens[p.id] = PlayerScreen(mode: .info, title: "Let's talk", prompt: p.id == asked.id ? "Your turn: \(prompt)" : prompt, speak: prompt)
        }
    }


    // MARK: Reactions and sounds

    func react(_ player: UUID, _ emoji: String) {
        guard let p = players.first(where: { $0.id == player }) else { return }
        let now = Date()
        reactions = reactions.filter { now.timeIntervalSince($0.at) < 6 }.suffix(14) + [Reaction(emoji: emoji, name: p.name)]
    }

    /// Counts one right or wrong answer for the game history.
    func note(_ id: UUID, ok: Bool) {
        var t = tally[id] ?? (0, 0)
        if ok { t.right += 1 } else { t.wrong += 1 }
        tally[id] = t
        var v = verseTally[verse.ref] ?? [0, 0]
        v[ok ? 0 : 1] += 1
        verseTally[verse.ref] = v
        if !playedRefs.contains(verse.ref) { playedRefs.append(verse.ref) }
    }

    func face(_ id: UUID) -> String { players.first { $0.id == id }?.emoji ?? "" }
    /// Everything the big screen draws right now, as plain data a TV can receive.
    var tvState: TVState {
        TVState(phase: phase == .lobby ? .lobby : (phase == .wrap ? .wrap : .board),
                between: phase == .between, playing: phase == .play, code: code,
                players: players.map { TVPlayer(id: $0.id, name: $0.name, label: label($0)) },
                scores: scores, showsMeter: mode.showsMeter, meter: meter, meterGoal: meterGoal,
                verseRef: verses.isEmpty ? "" : verse.ref, verseText: verses.isEmpty ? "" : verse.text,
                showsMeterAtWrap: showsMeterAtWrap, showsScoresAtWrap: showsScoresAtWrap, awards: awards, board: board,
                menu: phase == .lobby ? GameKind.allCases.map { TVGame(id: $0.rawValue, title: $0.title, blurb: $0.blurb, icon: $0.icon, minPlayers: $0.minPlayers, picked: plan.contains($0), category: $0.category.title, categoryIcon: $0.category.icon, rules: $0.rules, facts: $0.facts) } : [],

                verseMenu: phase == .lobby ? verseMenu : [],
                seats: phase == .lobby ? roster.map { TVSeat(id: $0.id.uuidString, label: label($0), onPhone: $0.peer == nil ? "" : ($0.peer!.split(separator: "·").first.map(String.init) ?? ""), playing: !sitOut.contains($0.id)) } : [],
                canStart: !players.isEmpty && !plan.isEmpty && verseMenu.contains(where: \.picked), lobbyNote: lobbyNote,
                music: musicOn)
    }

    func label(_ p: Player) -> String { p.emoji.isEmpty ? p.name : "\(p.emoji) \(p.name)" }
    func name(_ id: UUID) -> String { players.first { $0.id == id }.map(label) ?? "" }

    /// What the host's Next button says right now.
    var nextLabel: String {
        switch phase {
        case .read: return "Begin"
        case .play:
            guard roundOpen else { return round == 0 ? "Start the game" : "Next" }
            switch current {
            case .fakeVerse, .remix, .quip, .archaic, .fakeFact: return stage == .write ? "Show the choices" : "Reveal"
            case .findFaker, .drawVerse, .talk: return "Skip ahead"
            case .lastWord, .beatClock: return "End round"
            default: return "Reveal"
            }
        default: return "Next"
        }
    }

    func setBoardVerse(hide: Set<Int>, glow: Set<Int> = []) {
        board.words = words(verse.text).enumerated().map { TVWord(text: $0.element, state: glow.contains($0.offset) ? .glow : (hide.contains($0.offset) ? .hidden : .shown)) }
    }

    func trimPunct(_ s: String) -> String { s.trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?\"“”‘’()[]— ")) }

    // MARK: Fake Verse and Say It Your Way

    static let styles = ["a text message to a friend", "a movie trailer voice-over", "a weather forecast", "advice from a grandparent",
                                 "a sports commentator", "a news headline", "a bedtime story opener", "a motivational coach", "a cooking show host"]

    func setupWrite(_ g: GameKind) {
        isFake = g == .fakeVerse
        stage = .write; entries = [:]; optionList = []; votes = [:]; voteMap = [:]
        let v = verses[(round - 1) % verses.count]
        verseIndex = (round - 1) % verses.count
        let w = words(v.text)
        responders = players.map(\.id)
        board.reference = v.ref
        if isFake {
            // Hide a short phrase: two words if the verse is long enough, otherwise one.
            let span = w.count >= 7 ? 2 : 1
            let starts = (0...(max(0, w.count - span))).filter { i in (i..<min(w.count, i + span)).contains { core(w[$0]).count >= 3 } && i > 0 }
            let start = starts.randomElement() ?? 0
            let range = start..<min(w.count, start + span)
            realPhrase = trimPunct(w[range].joined(separator: " "))
            setBoardVerse(hide: [], glow: Set(range))
            board.headline = "Write a fake that could be real"
            board.detail = "Everyone is writing. Fool your friends."
            let blanked = w.enumerated().filter { !range.contains($0.offset) || $0.offset == range.lowerBound }.map { range.contains($0.offset) ? "[ ____ ]" : $0.element }.joined(separator: " ")
            for p in players {
                screens[p.id] = PlayerScreen(mode: .type, title: "Fake Verse", prompt: "Write a believable fake for the blank. Make it sound like scripture.", passage: blanked,
                                             speak: "", placeholder: "Your fake phrase", action: "Lock it in")
            }
        } else {
            let style = Self.styles[(round - 1 + abs(verse.id.hashValue)) % Self.styles.count]
            realPhrase = ""
            setBoardVerse(hide: [])
            board.headline = "Say it as \(style)"
            board.detail = "Keep the meaning, change the voice."
            for p in players {
                screens[p.id] = PlayerScreen(mode: .type, title: "Say It Your Way", prompt: "Write the verse as \(style). Keep the meaning, keep it kind.", passage: v.text,
                                             speak: "", placeholder: "Your version", action: "Send it")
            }
        }
    }

    func submitWrite(_ a: Answer, game g: GameKind) {
        guard responders.contains(a.player), let p = players.first(where: { $0.id == a.player }) else { return }
        if stage == .write {
            guard var t = a.text?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty, entries[p.id] == nil else { return }
            t = String(t.prefix(writeLimit))
            if g != .quip, g != .remix, norm(t) == norm(realPhrase) {
                screens[p.id]?.prompt = "That's too close to the real one. Write a different fake."
                return
            }
            entries[p.id] = t
            board.answered.insert(p.id)
            screens[p.id] = PlayerScreen(mode: .wait, title: "Locked in", prompt: "Waiting for the others. Send a reaction while you wait.")
            if entries.count >= players.count { beginVote() }
        } else {
            guard votes[p.id] == nil, let i = a.index, let map = voteMap[p.id], map.indices.contains(i) else { return }
            votes[p.id] = map[i]
            board.answered.insert(p.id)
            screens[p.id] = PlayerScreen(mode: .wait, title: "Vote in", prompt: "Waiting for the others.")
            if votes.count >= players.count { reveal() }
        }
    }

    func beginVote() {
        // A fake that matches another fake is one choice with two authors.
        var list: [(text: String, owners: [UUID], real: Bool)] = []
        if isFake { list.append((realPhrase, [], true)) }
        for (id, text) in entries.sorted(by: { $0.key.uuidString < $1.key.uuidString }) {
            if let i = list.firstIndex(where: { !$0.real && norm($0.text) == norm(text) }) { list[i].owners.append(id) }
            else { list.append((text, [id], false)) }
        }
        guard list.count >= 2 else { stage = .vote; optionList = list; reveal(); return }
        optionList = list.shuffled()
        stage = .vote; votes = [:]; voteMap = [:]; answers = [:]; board.answered = []
        board.options = optionList.map { TVOption(text: $0.text) }
        board.headline = voteHeadline
        board.detail = "Vote on your phone"
        GameSounds.play(.reveal)
        for p in players {
            let ids = optionList.indices.filter { !optionList[$0].owners.contains(p.id) }
            voteMap[p.id] = ids
            screens[p.id] = PlayerScreen(mode: .choose, title: isFake ? "Which is real?" : "Vote for the best", prompt: votePrompt,
                                         choices: ids.map { optionList[$0].text })
        }
    }

    func revealVotes() {
        var tally: [Int: Int] = [:]
        for (_, o) in votes { tally[o, default: 0] += 1 }
        var gain: [UUID: Int] = [:]
        for (voter, o) in votes {
            if isFake { note(voter, ok: optionList.indices.contains(o) && optionList[o].real) }
            if optionList.indices.contains(o), optionList[o].real {
                gain[voter, default: 0] += 10
                if let pl = players.first(where: { $0.id == voter }) { credit(pl); meter += 1 }
            } else if optionList.indices.contains(o), isFake {
                for owner in optionList[o].owners { gain[owner, default: 0] += 5; fooled[owner, default: 0] += 1 }
            }
            if !isFake, optionList.indices.contains(o) { for owner in optionList[o].owners { gain[owner, default: 0] += 5 } }
        }
        if !isFake { for id in votes.keys { gain[id, default: 0] += 2 } }
        for (id, g) in gain { scores[id, default: 0] += g }
        board.options = optionList.enumerated().map { i, o in
            TVOption(text: o.text, state: isFake ? (o.real ? .real : .fake) : .normal, votes: tally[i] ?? 0,
                     author: o.real ? "The real verse" : o.owners.map { name($0) }.joined(separator: " & "))
        }
        board.headline = isFake ? "Here's the real one" : "The votes are in"
        let best = board.options.max { $0.votes < $1.votes }
        board.detail = isFake ? "" : (best.map { $0.votes > 0 ? "\($0.author) wins this round" : "" } ?? "")
        board.reveal = true
        for p in players {
            let got = gain[p.id] ?? 0
            var s = PlayerScreen(mode: .wait, title: got > 0 ? "+\(got)" : "No points this time", prompt: "Look at the TV.", good: got > 0, score: scores[p.id])
            if isFake, let o = votes[p.id], optionList.indices.contains(o) { s.feedback = optionList[o].real ? "You found the real one." : "That one was a fake." }
            screens[p.id] = s
        }
    }

    // MARK: Verse Duel

    func setupDuel() {
        verseIndex = (round - 1) % verses.count
        guard !duelQueue.isEmpty else { return }
        let challenger = duelQueue[round % duelQueue.count == 0 ? 1 : round % duelQueue.count]
        let champ = king ?? duelQueue[0]
        duelPair = [champ, challenger.id == champ.id ? duelQueue[(round + 1) % duelQueue.count] : challenger]
        responders = duelPair.map(\.id); duelWinner = nil; duelTimes = [:]
        let w = words(verse.text)
        let n = min(6, max(2, min(5, w.count / 3)) + round - 1)
        let count = duelPair.map { $0.level == .reader ? n : $0.level == .learning ? min(n, 3) : 2 }.min() ?? n
        let parts = chunkParts(w, count: count).map { $0.joined(separator: " ") }
        tilesFor = [:]; perPlayerParts = [:]
        board.words = w.map { TVWord(text: $0, state: .hidden) }
        board.headline = "\(name(duelPair[0].id)) vs \(name(duelPair[1].id))"
        board.detail = kingRun > 0 ? "\(duelPair[0].name) is on a \(kingRun)-win streak" : "First to rebuild the verse wins"
        board.rows = duelPair.map { TVRow(label: label($0), detail: "racing…", state: .active) }
        for p in players {
            if responders.contains(p.id) {
                var shuffled = parts.shuffled()
                if shuffled == parts, parts.count > 1 { shuffled.reverse() }
                tilesFor[p.id] = shuffled; perPlayerParts[p.id] = parts
                screens[p.id] = PlayerScreen(mode: .order, title: "Duel!", prompt: "Tap the pieces in order. Fast!", tiles: shuffled, speak: "")
            } else {
                screens[p.id] = PlayerScreen(mode: .info, title: "Duel", prompt: "\(duelPair[0].name) vs \(duelPair[1].name). Cheer with reactions!")
            }
        }
    }

    func revealDuel() {
        board.words = words(verse.text).map { TVWord(text: $0, state: .done) }
        board.rows = duelPair.map { p in
            let t = duelTimes[p.id].map { String(format: "%.1f s", $0) } ?? "no answer"
            return TVRow(label: label(p), detail: p.id == duelWinner ? "wins in \(t)" : (duelWinner == nil ? t : "too slow"), state: p.id == duelWinner ? .good : .bad)
        }
        if let w = duelWinner, let champ = duelPair.first {
            duelWins[w, default: 0] += 1
            kingRun = (w == champ.id) ? kingRun + 1 : 1
            king = players.first { $0.id == w }
            board.headline = "\(name(w)) wins"
            board.detail = kingRun > 1 ? "\(kingRun) wins in a row" : "Stays on to face the next challenger"
        } else { board.headline = "Nobody got it"; board.detail = "The champion stays on" }
        for p in players {
            if responders.contains(p.id) {
                let won = p.id == duelWinner
                screens[p.id] = PlayerScreen(mode: .wait, title: won ? "You win!" : "Next time", prompt: "Look at the TV.", good: won, score: scores[p.id])
            } else { screens[p.id] = PlayerScreen(mode: .info, title: "Duel", prompt: board.headline) }
        }
    }

    // MARK: Cover Me

    func setupCover() {
        verseIndex = (round - 1) % verses.count
        let w = words(verse.text)
        let pool = eligible(w).shuffled()
        let teams = Set(team.values).sorted()
        teamCorrect = [:]; targetFor = [:]; choicesFor = [:]
        let blankIdx = Array(pool.prefix(max(1, min(pool.count, 4))))
        guard !blankIdx.isEmpty else { finishGame(); return }
        setBoardVerse(hide: Set(blankIdx), glow: [])
        board.words = w.enumerated().map { TVWord(text: $0.element, state: blankIdx.contains($0.offset) ? .glow : .shown) }
        board.headline = "Cover for each other"
        board.detail = "Your phone shows a word your teammate is missing. Tell them!"
        for t in teams {
            let members = players.filter { team[$0.id] == t }
            for (i, p) in members.enumerated() {
                let mine = blankIdx[i % blankIdx.count]
                let next = members[(i + 1) % members.count]
                let theirs = blankIdx[((i + 1) % members.count) % blankIdx.count]
                targetFor[p.id] = core(w[mine])
                let blanked = w.enumerated().map { $0.offset == mine ? "[ ____ ]" : $0.element }.joined(separator: " ")
                var s = PlayerScreen(mode: .type, title: "Cover Me", prompt: "\(next.name) can't see “\(core(w[theirs]))”. Tell them, without just saying where it goes. Then fill in your own blank.", passage: blanked, speak: "")
                if p.level != .reader {
                    let all = (distractors(for: targetFor[p.id] ?? "", in: w, count: p.level.choiceCount - 1) + [targetFor[p.id] ?? ""]).shuffled()
                    choicesFor[p.id] = all; s.mode = .choose; s.choices = all
                }
                screens[p.id] = s
            }
        }
        updateCoverRows()
    }

    func teamName(_ t: Int) -> String { Set(team.values).count > 1 ? (t == 0 ? "Gold team" : "Blue team") : "The family" }

    func updateCoverRows() {
        board.rows = Set(team.values).sorted().map { t in
            let size = players.filter { team[$0.id] == t }.count
            let got = teamCorrect[t] ?? 0
            return TVRow(label: teamName(t), detail: "\(got) of \(size)", fraction: size == 0 ? 0 : Double(got) / Double(size), state: .active)
        }
    }

    func revealCover() {
        let teams = Set(team.values).sorted()
        updateCoverRows()
        let best = teams.map { teamCorrect[$0] ?? 0 }.max() ?? 0
        for t in teams {
            let got = teamCorrect[t] ?? 0, size = players.filter { team[$0.id] == t }.count
            if got == size { for p in players where team[p.id] == t { scores[p.id, default: 0] += 5 } }
            else if teams.count > 1, got == best, got > 0 { for p in players where team[p.id] == t { scores[p.id, default: 0] += 3 } }
        }
        board.rows = teams.map { t in
            let got = teamCorrect[t] ?? 0, size = players.filter { team[$0.id] == t }.count
            return TVRow(label: teamName(t), detail: "\(got) of \(size)" + (got == size ? " · perfect" : ""), fraction: size == 0 ? 0 : Double(got) / Double(size), state: got == best && got > 0 ? .good : .normal)
        }
        let w = words(verse.text)
        board.words = w.enumerated().map { TVWord(text: $0.element, state: .done) }
        board.headline = teams.count > 1 ? (teams.filter { (teamCorrect[$0] ?? 0) == best }.count > 1 ? "A tie" : "\(teamName(teams.first { (teamCorrect[$0] ?? 0) == best } ?? 0)) wins") : "Well covered"
        for p in players {
            let ok = answers[p.id] != nil && (screens[p.id]?.good ?? false)
            screens[p.id] = PlayerScreen(mode: .wait, title: ok ? "Nice" : "Time", prompt: "The answers are on the TV.", feedback: "Your word was “\(targetFor[p.id] ?? "")”.", good: ok, score: scores[p.id])
        }
    }

    // MARK: Last Word Standing

    func lwWordsOK() -> [String] { words(verse.text) }

    func setupLastWord() {
        lwOrder = players.shuffled().map(\.id); lwOut = []; lwTurn = 0; lwWord = 0; lwLap = 1
        lwSurvived = [:]
        board.headline = ""; board.detail = ""
        lwAsk()
    }

    func lwAlive() -> [UUID] { lwOrder.filter { !lwOut.contains($0) } }

    func lwSeconds(_ l: ReadingLevel) -> Double { l == .reader ? 15 : l == .learning ? 20 : 25 }

    func lwAsk() {
        let alive = lwAlive()
        let w = words(verse.text)
        guard alive.count > 1 || (players.count == 1 && !alive.isEmpty), lwWord < w.count else { reveal(); return }
        lwTurn = lwTurn % alive.count
        let pid = alive[lwTurn]
        guard let p = players.first(where: { $0.id == pid }) else { reveal(); return }
        responders = [pid]; answers = [:]; roundStart = Date()
        lwStep = UUID()
        let step = lwStep
        let secs = lwSeconds(p.level)
        board.deadline = Date().addingTimeInterval(secs)
        board.speaker = pid; board.answered = []
        board.words = w.enumerated().map { TVWord(text: $0.element, state: $0.offset < lwWord ? .done : ($0.offset == lwWord ? .glow : .hidden)) }
        board.headline = "\(name(pid)), what's the next word?"
        board.detail = "Lap \(lwLap) of 3 · \(alive.count) still in"
        board.rows = lwOrder.compactMap { id in players.first { $0.id == id } }.map { q in
            TVRow(label: label(q), detail: lwOut.contains(q.id) ? "out" : (q.id == pid ? "up now" : ""), state: lwOut.contains(q.id) ? .out : (q.id == pid ? .active : .normal))
        }
        let target = core(w[lwWord])
        let prev = lwWord > 0 ? w[max(0, lwWord - 3)..<lwWord].joined(separator: " ") : "(start of the verse)"
        for q in players {
            if q.id == pid {
                var s = PlayerScreen(mode: .type, title: "Your turn", prompt: "What comes next? You have \(Int(secs)) seconds.", passage: "… \(prev) ____", speak: "", placeholder: "Next word", action: "Go")
                if q.level != .reader {
                    var opts = Array(Set(w.map(core).filter { $0 != target && !$0.isEmpty })).shuffled().prefix(q.level.choiceCount - 1).map { $0 }
                    for extra in ["love", "faith", "light", "grace", "truth", "peace"] where opts.count < q.level.choiceCount - 1 && extra != target { opts.append(extra) }
                    let all = (opts + [target]).shuffled(); choicesFor[q.id] = all; s.mode = .choose; s.choices = all
                }
                screens[q.id] = s
            } else if lwOut.contains(q.id) {
                screens[q.id] = PlayerScreen(mode: .info, title: "You're out", prompt: "Can you still think of the next word? Say it quietly, then cheer on the others with reactions.", passage: "… \(prev) ____", score: scores[q.id])
            } else {
                screens[q.id] = PlayerScreen(mode: .info, title: "Watch", prompt: "\(p.name) is up. Get ready, you're next.")
            }
        }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(secs * 1_000_000_000))
            guard let self, self.lwStep == step, self.roundOpen, self.current == .lastWord else { return }
            self.lwMiss(pid, timedOut: true)
        }
    }

    func submitLast(_ a: Answer) {
        guard responders.contains(a.player), answers[a.player] == nil, let p = players.first(where: { $0.id == a.player }) else { return }
        answers[p.id] = a
        let w = words(verse.text)
        let target = core(w[min(lwWord, w.count - 1)])
        var ok = false
        if let i = a.index, let c = choicesFor[p.id], c.indices.contains(i) { ok = norm(c[i]) == norm(target) }
        else if let t = a.text { ok = norm(t) == norm(target) }
        if ok {
            award(true, p); scores[p.id, default: 0] -= 10 - 2   // a word is worth 2, not a full answer
            lwWord += 1
            lwTurn += 1
            if lwWord >= w.count {
                for id in lwAlive() { scores[id, default: 0] += 5; lwSurvived[id, default: 0] += 1 }
                if lwLap >= 3 || lwAlive().count <= 1 { reveal(); return }
                lwLap += 1; lwWord = 0
            }
            lwAsk()
        } else { lwMiss(p.id, timedOut: false) }
    }

    func lwMiss(_ id: UUID, timedOut: Bool) {
        note(id, ok: false)
        streak[id] = 0; GameSounds.play(.wrong)
        let alive = lwAlive()
        let idx = alive.firstIndex(of: id) ?? 0
        lwOut.insert(id)
        let out = players.first { $0.id == id }
        screens[id] = PlayerScreen(mode: .info, title: timedOut ? "Time's up" : "Not quite", prompt: "You're out. Cheer on the others.", feedback: "The word was “\(core(words(verse.text)[min(lwWord, words(verse.text).count - 1)]))”.", good: false, score: scores[id])
        board.detail = "\(out?.name ?? "A player") is out"
        let remaining = lwAlive()
        if remaining.count <= 1 { if let w = remaining.first { scores[w, default: 0] += 15 }; reveal(); return }
        lwTurn = idx % remaining.count
        lwAsk()
    }

    func revealLast() {
        lwStep = UUID()
        let w = words(verse.text)
        board.words = w.map { TVWord(text: $0, state: .done) }
        board.deadline = nil
        let alive = lwAlive()
        board.rows = lwOrder.compactMap { id in players.first { $0.id == id } }.map { q in
            TVRow(label: label(q), detail: lwOut.contains(q.id) ? "out" : "still standing", state: lwOut.contains(q.id) ? .out : .good)
        }
        board.headline = alive.count == 1 ? "\(name(alive[0])) is the last word standing" : "\(alive.count) players made it"
        board.detail = ""
        for p in players {
            let live = alive.contains(p.id)
            screens[p.id] = PlayerScreen(mode: .wait, title: live ? "You made it!" : "Good game", prompt: "Look at the TV.", good: live, score: scores[p.id])
        }
    }

    // MARK: Beat the Clock

    static let clockSeconds = 60.0

    func setupClock() {
        clockCount = [:]; clockTarget = [:]; clockChoices = [:]
        let token = roundToken
        board.deadline = Date().addingTimeInterval(Self.clockSeconds)
        board.headline = "Fill in as many as you can"; board.detail = ""
        let w = words(verse.text)
        board.words = w.map { TVWord(text: $0) }
        responders = players.map(\.id)
        for p in players { clockAsk(p) }
        updateClockRows()
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Self.clockSeconds * 1_000_000_000))
            guard let self, self.roundToken == token, self.roundOpen, self.current == .beatClock else { return }
            self.reveal()
        }
    }

    func clockAsk(_ p: Player, note: String? = nil, good: Bool? = nil) {
        let v = verses.randomElement() ?? verse
        let w = words(v.text)
        guard let unit = blankUnit(w, excluding: [], allowPair: false, singleStopRate: 0.1), let t = unit.first else { return }
        let target = core(w[t])
        clockTarget[p.id] = target
        let all = (distractors(for: target, in: w, count: max(1, p.level.choiceCount - 1)) + [target]).shuffled()
        clockChoices[p.id] = all
        let blanked = w.enumerated().map { $0.offset == t ? "[ ____ ]" : $0.element }.joined(separator: " ")
        screens[p.id] = PlayerScreen(mode: .choose, title: "\(clockCount[p.id] ?? 0) so far", prompt: v.ref, passage: blanked, choices: all, feedback: note, good: good, score: nil)
    }

    func updateClockRows() {
        let best = max(5, clockCount.values.max() ?? 0)
        board.rows = players.sorted { (clockCount[$0.id] ?? 0) > (clockCount[$1.id] ?? 0) }.map { p in
            TVRow(label: label(p), detail: "\(clockCount[p.id] ?? 0)", fraction: Double(clockCount[p.id] ?? 0) / Double(best), state: .active)
        }
    }

    func submitClock(_ a: Answer) {
        guard let p = players.first(where: { $0.id == a.player }), let c = clockChoices[p.id], let i = a.index, c.indices.contains(i) else { return }
        let hit = norm(c[i]) == norm(clockTarget[p.id] ?? "")
        note(p.id, ok: hit)
        if hit {
            clockCount[p.id, default: 0] += 1; scores[p.id, default: 0] += 2; if clockCount[p.id, default: 0] % 3 == 0 { meter += 1 }; credit(p); GameSounds.play(.right)
            updateClockRows()
            clockAsk(p, note: "Yes!", good: true)
        } else {
            GameSounds.play(.wrong)
            clockAsk(p, note: "Missed: it was “\(clockTarget[p.id] ?? "")”", good: false)
        }
    }

    func revealClock() {
        board.deadline = nil
        updateClockRows()
        let ranked = players.sorted { (clockCount[$0.id] ?? 0) > (clockCount[$1.id] ?? 0) }
        if let top = ranked.first, (clockCount[top.id] ?? 0) > 0 { scores[top.id, default: 0] += 10; board.headline = "\(name(top.id)) wins with \(clockCount[top.id] ?? 0)" }
        else { board.headline = "Time!" }
        board.rows = ranked.enumerated().map { i, p in TVRow(label: label(p), detail: "\(clockCount[p.id] ?? 0)", fraction: nil, state: i == 0 ? .good : .normal) }
        for p in players { screens[p.id] = PlayerScreen(mode: .wait, title: "Time!", prompt: "You got \(clockCount[p.id] ?? 0). Look at the TV.", score: scores[p.id]) }
    }

    /// Short awards for the end of the night, drawn from what actually happened.
    func makeAwards() -> [String] {
        var out: [String] = []
        if let (id, n) = fooled.max(by: { $0.value < $1.value }), n > 0 { out.append("\(name(id)): best faker, fooled \(n)") }
        if let (id, n) = duelWins.max(by: { $0.value < $1.value }), n > 0 { out.append("\(name(id)): duel champion, \(n) \(n == 1 ? "win" : "wins")") }
        if let (id, n) = lwSurvived.max(by: { $0.value < $1.value }), n > 0 { out.append("\(name(id)): last word standing") }
        if let (id, n) = clockCount.max(by: { $0.value < $1.value }), n > 0 { out.append("\(name(id)): fastest fingers, \(n) in a minute") }
        if let id = scores.max(by: { $0.value < $1.value })?.key, (scores[id] ?? 0) > 0, sawPoints { out.append("\(name(id)): top score, \(scores[id] ?? 0)") }
        return out
    }

    /// For the self-test: how often blanks are stop words, and how often they are two-word blanks.
    func blankStats(_ text: String) -> String {
        let w = words(text)
        var singles = 0, pairs = 0, stopOnly = 0, stopInPair = 0, clockStop = 0
        for _ in 0..<3000 {
            if let u = blankUnit(w, excluding: [], allowPair: true) {
                if u.count == 1 { singles += 1 } else { pairs += 1 }
                if u.allSatisfy({ isStop(w[$0]) }) { stopOnly += 1 }
                if u.count > 1, u.contains(where: { isStop(w[$0]) }) { stopInPair += 1 }
            }
            if let u = blankUnit(w, excluding: [], allowPair: false, singleStopRate: 0.1), isStop(w[u[0]]) { clockStop += 1 }
        }
        return "singles=\(singles) pairs=\(pairs) stopWordAlone=\(stopOnly) pairWithStop=\(stopInPair) clockStopShare=\(Double(clockStop) / 3000)"
    }

    // MARK: Text helpers

    func words(_ s: String) -> [String] { s.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init) }
    func core(_ w: String) -> String { w.lowercased().filter { $0.isLetter || $0 == "'" || $0 == "’" } }
    func norm(_ s: String) -> String { core(s.trimmingCharacters(in: .whitespacesAndNewlines)) }
    /// Little words that carry little meaning ("the", "of", "unto", "thou"). They are blanked rarely, and then with a neighbour.
    static let stop: Set<String> = [
        "a", "an", "the", "and", "or", "but", "nor", "of", "to", "in", "on", "at", "by", "for", "with", "from", "as", "is", "are", "was", "were",
        "be", "been", "am", "it", "its", "he", "him", "his", "she", "her", "they", "them", "their", "we", "us", "our", "you", "your", "i", "me", "my",
        "that", "this", "these", "those", "which", "who", "whom", "whose", "what", "not", "no", "so", "if", "then", "than", "do", "did", "does",
        "have", "has", "had", "will", "would", "shall", "should", "can", "could", "may", "might", "must", "all", "any", "there", "here", "when",
        "where", "how", "also", "into", "unto", "upon", "thou", "thee", "thy", "thine", "ye", "hath", "hast", "doth", "dost", "art", "wilt", "shalt",
        "saith", "yea", "nay", "let", "out", "up", "about", "over", "after", "before", "because", "even", "yet", "own"]
    func isStop(_ w: String) -> Bool { Self.stop.contains(core(w)) }

    /// Words worth asking about: not a stop word, at least three letters. Falls back to longer words if a verse has almost none.
    func eligible(_ w: [String]) -> [Int] {
        let content = w.indices.filter { !isStop(w[$0]) && core(w[$0]).count >= 3 }
        return content.count >= 2 ? content : w.indices.filter { core(w[$0]).count >= 4 }
    }

    /// The word or words to blank next. Meaningful words come first. A stop word is blanked now and then, and only together with the word
    /// next to it, and a meaningful word sometimes takes a neighbouring stop word along. `singleStopRate` lets quick games blank a lone
    /// stop word occasionally instead.
    func blankUnit(_ w: [String], excluding: Set<Int>, allowPair: Bool, singleStopRate: Double = 0) -> [Int]? {
        let free = w.indices.filter { !excluding.contains($0) && !core(w[$0]).isEmpty }
        let good = Set(eligible(w))
        let content = free.filter { good.contains($0) }
        let stops = free.filter { isStop(w[$0]) }
        func roll() -> Double { Double.random(in: 0..<1) }
        if !allowPair, singleStopRate > 0, !stops.isEmpty, roll() < singleStopRate, let s = stops.randomElement() { return [s] }
        let anchor: Int
        if allowPair, !stops.isEmpty, roll() < 0.12 || content.isEmpty { anchor = stops.randomElement()! }
        else if let c = content.randomElement() { anchor = c }
        else if let f = free.randomElement() { anchor = f }
        else { return nil }
        guard allowPair else { return [anchor] }
        let near = [anchor - 1, anchor + 1].filter { w.indices.contains($0) && !excluding.contains($0) && !core(w[$0]).isEmpty }
        if isStop(w[anchor]) {
            if let n = near.filter({ !isStop(w[$0]) }).randomElement() ?? near.randomElement() { return [anchor, n].sorted() }
        } else if roll() < 0.3, let n = near.filter({ isStop(w[$0]) }).randomElement() {
            return [anchor, n].sorted()
        }
        return [anchor]
    }

    /// Wrong choices that look like the right one: little words for a little word, meaningful words for a meaningful word.
    func distractors(for target: String, in w: [String], count: Int, fillers: [String] = ["love", "faith", "light", "grace", "truth", "peace", "heart", "word"]) -> [String] {
        let wantStop = Self.stop.contains(target)
        var pool = Array(Set(w.map(core).filter { $0 != target && !$0.isEmpty && Self.stop.contains($0) == wantStop && ($0.count >= 3 || wantStop) })).shuffled()
        let fill = wantStop ? ["and", "the", "unto", "with", "that", "for", "not", "but"] : fillers
        for f in fill.shuffled() where pool.count < count && f != target && !pool.contains(f) { pool.append(f) }
        return Array(pool.prefix(count))
    }

    /// The verse with the hidden words shown as blanks. The word group being asked about is one box.
    func blanked(_ w: [String], hidden: Set<Int>, asking unit: Set<Int>) -> String {
        var out: [String] = []
        for i in w.indices {
            if unit.contains(i) { if i == unit.min() { out.append("[ " + Array(repeating: "____", count: unit.count).joined(separator: " ") + " ]") } }
            else if hidden.contains(i) { out.append("____") }
            else { out.append(w[i]) }
        }
        return out.joined(separator: " ")
    }

    func chunkParts(_ w: [String], count: Int) -> [[String]] {
        let n = max(1, min(count, w.count)), size = Double(w.count) / Double(n)
        return (0..<n).map { i in Array(w[Int(Double(i) * size)..<Int(Double(i + 1) * size)]) }.filter { !$0.isEmpty }
    }

    func partIndex(of word: Int, parts: [[String]]) -> Int {
        var start = 0
        for (i, p) in parts.enumerated() { if word < start + p.count { return i }; start += p.count }
        return parts.count - 1
    }

    // MARK: Self-test (launch with -gameSelfTest)

    /// The right answer for a player in the current round. Used only by the self-test.
    func debugCorrect(for p: Player) -> Answer? {
        guard roundOpen, responders.contains(p.id) || (current?.isMore ?? false), let g = current else { return nil }
        if g.isMore { return debugMore(p, g) }
        if g == .fakeVerse || g == .remix {
            if stage == .write { return entries[p.id] == nil ? Answer(player: p.id, text: g == .fakeVerse ? "a surely fake phrase \(p.name)" : "my funny version \(p.name)") : nil }
            guard votes[p.id] == nil, let map = voteMap[p.id] else { return nil }
            let want = isFake ? map.firstIndex { optionList[$0].real } : map.indices.first
            return want.map { Answer(player: p.id, index: $0) }
        }
        if answers[p.id] != nil && g != .beatClock { return nil }
        switch g {
        case .blankOut:
            if let c = choicesFor[p.id], let i = c.firstIndex(where: { norm($0) == norm(target) }) { return Answer(player: p.id, index: i) }
            return Answer(player: p.id, text: target)
        case .scramble, .wordScramble:
            guard let t = tilesFor[p.id], let parts = perPlayerParts[p.id] else { return nil }
            var used = Set<Int>(); var order: [Int] = []
            for part in parts { if let i = t.indices.first(where: { t[$0] == part && !used.contains($0) }) { used.insert(i); order.append(i) } }
            return Answer(player: p.id, order: order)
        case .whereIsIt:
            if let c = choicesFor[p.id], let i = c.firstIndex(of: correctRef) { return Answer(player: p.id, index: i) }
            return nil
        case .chain: return Answer(player: p.id, done: true)
        case .sayIt: return Answer(player: p.id, index: 0)
        case .discuss, .fakeVerse, .remix: return nil
        case .duel:
            guard let t = tilesFor[p.id], let parts = perPlayerParts[p.id] else { return nil }
            var used = Set<Int>(); var order: [Int] = []
            for part in parts { if let i = t.indices.first(where: { t[$0] == part && !used.contains($0) }) { used.insert(i); order.append(i) } }
            return Answer(player: p.id, order: order)
        case .coverMe:
            if let c = choicesFor[p.id], let i = c.firstIndex(where: { norm($0) == norm(targetFor[p.id] ?? "") }) { return Answer(player: p.id, index: i) }
            return Answer(player: p.id, text: targetFor[p.id] ?? "")
        case .lastWord:
            let w = words(verse.text), target = core(w[min(lwWord, w.count - 1)])
            if let c = choicesFor[p.id], p.level != .reader, let i = c.firstIndex(where: { norm($0) == norm(target) }) { return Answer(player: p.id, index: i) }
            return Answer(player: p.id, text: target)
        case .beatClock:
            if let c = clockChoices[p.id], let i = c.firstIndex(where: { norm($0) == norm(clockTarget[p.id] ?? "") }) { return Answer(player: p.id, index: i) }
            return nil
        default: return nil
        }
    }

    static func selfTest() -> String {
        let e = GameEngine()
        let levels: [ReadingLevel] = [.reader, .reader, .learning, .reader, .listener, .learning]
        e.players = zip(["A", "B", "C", "D", "E", "F"], levels).map { Player(name: $0, level: $1) }
        e.verses = [GameVerse(id: "v1", ref: "Psalms 23:1", text: "The LORD is my shepherd; I shall not want."),
                    GameVerse(id: "v2", ref: "Proverbs 3:5", text: "Trust in the LORD with all thine heart; and lean not unto thine own understanding.")]
        e.plan = GameKind.allCases
        for g in GameKind.allCases { e.modes[g] = g == .discuss ? .off : .both }
        var credits = 0
        e.onCredit = { _, _ in credits += 1 }
        e.start()
        var steps = 0, wrong = 0, seen = Set<String>(), submissions = 0
        let classic: Set<GameKind> = [.blankOut, .scramble, .whereIsIt, .chain, .sayIt]
        while e.phase != .wrap && steps < 600 {
            steps += 1
            if let g = e.current { seen.insert(g.title) }
            var guardRail = 0
            var moved = true
            while moved && guardRail < 400 {
                moved = false; guardRail += 1
                for p in e.players {
                    if let a = e.debugCorrect(for: p) {
                        let before = e.scores[p.id] ?? 0
                        let g = e.current
                        e.submit(a); submissions += 1; moved = true
                        if let g, classic.contains(g), (e.scores[p.id] ?? 0) <= before { wrong += 1 }
                        if g == .beatClock, guardRail > 30 { moved = false }
                    }
                }
            }
            e.next()
        }
        let total = e.scores.values.reduce(0, +)
        return "phase=\(e.phase.rawValue) steps=\(steps) submissions=\(submissions) games=\(seen.count)/\(GameKind.allCases.count) wrongOrNoScore=\(wrong) totalScore=\(total) meter=\(e.meter)/\(e.meterGoal) credits=\(credits) memento=\(e.memento?.ref ?? "none") awards=\(e.awards.count)"
    }
}
