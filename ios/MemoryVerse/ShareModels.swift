import Foundation

enum ShareLevel: String, CaseIterable, Identifiable, Codable {
    case week, box, progress
    var id: String { rawValue }
    var title: String {
        switch self { case .week: "Share my week"; case .box: "Share my box"; case .progress: "Share my box and progress" }
    }
    var noun: String {
        switch self { case .week: "weekly hand"; case .box: "card box"; case .progress: "box and progress" }
    }
}

struct SharedCard: Codable, Hashable, Identifiable {
    var id: String
    var ref: String
    var bookName: String
    var chapter: Int
    var number: Int
    var edition: String
    var text: String
    /// Only present when the owner chose "box and progress".
    var start: Int?
    var studies: [Int]?
}

/// What a recipient receives: a read-only copy that the owner can refresh or revoke.
struct SharedSnapshot: Codable {
    var version = 1
    var level: String
    var ownerName: String
    var day: Int
    var cards: [SharedCard]

    static func make(profile: Profile, level: ShareLevel, day: Int) -> SharedSnapshot {
        let monday = Schedule.monday(of: day)
        let chosen = level == .week ? profile.cards.filter { $0.studies.contains { $0 >= monday && $0 <= day } } : profile.cards
        let cards = chosen.map { c in
            SharedCard(id: c.id, ref: c.ref, bookName: c.bookName, chapter: c.chapter, number: c.number, edition: c.edition, text: c.text,
                       start: level == .progress ? c.start : nil, studies: level == .progress ? c.studies : nil)
        }
        return SharedSnapshot(level: level.rawValue, ownerName: profile.name, day: day, cards: cards)
    }

    /// The sentence shown before sharing, in plain words.
    static func summary(level: ShareLevel, count: Int) -> String {
        let n = "\(count) \(count == 1 ? "verse" : "verses")"
        switch level {
        case .week: return "They will see \(n) you practiced this week, with the scripture text. No start dates or study history."
        case .box: return "They will see \(n) from your box, with the scripture text. No start dates or study history. They can file their own copy."
        case .progress: return "They will see \(n) from your box, plus the day you started each one and every day you studied it."
        }
    }
}

struct ReceivedShare: Identifiable, Hashable {
    var id: String
    var snapshot: SharedSnapshot
    var updated: Date
    var level: ShareLevel { ShareLevel(rawValue: snapshot.level) ?? .box }
    var ownerName: String { snapshot.ownerName }
    static func == (a: ReceivedShare, b: ReceivedShare) -> Bool { a.id == b.id && a.updated == b.updated }
    func hash(into h: inout Hasher) { h.combine(id) }
}
