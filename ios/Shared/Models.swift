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
    /// Unix seconds of the last local change. Used to merge edits from several devices.
    var updatedAt: Double = 0
    /// How this card came into the box, in words ("Library", "Recommended set", "Recommended chapter", "Shared with me"). Nil for cards added before this was tracked.
    var source: String?
    /// Unix seconds when it was added.
    var addedAt: Double?

    init(id: String, ref: String, bookName: String, chapter: Int, number: Int, edition: String, text: String, start: Int,
         studies: [Int] = []) {
        self.id = id; self.ref = ref; self.bookName = bookName; self.chapter = chapter; self.number = number
        self.edition = edition; self.text = text; self.start = start; self.studies = studies
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        ref = try c.decode(String.self, forKey: .ref)
        bookName = try c.decode(String.self, forKey: .bookName)
        chapter = try c.decode(Int.self, forKey: .chapter)
        number = try c.decode(Int.self, forKey: .number)
        edition = try c.decode(String.self, forKey: .edition)
        text = try c.decode(String.self, forKey: .text)
        start = try c.decode(Int.self, forKey: .start)
        studies = try c.decodeIfPresent([Int].self, forKey: .studies) ?? []
        ratings = try c.decodeIfPresent([String: String].self, forKey: .ratings) ?? [:]
        retry = try c.decodeIfPresent(Int.self, forKey: .retry)
        updatedAt = try c.decodeIfPresent(Double.self, forKey: .updatedAt) ?? 0
        source = try c.decodeIfPresent(String.self, forKey: .source)
        addedAt = try c.decodeIfPresent(Double.self, forKey: .addedAt)
    }

    var stock: Stock { Stock(studyDays: studies.count) }
    func isDue(on day: Int) -> Bool { Schedule.phase(start: start, today: day) != nil || retry == day }
    func studied(on day: Int) -> Bool { studies.contains(day) }
    var withoutStamp: Card { var copy = self; copy.updatedAt = 0; return copy }
    var lastRating: String? { ratings.keys.compactMap { Int($0) }.max().flatMap { ratings[String($0)] } }
}

/// A box or hand this profile has shared through iCloud.
struct OwnedShare: Codable, Identifiable, Hashable {
    var id: String              // CloudKit record name
    var level: String           // week, box or progress
    var label: String           // who it was made for, as typed by the owner
    var live: Bool              // "Always share my week": republished whenever practice changes
}

struct Profile: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var cards: [Card] = []
    var handIndex = 0
    var handDay = 0
    var updatedAt: Double = 0
    /// Removed card ids with the time they were removed, so a removal wins over an older copy on another device.
    var removed: [String: Double] = [:]
    var shares: [OwnedShare] = []
    /// Shares the owner stopped, so a copy of the profile from another device or iCloud can't bring them back.
    var removedShares: [String] = []
    /// A practice box with simulated history, so someone can see how the app fills. Never synced, shared, or played with.
    var isExample = false

    init(id: UUID = UUID(), name: String, cards: [Card] = []) {
        self.id = id; self.name = name; self.cards = cards
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        cards = try c.decode([Card].self, forKey: .cards)
        handIndex = try c.decodeIfPresent(Int.self, forKey: .handIndex) ?? 0
        handDay = try c.decodeIfPresent(Int.self, forKey: .handDay) ?? 0
        updatedAt = try c.decodeIfPresent(Double.self, forKey: .updatedAt) ?? 0
        removed = try c.decodeIfPresent([String: Double].self, forKey: .removed) ?? [:]
        shares = try c.decodeIfPresent([OwnedShare].self, forKey: .shares) ?? []
        removedShares = try c.decodeIfPresent([String].self, forKey: .removedShares) ?? []
        isExample = try c.decodeIfPresent(Bool.self, forKey: .isExample) ?? false
    }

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
    var reminderEnabled = false
    /// Minutes after midnight, local time.
    var reminderMinutes = 9 * 60

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        appearance = try c.decodeIfPresent(Appearance.self, forKey: .appearance) ?? .system
        reminderEnabled = try c.decodeIfPresent(Bool.self, forKey: .reminderEnabled) ?? false
        reminderMinutes = try c.decodeIfPresent(Int.self, forKey: .reminderMinutes) ?? 9 * 60
    }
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


// MARK: Merging edits from several devices

extension Profile {
    /// Combines this device's copy with another device's. Cards are matched by id; the newer edit wins,
    /// study days are never lost, and a removal beats any older copy of the card.
    func merged(with other: Profile) -> Profile {
        var result = updatedAt >= other.updatedAt ? self : other
        var removed = self.removed.merging(other.removed) { max($0, $1) }
        var byID: [String: Card] = [:]
        for card in cards + other.cards {
            if let existing = byID[card.id] {
                var winner = card.updatedAt > existing.updatedAt ? card : existing
                winner.studies = Array(Set(existing.studies).union(card.studies)).sorted()
                winner.ratings = existing.ratings.merging(card.ratings) { a, _ in a }
                winner.retry = [existing.retry, card.retry].compactMap { $0 }.max()
                byID[card.id] = winner
            } else { byID[card.id] = card }
        }
        for (id, card) in byID { if let t = removed[id], t >= card.updatedAt { byID[id] = nil } }
        removed = removed.filter { byID[$0.key] == nil }
        // Keep the order of whichever side owns the profile, then append anything new.
        var ordered: [Card] = []
        var seen = Set<String>()
        for card in result.cards + cards + other.cards where byID[card.id] != nil && !seen.contains(card.id) {
            ordered.append(byID[card.id]!); seen.insert(card.id)
        }
        result.cards = ordered
        result.removed = removed
        // Position in the hand and the share list belong to this device.
        result.handIndex = handIndex; result.handDay = handDay
        let gone = Set(removedShares).union(other.removedShares)
        var seenShares = Set<String>()
        result.shares = (shares + other.shares).filter { !gone.contains($0.id) && seenShares.insert($0.id).inserted }
        result.removedShares = Array(gone).sorted()
        result.updatedAt = max(updatedAt, other.updatedAt)
        return result
    }
}

extension AppState {
    /// Marks cards and profiles that changed since `old`, so merges know which edit is newer.
    mutating func stampChanges(from old: AppState, now: Double = Date().timeIntervalSince1970) {
        for i in profiles.indices {
            guard let before = old.profiles.first(where: { $0.id == profiles[i].id }) else {
                profiles[i].updatedAt = now
                for j in profiles[i].cards.indices where profiles[i].cards[j].updatedAt == 0 { profiles[i].cards[j].updatedAt = now }
                continue
            }
            var changed = before.name != profiles[i].name || before.shares != profiles[i].shares
            let oldByID = Dictionary(uniqueKeysWithValues: before.cards.map { ($0.id, $0) })
            for j in profiles[i].cards.indices {
                let card = profiles[i].cards[j]
                if let prior = oldByID[card.id] {
                    if prior.withoutStamp != card.withoutStamp { profiles[i].cards[j].updatedAt = now; changed = true }
                } else { profiles[i].cards[j].updatedAt = now; changed = true }
            }
            let now_ids = Set(profiles[i].cards.map(\.id))
            for id in oldByID.keys where !now_ids.contains(id) { profiles[i].removed[id] = now; changed = true }
            if changed { profiles[i].updatedAt = now }
        }
    }
}
