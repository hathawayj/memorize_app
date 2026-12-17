import SwiftUI

enum AppTab: String { case hand, box, quiz, library }

@MainActor
final class AppModel: ObservableObject {
    @Published var state: AppState { didSet { Persistence.save(state) } }
    @Published var day = Schedule.calendarDay()
    @Published var tab: AppTab = .hand
    /// Set by the Box's "Practice" button to open the Hand on a specific card.
    let packs = PackLibrary()

    init() { state = Persistence.load() }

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

    func rate(_ card: Card, _ value: String) {
        var p = profile
        guard let i = p.cards.firstIndex(where: { $0.id == card.id }) else { return }
        p.cards[i].ratings[String(day)] = value
        if value == "Needs work" { p.cards[i].retry = day + 1 }
        else if p.cards[i].retry == day + 1 { p.cards[i].retry = nil }
        profile = p
    }

    func card(_ id: String) -> Card? { cards.first { $0.id == id } }

    /// Files cards one per free day, starting today.
    func add(_ verses: [(Pack, PackBook, PackVerse)]) -> [Card] {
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

    // MARK: Profiles
    func switchTo(_ id: UUID) { state.activeID = id }
    func addProfile(_ name: String) {
        let p = Profile(name: name)
        state.profiles.append(p)
        state.activeID = p.id
    }
    func rename(_ name: String) { profile.name = name }

    /// A year of simulated history so the Box and Hand have something to show.
    func loadSampleHistory() async {
        await packs.loadAll()
        guard let kjv = packs.packs[PackLibrary.ids[0]], let bom = packs.packs[PackLibrary.ids[1]] else { return }
        var verses: [(Pack, PackBook, PackVerse)] = []
        for (pack, code, chapters) in [(kjv, "PSA", [23, 1, 91, 121]), (kjv, "JHN", [3]), (bom, "1NE", [3, 17]), (kjv, "PRO", [3])] as [(Pack, String, [Int])] {
            guard let book = pack.books.first(where: { $0.code == code }) else { continue }
            for chapter in chapters { for verse in book.verses(in: chapter) { verses.append((pack, book, verse)) } }
        }
        var p = Profile(name: profile.name)
        p.id = profile.id
        var start = day - 200
        for (pack, book, verse) in verses.prefix(200) {
            var card = pack.card(book: book, verse: verse, start: start)
            for d in start...day where Schedule.phase(start: start, today: d) != nil && d < day && (d &* 7 &+ start) % 9 != 0 {
                card.studies.append(d)
            }
            p.cards.append(card)
            start += 1
        }
        profile = p
        tab = .hand
    }
}
