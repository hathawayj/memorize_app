import Foundation
import SwiftUI

/// The host's rules for a game night. One source of truth; phones and the TV only draw what it publishes.
@MainActor
final class GameEngine: ObservableObject {
    static let shared = GameEngine()

    enum Phase: String { case lobby, read, play, between, discuss, wrap }

    @Published var players: [Player] = []
    @Published var verses: [GameVerse] = []
    @Published var plan: [GameKind] = [.blankOut, .whereIsIt, .discuss]
    @Published var modes: [GameKind: ScoreMode] = [:]
    @Published private(set) var phase: Phase = .lobby
    @Published private(set) var board = TVBoard()
    @Published private(set) var screens: [UUID: PlayerScreen] = [:]
    @Published private(set) var scores: [UUID: Int] = [:]
    @Published private(set) var meter = 0
    @Published private(set) var meterGoal = 10
    @Published private(set) var current: GameKind?
    @Published private(set) var round = 0
    @Published private(set) var roundOpen = false
    @Published private(set) var memento: Memento?
    @Published var code = String(Int.random(in: 1000...9999))

    /// Called when a right answer should count as that person's review of the verse.
    var onCredit: ((Player, String) -> Void)?

    private var gameIndex = 0
    private var verseIndex = 0
    private var streak: [UUID: Int] = [:]
    private var credited = Set<String>()
    private var answers: [UUID: Answer] = [:]
    private var responders: [UUID] = []
    private var roundStart = Date()
    private var hidden: [Int] = []
    private var target = ""
    private var choicesFor: [UUID: [String]] = [:]
    private var tilesFor: [UUID: [String]] = [:]
    private var correctRef = ""
    private var discussOrder: [Player] = []
    private var sawPoints = false, sawMeter = false

    var verse: GameVerse { verses[min(verseIndex, max(0, verses.count - 1))] }
    var mode: ScoreMode { modes[current ?? .blankOut] ?? .team }
    func mode(for game: GameKind) -> ScoreMode { modes[game] ?? (game == .discuss ? .off : .team) }

    // MARK: Flow

    func reset() {
        phase = .lobby; current = nil; round = 0; roundOpen = false; memento = nil
        scores = [:]; meter = 0; streak = [:]; credited = []; board = TVBoard(); screens = [:]
        sawPoints = false; sawMeter = false
        for p in players { screens[p.id] = PlayerScreen(mode: .wait, title: "Waiting", prompt: "The game will start soon.") }
    }

    func start() {
        guard !players.isEmpty, !verses.isEmpty, !plan.isEmpty else { return }
        reset()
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

    /// The host's "Next".
    func next() {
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

    private func advanceGame() {
        gameIndex += 1
        guard gameIndex < plan.count else { wrap(); return }
        current = plan[gameIndex]; round = 0; hidden = []
        phase = current == .discuss ? .discuss : .play
        if current == .discuss { discussOrder = players.sorted { rank($0.level) < rank($1.level) } }
        nextRound()
    }

    private func rank(_ l: ReadingLevel) -> Int { l == .listener ? 0 : l == .learning ? 1 : 2 }

    func roundsFor(_ g: GameKind) -> Int {
        switch g {
        case .blankOut: min(4, max(1, eligible(words(verse.text)).count))
        case .scramble: 2
        case .whereIsIt: 3
        case .chain: chunkParts(words(verse.text), count: max(2, min(6, words(verse.text).count / 4))).count
        case .sayIt: max(1, players.count)
        case .discuss: 2
        }
    }

    private func nextRound() {
        guard let g = current else { return }
        round += 1
        if round > roundsFor(g) { finishGame(); return }
        roundOpen = g != .discuss
        answers = [:]; roundStart = Date()
        responders = players.map(\.id)
        board.answered = []; board.speaker = nil; board.reveal = false
        board.kicker = "\(g.title) · \(round) of \(roundsFor(g))"
        board.reference = verse.ref
        switch g {
        case .blankOut: setupBlank()
        case .scramble: setupScramble()
        case .whereIsIt: setupWhere()
        case .chain: setupChain()
        case .sayIt: setupSay()
        case .discuss: setupDiscuss()
        }
    }

    private func finishGame() {
        roundOpen = false
        if let g = current, g != .discuss { sawPoints = sawPoints || mode(for: g).showsScores; sawMeter = sawMeter || mode(for: g).showsMeter }
        if let g = current, mode(for: g).showsScores, g != .discuss {
            phase = .between
            board = TVBoard(kicker: "\(g.title) done", reference: verse.ref, headline: "Scores", detail: "")
            for p in players { screens[p.id] = PlayerScreen(mode: .info, title: "Round over", prompt: "Look at the TV.", score: scores[p.id] ?? 0) }
        } else { advanceGame() }
    }

    private func wrap() {
        phase = .wrap; roundOpen = false; current = nil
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
        guard roundOpen, responders.contains(a.player), answers[a.player] == nil, let p = players.first(where: { $0.id == a.player }), let g = current else { return }
        answers[p.id] = a
        let ok = evaluate(a, for: p, game: g)
        award(ok, p)
        board.answered.insert(p.id)
        var s = PlayerScreen(mode: .wait, title: ok ? "Yes!" : "Not quite", prompt: ok ? "Nice work." : "The answer is shown on the TV.", good: ok, score: mode.showsScores ? scores[p.id] : nil)
        if !ok, g != .sayIt { s.feedback = "It was: \(answerText(for: g))" }
        if g == .sayIt || g == .chain { s.prompt = ok ? "Thank you!" : "Good try. We'll practice it again." }
        screens[p.id] = s
        if answers.count >= responders.count { reveal() }
    }

    private func evaluate(_ a: Answer, for p: Player, game: GameKind) -> Bool {
        switch game {
        case .blankOut:
            if let i = a.index, let c = choicesFor[p.id], c.indices.contains(i) { return norm(c[i]) == norm(target) }
            if let t = a.text { return norm(t) == norm(target) }
            return false
        case .scramble:
            guard let o = a.order, let t = tilesFor[p.id], o.count == t.count, o.allSatisfy({ t.indices.contains($0) }) else { return false }
            return o.map { t[$0] }.joined(separator: " ") == (perPlayerParts[p.id] ?? []).joined(separator: " ")
        case .whereIsIt:
            if let i = a.index, let c = choicesFor[p.id], c.indices.contains(i) { return c[i] == correctRef }
            return false
        case .chain: return a.done == true
        case .sayIt: return a.index == 0
        case .discuss: return false
        }
    }

    private func award(_ ok: Bool, _ p: Player) {
        guard ok else { streak[p.id] = 0; return }
        let run = (streak[p.id] ?? 0) + 1
        streak[p.id] = run
        let quick = Double(p.level.speedCap) * max(0, 1 - Date().timeIntervalSince(roundStart) / 20)
        scores[p.id, default: 0] += 10 + min(3, run - 1) * 2 + Int(quick.rounded())
        meter += 1
        credit(p)
    }

    private func credit(_ p: Player) {
        guard current != .chain else { return }
        let key = "\(p.id)|\(verse.id)"
        if credited.insert(key).inserted { onCredit?(p, verse.id) }
    }

    private func answerText(for g: GameKind) -> String {
        switch g {
        case .blankOut: target
        case .whereIsIt: correctRef
        case .scramble: verse.text
        default: ""
        }
    }

    func reveal() {
        guard roundOpen else { return }
        roundOpen = false
        board.reveal = true
        if let g = current {
            switch g {
            case .blankOut: board.words = words(verse.text).enumerated().map { TVWord(text: $0.element, state: $0.offset == hiddenTarget ? .done : (hidden.contains($0.offset) ? .hidden : .shown)) }
                board.detail = target
            case .whereIsIt: board.detail = correctRef
            case .scramble: board.words = words(verse.text).map { TVWord(text: $0, state: .done) }
            case .sayIt: board.words = words(verse.text).map { TVWord(text: $0, state: .done) }
            case .chain:
                let parts = chunkParts(words(verse.text), count: max(2, min(6, words(verse.text).count / 4)))
                board.words = words(verse.text).enumerated().map { TVWord(text: $0.element, state: partIndex(of: $0.offset, parts: parts) <= round - 1 ? .done : .shown) }
            case .discuss: break
            }
        }
        for p in players where answers[p.id] == nil && responders.contains(p.id) {
            screens[p.id] = PlayerScreen(mode: .wait, title: "Time", prompt: "The answer is on the TV.", feedback: current.map { "It was: \(answerText(for: $0))" })
        }
        if current == .chain {
            if round >= roundsFor(.chain) { for p in players { creditAll(p) } }
            Task { try? await Task.sleep(nanoseconds: 900_000_000); if self.phase == .play, self.current == .chain, !self.roundOpen { self.next() } }
        }
    }

    private func creditAll(_ p: Player) {
        let key = "\(p.id)|\(verse.id)"
        if credited.insert(key).inserted { onCredit?(p, verse.id) }
    }

    // MARK: Questions

    private var hiddenTarget = -1

    private func setupBlank() {
        let w = words(verse.text)
        let pool = eligible(w).filter { !hidden.contains($0) }
        guard let t = pool.randomElement() else { finishGame(); return }
        hidden.append(t); hiddenTarget = t
        target = core(w[t])
        board.words = w.enumerated().map { TVWord(text: $0.element, state: $0.offset == t ? .glow : (hidden.contains($0.offset) ? .hidden : .shown)) }
        board.detail = ""; board.reveal = false; board.headline = "What is the missing word?"
        choicesFor = [:]
        for p in players {
            let blanked = w.enumerated().map { hidden.contains($0.offset) ? ($0.offset == t ? "[ ____ ]" : "____") : $0.element }.joined(separator: " ")
            var s = PlayerScreen(mode: .type, title: "Blank Out", prompt: "Type the missing word.", passage: blanked, speak: blanked.replacingOccurrences(of: "____", with: "blank"))
            if p.level != .reader {
                var opts = Array(Set(w.map(core).filter { $0.count >= 3 && $0 != target })).shuffled().prefix(p.level.choiceCount - 1).map { $0 }
                for extra in ["love", "faith", "light", "grace", "truth", "peace"] where opts.count < p.level.choiceCount - 1 && extra != target { opts.append(extra) }
                let all = (opts + [target]).shuffled()
                choicesFor[p.id] = all
                s.mode = .choose; s.choices = all; s.prompt = "Tap the missing word."
            }
            screens[p.id] = s
        }
    }

    private func setupScramble() {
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
    private var perPlayerParts: [UUID: [String]] = [:]

    private func setupWhere() {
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

    private func setupChain() {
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

    private func setupSay() {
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

    private func setupDiscuss() {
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

    // MARK: Text helpers

    func words(_ s: String) -> [String] { s.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init) }
    private func core(_ w: String) -> String { w.lowercased().filter { $0.isLetter || $0 == "'" || $0 == "’" } }
    private func norm(_ s: String) -> String { core(s.trimmingCharacters(in: .whitespacesAndNewlines)) }
    private func eligible(_ w: [String]) -> [Int] { w.indices.filter { core(w[$0]).count >= 4 } }

    func chunkParts(_ w: [String], count: Int) -> [[String]] {
        let n = max(1, min(count, w.count)), size = Double(w.count) / Double(n)
        return (0..<n).map { i in Array(w[Int(Double(i) * size)..<Int(Double(i + 1) * size)]) }.filter { !$0.isEmpty }
    }

    private func partIndex(of word: Int, parts: [[String]]) -> Int {
        var start = 0
        for (i, p) in parts.enumerated() { if word < start + p.count { return i }; start += p.count }
        return parts.count - 1
    }

    // MARK: Self-test (launch with -gameSelfTest)

    /// The right answer for a player in the current round. Used only by the self-test.
    func debugCorrect(for p: Player) -> Answer? {
        guard roundOpen, responders.contains(p.id), let g = current else { return nil }
        switch g {
        case .blankOut:
            if let c = choicesFor[p.id], let i = c.firstIndex(where: { norm($0) == norm(target) }) { return Answer(player: p.id, index: i) }
            return Answer(player: p.id, text: target)
        case .scramble:
            guard let t = tilesFor[p.id], let parts = perPlayerParts[p.id] else { return nil }
            var used = Set<Int>(); var order: [Int] = []
            for part in parts { if let i = t.indices.first(where: { t[$0] == part && !used.contains($0) }) { used.insert(i); order.append(i) } }
            return Answer(player: p.id, order: order)
        case .whereIsIt:
            if let c = choicesFor[p.id], let i = c.firstIndex(of: correctRef) { return Answer(player: p.id, index: i) }
            return nil
        case .chain: return Answer(player: p.id, done: true)
        case .sayIt: return Answer(player: p.id, index: 0)
        case .discuss: return nil
        }
    }

    static func selfTest() -> String {
        let e = GameEngine()
        e.players = [Player(name: "A", level: .reader), Player(name: "B", level: .learning), Player(name: "C", level: .listener)]
        e.verses = [GameVerse(id: "v1", ref: "Psalms 23:1", text: "The LORD is my shepherd; I shall not want."),
                    GameVerse(id: "v2", ref: "Proverbs 3:5", text: "Trust in the LORD with all thine heart; and lean not unto thine own understanding.")]
        e.plan = GameKind.allCases
        for g in GameKind.allCases { e.modes[g] = g == .discuss ? .off : .both }
        var credits = 0
        e.onCredit = { _, _ in credits += 1 }
        e.start()
        var steps = 0, wrong = 0, seen = Set<String>()
        while e.phase != .wrap && steps < 400 {
            steps += 1
            if let g = e.current { seen.insert(g.title) }
            for p in e.players { if let a = e.debugCorrect(for: p) { let before = e.scores[p.id] ?? 0; e.submit(a); if (e.scores[p.id] ?? 0) <= before { wrong += 1 } } }
            e.next()
        }
        let total = e.scores.values.reduce(0, +)
        return "phase=\(e.phase.rawValue) steps=\(steps) games=\(seen.sorted().joined(separator: ",")) wrongOrNoScore=\(wrong) totalScore=\(total) meter=\(e.meter)/\(e.meterGoal) credits=\(credits) memento=\(e.memento?.ref ?? "none")"
    }
}
