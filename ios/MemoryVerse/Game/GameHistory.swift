import SwiftUI

/// One finished game night, kept on this phone.
struct GameSession: Codable, Identifiable, Hashable {
    struct Person: Codable, Hashable { var key: String; var name: String; var emoji: String; var points: Int; var right: Int; var wrong: Int }
    struct Played: Codable, Hashable { var game: String; var points: [String: Int] }
    var id = UUID()
    var date: Date
    var verses: [String]
    var people: [Person]
    var games: [Played]
    var awards: [String]
    /// Right and wrong answers per verse reference: [right, wrong].
    var verseTally: [String: [Int]]

    var winner: Person? { people.max { $0.points < $1.points }.flatMap { $0.points > 0 ? $0 : nil } }
}

enum GameHistory {
    private static let key = "mv.game.history"
    static func load() -> [GameSession] {
        guard let d = UserDefaults.standard.data(forKey: key), let s = try? JSONDecoder().decode([GameSession].self, from: d) else { return [] }
        return s.sorted { $0.date > $1.date }
    }
    static func save(_ s: [GameSession]) { UserDefaults.standard.set(try? JSONEncoder().encode(Array(s.prefix(300))), forKey: key) }
    static func add(_ s: GameSession) { save([s] + load()) }
    static func clear() { UserDefaults.standard.removeObject(forKey: key) }
}

/// Numbers worked out from the saved sessions.
struct GameStats {
    struct PersonRow: Identifiable { var id: String; var name: String; var emoji: String; var sessions = 0, wins = 0, points = 0, right = 0, wrong = 0
        var accuracy: Int? { right + wrong > 0 ? Int((Double(right) / Double(right + wrong) * 100).rounded()) : nil } }
    struct GameRow: Identifiable { var id: String; var played = 0; var points = 0 }
    struct VerseRow: Identifiable { var id: String; var right = 0, wrong = 0, sessions = 0
        var accuracy: Int { right + wrong > 0 ? Int((Double(right) / Double(right + wrong) * 100).rounded()) : 0 } }

    let sessions: [GameSession]
    var people: [PersonRow] {
        var map: [String: PersonRow] = [:]
        for s in sessions {
            let top = s.winner?.key
            for p in s.people {
                var r = map[p.key] ?? PersonRow(id: p.key, name: p.name, emoji: p.emoji)
                r.name = p.name; if !p.emoji.isEmpty { r.emoji = p.emoji }
                r.sessions += 1; r.points += p.points; r.right += p.right; r.wrong += p.wrong
                if p.key == top { r.wins += 1 }
                map[p.key] = r
            }
        }
        return map.values.sorted { ($0.wins, $0.points) > ($1.wins, $1.points) }
    }
    var games: [GameRow] {
        var map: [String: GameRow] = [:]
        for s in sessions { for g in s.games { var r = map[g.game] ?? GameRow(id: g.game); r.played += 1; r.points += g.points.values.reduce(0, +); map[g.game] = r } }
        return map.values.sorted { $0.played > $1.played }
    }
    var verses: [VerseRow] {
        var map: [String: VerseRow] = [:]
        for s in sessions { for (ref, t) in s.verseTally where t.count == 2 { var r = map[ref] ?? VerseRow(id: ref); r.right += t[0]; r.wrong += t[1]; r.sessions += 1; map[ref] = r } }
        return Array(map.values)
    }
    var gamesPlayed: Int { sessions.reduce(0) { $0 + $1.games.count } }
    var toughest: [VerseRow] { verses.filter { $0.right + $0.wrong >= 3 }.sorted { $0.accuracy < $1.accuracy }.prefix(5).map { $0 } }
    var best: [VerseRow] { verses.filter { $0.right + $0.wrong >= 3 }.sorted { $0.accuracy > $1.accuracy }.prefix(5).map { $0 } }
}

#if os(iOS)
struct GameStatsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var sessions = GameHistory.load()
    @State private var confirmClear = false
    private var stats: GameStats { GameStats(sessions: sessions) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if sessions.isEmpty {
                        VStack(spacing: 8) {
                            Text("No games yet").font(.verse(24, relativeTo: .title3)).foregroundStyle(Theme.ink)
                            Text("Finish a family game and it is kept here: who played, who won, and which verses were easy or tough.")
                                .font(.footnote).foregroundStyle(Theme.ink2).multilineTextAlignment(.center)
                        }.frame(maxWidth: .infinity).padding(.top, 40)
                    } else { content }
                }
                .padding(18)
            }
            .background(Theme.bg)
            .navigationTitle("Game history").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                if !sessions.isEmpty { ToolbarItem(placement: .cancellationAction) { Button("Clear", role: .destructive) { confirmClear = true } } }
            }
            .confirmationDialog("Delete all game history?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Delete \(sessions.count) game nights", role: .destructive) { GameHistory.clear(); sessions = [] }
            } message: { Text("This only affects this phone. Your cards and reviews are not touched.") }
        }
    }

    @ViewBuilder private var content: some View {
        let s = stats
        HStack(spacing: 10) {
            tile("\(sessions.count)", "game nights"); tile("\(s.gamesPlayed)", "games"); tile("\(s.people.count)", "players")
        }
        section("Players") {
            ForEach(s.people) { p in
                HStack {
                    Text(p.emoji.isEmpty ? "🙂" : p.emoji).font(.title2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.name).font(.headline).foregroundStyle(Theme.ink)
                        Text("\(p.sessions) \(p.sessions == 1 ? "night" : "nights") · \(p.wins) \(p.wins == 1 ? "win" : "wins") · \(p.points) points").font(.caption).foregroundStyle(Theme.ink2)
                    }
                    Spacer()
                    if let a = p.accuracy { VStack(alignment: .trailing, spacing: 0) { Text("\(a)%").font(.headline).foregroundStyle(Theme.accent); Text("right").font(.caption2).foregroundStyle(Theme.ink2) } }
                }.padding(.vertical, 4)
                Divider()
            }
        }
        section("Games") {
            let top = max(1, s.games.first?.played ?? 1)
            ForEach(s.games) { g in
                HStack {
                    Text(GameKind(rawValue: g.id)?.title ?? g.id).foregroundStyle(Theme.ink)
                    Spacer()
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.line).frame(width: 90, height: 8)
                        Capsule().fill(Theme.accent).frame(width: 90 * Double(g.played) / Double(top), height: 8)
                    }
                    Text("\(g.played)").monospacedDigit().foregroundStyle(Theme.ink2).frame(width: 30, alignment: .trailing)
                }.frame(minHeight: 36)
            }
        }
        if !s.toughest.isEmpty {
            section("Toughest verses") { ForEach(s.toughest) { verseRow($0) } }
            section("Best known verses") { ForEach(s.best) { verseRow($0) } }
        }
        section("Recent nights") {
            ForEach(sessions.prefix(20)) { n in
                NavigationLink { SessionDetail(session: n) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(n.date.formatted(date: .abbreviated, time: .shortened)).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                            Text(n.people.map { ($0.emoji.isEmpty ? "" : $0.emoji + " ") + $0.name }.joined(separator: ", ")).font(.caption).foregroundStyle(Theme.ink2).lineLimit(1)
                        }
                        Spacer()
                        if let w = n.winner { Text("\(w.emoji) \(w.name)").font(.caption.weight(.semibold)).foregroundStyle(Theme.accent) }
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.ink2)
                    }.frame(minHeight: 44)
                }.buttonStyle(.plain)
                Divider()
            }
        }
    }

    private func verseRow(_ v: GameStats.VerseRow) -> some View {
        HStack { Text(v.id).foregroundStyle(Theme.ink); Spacer(); Text("\(v.accuracy)% of \(v.right + v.wrong)").font(.footnote).foregroundStyle(Theme.ink2) }.frame(minHeight: 36)
    }

    private func tile(_ n: String, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(n).font(.system(size: 34, weight: .semibold, design: .serif)).foregroundStyle(Theme.ink); Text(caption).font(.caption).foregroundStyle(Theme.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14)).overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line))
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ body: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) { Text(title).font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2).textCase(.uppercase); body() }
    }
}

private struct SessionDetail: View {
    let session: GameSession
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(session.date.formatted(date: .complete, time: .shortened)).font(.footnote).foregroundStyle(Theme.ink2)
                Text(session.verses.joined(separator: " · ")).font(.verse(22)).foregroundStyle(Theme.ink)
                ForEach(session.people.sorted { $0.points > $1.points }, id: \.key) { p in
                    HStack { Text("\(p.emoji) \(p.name)").foregroundStyle(Theme.ink); Spacer(); Text("\(p.points)").font(.headline).foregroundStyle(Theme.accent) }
                }
                if !session.awards.isEmpty { Text("Awards").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2); ForEach(session.awards, id: \.self) { Text($0).foregroundStyle(Theme.ink) } }
                Text("Games").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2)
                ForEach(Array(session.games.enumerated()), id: \.offset) { _, g in
                    HStack { Text(GameKind(rawValue: g.game)?.title ?? g.game).foregroundStyle(Theme.ink); Spacer(); Text("\(g.points.values.reduce(0, +)) pts").foregroundStyle(Theme.ink2) }
                }
            }.padding(18)
        }
        .background(Theme.bg).navigationTitle("Game night").navigationBarTitleDisplayMode(.inline)
    }
}

#endif
