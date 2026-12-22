import Foundation
import UIKit

/// A sample of what the TV shows for each game, drawn with the real board view so the picture is always true.
enum TVPreviews {
    private static func words(_ s: String, _ states: [Int: TVWord.State] = [:]) -> [TVWord] {
        s.split(separator: " ").enumerated().map { TVWord(text: String($0.element), state: states[$0.offset] ?? .shown) }
    }
    private static let psalm = "The LORD is my shepherd; I shall not want."
    private static let john = "For God so loved the world, that he gave his only begotten Son."

    static func state(for id: String) -> TVState {
        var b = TVBoard(kicker: "", reference: "Psalms 23:1")
        switch id {
        case "blankOut": b.kicker = "Blank Out · 1 of 4"; b.words = words(psalm, [3: .glow, 5: .hidden]); b.headline = "Fill in the missing words"
        case "beatClock": b.kicker = "Beat the Clock"; b.words = words(psalm, [3: .glow]); b.headline = "Fill in as many as you can"; b.deadline = Date().addingTimeInterval(38)
        case "lastWord": b.kicker = "Last Word Standing"; b.words = words(psalm, [4: .glow]); b.headline = "Whose word is next?"
            b.rows = [TVRow(label: "🦊 Josh", detail: "still in", state: .active), TVRow(label: "🐼 Ava", detail: "still in", state: .active), TVRow(label: "🦁 Sam", detail: "out", state: .out)]
        case "jumble": b.kicker = "Letter Jumble · 2 of 4"; b.words = words(psalm, [3: .jumbled]); b.words[3].text = "dpehhser"; b.headline = "Unscramble the word"
        case "scramble": b.kicker = "Scramble · 1 of 2"; b.words = words(psalm, Dictionary(uniqueKeysWithValues: (0..<9).map { ($0, TVWord.State.hidden) })); b.headline = "Put the pieces in order"; b.detail = "3 of 4 players are done"
        case "wordScramble": b.kicker = "Word Scramble · 1 of 3"; b.words = words(john, Dictionary(uniqueKeysWithValues: (0..<7).map { ($0, TVWord.State.hidden) })); b.headline = "Every word is a tile"
        case "chain": b.kicker = "Chain Recite · 2 of 4"; b.words = words(john, [0: .done, 1: .done, 2: .done, 3: .done, 4: .done]); b.headline = "Say your part, then pass it on"
        case "bracket": b.kicker = "Top Verse Bracket · 1 of 3"; b.headline = "Which verse do you like more?"; b.detail = "Vote on your phone"
            b.options = [TVOption(text: "Psalms 23:1: The LORD is my shepherd"), TVOption(text: "John 3:16: For God so loved the world")]
        case "whereIsIt": b.kicker = "Where Is It? · 1 of 3"; b.reference = ""; b.words = words(john); b.headline = "Which book is this from?"
        case "archaic": b.kicker = "Archaic Words · 1 of 3"; b.reference = "Matthew 19:14"; b.headline = "What does “suffer” mean?"; b.detail = "Write a fake meaning. Fool your friends."
        case "fakeFact": b.kicker = "Fake Fact · 2 of 3"; b.reference = "Genesis 8:4"; b.headline = "Noah's ark came to rest on the mountains of ____."; b.detail = "Write a fake answer. Fool your friends."
        case "ark": b.kicker = "Ark Escape · 3 of 8"; b.reference = ""; b.headline = "What is the missing word?"; b.words = words(psalm, [3: .glow]); b.detail = "3 aboard"
            b.rows = [TVRow(label: "🦊 Josh", detail: "❤️❤️❤️", state: .active), TVRow(label: "🐼 Ava", detail: "❤️❤️🌊", state: .active), TVRow(label: "🦁 Sam", detail: "❤️🌊🌊", state: .active), TVRow(label: "🐸 Mia", detail: "🌊🌊🌊", state: .out)]
        case "discuss": b.kicker = "Discuss"; b.words = words(john); b.headline = "What does this verse mean to you?"
        case "fakeVerse": b.kicker = "Fake Verse · 1 of 3"; b.words = words(psalm, [3: .hidden, 4: .hidden, 5: .hidden]); b.headline = "Which one is real?"; b.detail = "Vote on your phone"
            b.options = [TVOption(text: "is my shepherd; I"), TVOption(text: "is my guide, and I"), TVOption(text: "is my keeper; I")]
        case "remix": b.kicker = "Say It Your Way · 1 of 2"; b.words = words(psalm); b.headline = "As a weather forecast"; b.detail = "Write the verse in that voice"
        case "quip": b.kicker = "Verse Quip · 1 of 3"; b.reference = ""; b.headline = "A text message Jonah sent from inside the fish"; b.detail = "Everyone is writing. Keep it kind."
        case "findFaker": b.kicker = "Find the Faker · 1 of 2"; b.headline = "Who is the faker?"; b.detail = "Vote on your phone"
            b.rows = [TVRow(label: "🦊 Josh", detail: "“sheep”"), TVRow(label: "🐼 Ava", detail: "“shepherd”"), TVRow(label: "🦁 Sam", detail: "“green”")]
        case "drawVerse": b.kicker = "Draw the Verse"; b.reference = ""; b.headline = "Which verse is this?"; b.detail = "Drawn by Ava"
        case "coverMe": b.kicker = "Cover Me · 1 of 3"; b.words = words(psalm, [3: .hidden]); b.headline = "Help your teammates"
            b.rows = [TVRow(label: "Team Sun", detail: "2 of 3", fraction: 0.66), TVRow(label: "Team Moon", detail: "1 of 3", fraction: 0.33)]
        case "duel": b.kicker = "Verse Duel · 1 of 3"; b.words = words(psalm, Dictionary(uniqueKeysWithValues: (0..<9).map { ($0, TVWord.State.hidden) })); b.headline = "Josh vs Ava"; b.detail = "First to rebuild it wins"
        case "noSay": b.kicker = "Say It Without Saying It · 1 of 3"; b.reference = ""; b.headline = "“A dinner plan when you can't see a way”"; b.detail = "Which verse is it?"
        case "talk": b.kicker = "Two-Minute Talk · 1 of 3"; b.words = words(psalm); b.headline = "Ava gives a talk on Psalms 23:1"; b.detail = "Slide 2 of 3: A very confused sheep"; b.deadline = Date().addingTimeInterval(41)
        case "sayIt": b.kicker = "Say It · 1 of 2"; b.words = words(psalm); b.headline = "Josh, say it from memory"
        default: b.headline = id
        }
        if id == "drawVerse" { b.drawing = sampleDrawing }
        var s = TVState(phase: .board, playing: true, code: "4821")
        s.board = b
        s.verseRef = b.reference; s.verseText = psalm
        return s
    }

    /// A small hand-drawn looking picture: a shepherd's crook, a sheep and some grass.
    static var sampleDrawing: Data? {
        UIGraphicsImageRenderer(size: CGSize(width: 480, height: 360)).image { c in
            UIColor.white.setFill(); c.fill(CGRect(x: 0, y: 0, width: 480, height: 360))
            let g = c.cgContext
            g.setStrokeColor(UIColor.black.cgColor); g.setLineWidth(6); g.setLineCap(.round); g.setLineJoin(.round)
            g.beginPath(); g.move(to: CGPoint(x: 90, y: 330)); g.addLine(to: CGPoint(x: 90, y: 80)); g.addCurve(to: CGPoint(x: 160, y: 60), control1: CGPoint(x: 90, y: 20), control2: CGPoint(x: 150, y: 20)); g.strokePath()
            for (cx, cy) in [(260.0, 230.0), (300.0, 210.0), (340.0, 230.0), (300.0, 250.0)] { g.strokeEllipse(in: CGRect(x: cx - 36, y: cy - 30, width: 72, height: 60)) }
            g.strokeEllipse(in: CGRect(x: 360, y: 215, width: 44, height: 38))
            for x in [270.0, 330.0] { g.beginPath(); g.move(to: CGPoint(x: x, y: 275)); g.addLine(to: CGPoint(x: x, y: 315)); g.strokePath() }
            g.setStrokeColor(UIColor(red: 0.2, green: 0.5, blue: 0.2, alpha: 1).cgColor)
            for x in stride(from: 20.0, to: 460.0, by: 28.0) { g.beginPath(); g.move(to: CGPoint(x: x, y: 335)); g.addLine(to: CGPoint(x: x + 6, y: 312)); g.strokePath() }
        }.pngData()
    }
}
