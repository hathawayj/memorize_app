import SwiftUI
import Combine

enum AppTab: String { case hand, box, quiz, family, library }

@MainActor
final class AppModel: ObservableObject {
    @Published var state: AppState {
        didSet {
            // Assigning inside didSet re-enters it, so the stamped copy is written under a guard.
            if stamping { return }
            if !applyingRemote {
                var stamped = state
                stamped.stampChanges(from: oldValue)
                stamping = true
                state = stamped
                stamping = false
                CloudSync.shared.scheduleSync()
            }
            Persistence.save(state)
            scheduleReminders()
        }
    }
    private var applyingRemote = false
    private var stamping = false
    private var reminderTask: Task<Void, Never>?
    @Published var day = Schedule.calendarDay()
    @Published var tab: AppTab = .hand
    /// Set by the Box's "Practice" button to open the Hand on a specific card.
    let packs = PackLibrary()
    /// True while the Library is showing a book, chapter or verses, so the app header gives way to the navigation bar.
    @Published var libraryDeep = false
    /// Files handed to the app (Open in, or the test hook) waiting for Add scripture to read them.
    @Published var pendingImport: [URL] = []

    private var packsWatcher: AnyCancellable?

    init() {
        state = Persistence.load()
        // The pack list is a nested object; pass its changes on so every screen reading model.packs redraws.
        packsWatcher = packs.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
    }

    var profile: Profile {
        get { state.active }
        set { state.active = newValue }
    }
    var cards: [Card] { profile.cards }
    var hand: [Card] { profile.hand(on: day) }

    var handIndex: Int {
        let due = hand
        guard !due.isEmpty else { return 0 }
        return profile.handDay == day ? min(max(profile.handIndex, 0), due.count - 1) : 0
    }

    func setHandIndex(_ index: Int) {
        profile.handIndex = index
        profile.handDay = day
    }

    /// Re-read the shared file (the widget may have changed it) and roll the date.
    func refresh() {
        state = Persistence.load()
        day = Schedule.calendarDay()
    }

    func countReview(_ card: Card, advance: Bool = false) {
        state.countReview(cardID: card.id, day: day, advance: advance)
    }

    /// A right answer in the family game counts as that person's review for today.
    func credit(profile id: UUID, cardID: String) {
        guard let i = state.profiles.firstIndex(where: { $0.id == id }),
              let j = state.profiles[i].cards.firstIndex(where: { $0.id == cardID }),
              !state.profiles[i].cards[j].studied(on: day) else { return }
        state.profiles[i].cards[j].studies.append(day)
    }

    func rate(_ card: Card, _ value: String) {
        var p = profile
        guard let i = p.cards.firstIndex(where: { $0.id == card.id }) else { return }
        p.cards[i].ratings[String(day)] = value
        if value == "Needs work" { p.cards[i].retry = day + 1 }
        else if p.cards[i].retry == day + 1 { p.cards[i].retry = nil }
        profile = p
    }

    func card(_ id: String) -> Card? { cards.first { $0.id == id } }

    func updateProfile(_ change: (inout Profile) -> Void) {
        var p = profile
        change(&p)
        profile = p
    }

    /// Merges a profile that arrived from iCloud. Not stamped as a local edit, so it is not uploaded again.
    func applyRemote(_ remote: Profile) {
        applyingRemote = true
        defer { applyingRemote = false }
        var s = state
        let pristine = s.profiles.count == 1 && s.profiles[0].cards.isEmpty && s.profiles[0].updatedAt == 0
        if let i = s.profiles.firstIndex(where: { $0.id == remote.id }) {
            s.profiles[i] = s.profiles[i].merged(with: remote)
        } else if pristine {
            // A fresh install picks up the profile that already lives in iCloud instead of keeping an empty one.
            s.profiles = [remote]
            s.activeID = remote.id
        } else {
            s.profiles.append(remote)
        }
        state = s
    }

    private func scheduleReminders() {
        reminderTask?.cancel()
        let snapshot = state
        reminderTask = Task {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            await Reminders.reschedule(snapshot)
        }
    }

    /// Copies verses someone shared into this profile's box, filed one per free day starting today.
    func addShared(_ shared: [SharedCard]) {
        var p = profile
        var taken = Set(p.cards.map(\.start))
        var existing = Set(p.cards.map(\.id))
        var start = day
        for s in shared where !existing.contains(s.id) {
            while taken.contains(start) { start += 1 }
            var card = Card(id: s.id, ref: s.ref, bookName: s.bookName, chapter: s.chapter, number: s.number, edition: s.edition, text: s.text, start: start)
            card.source = "Shared with me"; card.addedAt = Date().timeIntervalSince1970
            p.cards.append(card)
            taken.insert(start); existing.insert(s.id); start += 1
        }
        profile = p
    }

    /// Files cards one per free day, starting today.
    func add(_ verses: [(Pack, PackBook, PackVerse)], source: String = "Library") -> [Card] {
        var p = profile
        var taken = Set(p.cards.map(\.start))
        var existing = Set(p.cards.map(\.id))
        var start = day
        var added: [Card] = []
        for (pack, book, verse) in verses {
            let candidate = pack.card(book: book, verse: verse, start: 0)
            if existing.contains(candidate.id) { continue }
            while taken.contains(start) { start += 1 }
            var card = candidate
            card.start = start
            card.source = source; card.addedAt = Date().timeIntervalSince1970
            taken.insert(start); existing.insert(card.id)
            added.append(card)
            start += 1
        }
        p.cards += added
        profile = p
        return added
    }

    /// Returns false when another card already starts that day.
    func move(_ card: Card, toStart start: Int) -> Bool {
        var p = profile
        guard !p.cards.contains(where: { $0.id != card.id && $0.start == start }),
              let i = p.cards.firstIndex(where: { $0.id == card.id }) else { return false }
        p.cards[i].start = start
        p.cards[i].studies.removeAll { $0 < start }
        profile = p
        return true
    }

    func remove(_ card: Card) {
        var p = profile
        p.cards.removeAll { $0.id == card.id }
        p.handIndex = 0
        profile = p
    }

    /// Removes any number of cards at once.
    func removeCards(_ ids: Set<String>) {
        guard !ids.isEmpty else { return }
        var p = profile
        p.cards.removeAll { ids.contains($0.id) }
        p.handIndex = 0
        profile = p
    }

    /// Files the given cards, in this order, one per free day starting at `start`. Days used by other cards are skipped.
    func reschedule(_ ids: [String], from start: Int) {
        var p = profile
        let moving = Set(ids)
        var taken = Set(p.cards.filter { !moving.contains($0.id) }.map(\.start))
        var d = start
        for id in ids {
            guard let i = p.cards.firstIndex(where: { $0.id == id }) else { continue }
            while taken.contains(d) { d += 1 }
            p.cards[i].start = d
            p.cards[i].studies.removeAll { $0 < d }
            p.cards[i].retry = nil
            taken.insert(d); d += 1
        }
        profile = p
    }

    /// Cards that have not started yet and have no study days: the ones whose order can still be changed.
    var upcoming: [Card] { cards.filter { $0.start > day && $0.studies.isEmpty }.sorted { $0.start < $1.start } }

    /// Gives the upcoming cards the same start days they have now, handed out in a new order.
    func setUpcomingOrder(_ ids: [String]) {
        var p = profile
        let days = ids.compactMap { id in p.cards.first { $0.id == id }?.start }.sorted()
        guard days.count == ids.count else { return }
        for (id, d) in zip(ids, days) { if let i = p.cards.firstIndex(where: { $0.id == id }) { p.cards[i].start = d } }
        profile = p
    }

    // MARK: Profiles
    func switchTo(_ id: UUID) { state.activeID = id }
    func addProfile(_ name: String) {
        let p = Profile(name: name)
        state.profiles.append(p)
        state.activeID = p.id
    }
    func rename(_ name: String) { profile.name = name }

    var hasExampleBox: Bool { state.profiles.contains { $0.isExample } }

    /// Adds (or refreshes) a separate "Example box" with a year of simulated practice. Your own verses are never touched.
    /// It stays out of iCloud, sharing and the family game. Pass `select: true` to look at it straight away.
    func addExampleBox(select: Bool = false) async {
        await packs.loadAll()
        guard let kjv = packs.packs[PackLibrary.ids[0]] else { return }
        var verses: [(Pack, PackBook, PackVerse)] = []
        for (code, chapters) in [("PSA", [23, 1, 91, 121]), ("JHN", [3]), ("ROM", [8]), ("MAT", [5, 6]), ("PRO", [3])] as [(String, [Int])] {
            guard let book = kjv.books.first(where: { $0.code == code }) else { continue }
            for chapter in chapters { for verse in book.verses(in: chapter) { verses.append((kjv, book, verse)) } }
        }
        var example = state.profiles.first(where: \.isExample) ?? Profile(name: "Example box")
        example.isExample = true
        example.cards = []
        var start = day - 200
        for (pack, book, verse) in verses.prefix(200) {
            var card = pack.card(book: book, verse: verse, start: start)
            for d in start...day where Schedule.phase(start: start, today: d) != nil && d < day && (d &* 7 &+ start) % 9 != 0 {
                card.studies.append(d)
            }
            card.source = "Example"
            example.cards.append(card)
            start += 1
        }
        if let i = state.profiles.firstIndex(where: { $0.id == example.id }) { state.profiles[i] = example } else { state.profiles.append(example) }
        if select { state.activeID = example.id; tab = .hand }
    }

    /// Deletes the example box. If you were looking at it, you go back to your own profile.
    func removeExampleBox() {
        let real = state.profiles.first { !$0.isExample }
        state.profiles.removeAll { $0.isExample }
        if state.profiles.isEmpty { state.profiles = [Profile(name: "Me")] }
        if !state.profiles.contains(where: { $0.id == state.activeID }) { state.activeID = (real ?? state.profiles[0]).id }
    }
}
