import SwiftUI
import Combine

/// The Apple TV as the host of game night. Phones join with a code (the same way they join a phone host), share verses,
/// and play on their own screens. The TV picks the games and verses, and its remote moves the game along.
@MainActor
final class TVHost: ObservableObject, LobbyActions {
    let engine = GameEngine.shared
    let net = GameNet.shared
    @Published private(set) var loadingVerses = true
    private var sets: [GameVerse] = []
    private var picked: Set<String> = []
    private var seenOffers: Set<String> = []
    private var bag = Set<AnyCancellable>()
    private(set) var started = false

    func begin() {
        guard !started else { return }
        started = true
        engine.hosting = true
        engine.reset()
        engine.autoAdvance = UserDefaults.standard.object(forKey: "mv.tv.auto") as? Bool ?? false
        if let saved = UserDefaults.standard.stringArray(forKey: "mv.tv.plan") {
            let kinds = Set(saved.compactMap(GameKind.init(rawValue:)))
            engine.plan = GameKind.allCases.filter { kinds.contains($0) }
        }
        if engine.plan.isEmpty { engine.plan = [.blankOut, .whereIsIt, .fakeVerse, .jumble] }
        net.host(name: "Apple TV", code: engine.code, engine: engine)
        net.onJoin = { [weak self] _ in self?.sync() }
        net.onLeave = { [weak self] _ in self?.sync() }
        net.onAnswer = { [weak self] in self?.engine.submit($0) }
        net.onReact = { [weak self] in self?.engine.react($0, $1) }
        net.onOffer = { [weak self] in self?.offersChanged() }
        engine.onCredit = { [weak self] p, card in if let peer = p.peer { self?.net.sendCredit(peer: peer, player: p.id, card: card) } }
        engine.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        net.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        sync()
        Task { await loadVerses() }
    }

    // MARK: Verses

    private func loadVerses() async {
        defer { loadingVerses = false }
        guard let url = Bundle.main.url(forResource: "bible-kjv-1769-en", withExtension: "json") else { return }
        let pack = await Task.detached(priority: .userInitiated) { () -> Pack? in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONDecoder().decode(Pack.self, from: data)
        }.value
        guard let pack else { return }
        var out: [GameVerse] = [], seen = Set<String>()
        for vol in Recommended.volumes where vol.key == "ot" || vol.key == "nt" {
            for item in vol.sets {
                guard let r = Recommended.resolve(item, in: [pack]), let id = r.cardIDs.first, seen.insert(id).inserted else { continue }
                let text = r.verses.map(\.text).joined(separator: " ")
                if text.count > 380 { continue }
                out.append(GameVerse(id: id, ref: item.ref, text: text))
            }
        }
        sets = Array(out.prefix(120))
        if picked.isEmpty { picked = Set(sets.prefix(40).shuffled().prefix(3).map(\.id)) }
        publishMenu()
    }

    var pool: [GameVerse] {
        var out = sets
        var seen = Set(out.map(\.id))
        for k in net.offers.keys.sorted() {
            let who = (net.phones[k] ?? []).first?.name ?? k.split(separator: "·").first.map(String.init) ?? "A guest"
            for v in net.offers[k] ?? [] where seen.insert(v.id).inserted { out.insert(GameVerse(id: v.id, ref: v.ref, text: v.text, from: who), at: 0) }
        }
        return out
    }

    private func publishMenu() {
        engine.verseMenu = pool.map { TVVerse(id: $0.id, ref: $0.ref, preview: String($0.text.prefix(90)), owner: $0.from ?? "", picked: picked.contains($0.id)) }
    }

    private func offersChanged() {
        let offered = Set(net.offers.values.flatMap { $0 }.map(\.id))
        let own = Set(sets.map(\.id))
        picked = picked.filter { own.contains($0) || offered.contains($0) }
        for id in offered where !seenOffers.contains(id) { picked.insert(id) }
        seenOffers = offered
        publishMenu()
    }

    // MARK: People

    func sync() {
        guard engine.phase == .lobby else { return }
        engine.roster = net.phones.values.flatMap { $0 }.sorted { $0.name < $1.name }
        engine.sitOut = engine.sitOut.intersection(Set(engine.roster.map(\.id)))
        engine.players = engine.roster.filter { !engine.sitOut.contains($0.id) }
        engine.reset()
        publishMenu()
    }

    // MARK: Lobby actions

    func toggle(_ game: String) {
        guard engine.phase == .lobby, let g = GameKind(rawValue: game) else { return }
        var plan = Set(engine.plan)
        if plan.contains(g) { plan.remove(g) } else { plan.insert(g) }
        engine.plan = GameKind.allCases.filter { plan.contains($0) }
        engine.lobbyNote = ""
        UserDefaults.standard.set(engine.plan.map(\.rawValue), forKey: "mv.tv.plan")
        objectWillChange.send()
    }

    func toggleVerse(_ id: String) {
        guard engine.phase == .lobby else { return }
        if picked.contains(id) { picked.remove(id) } else { picked.insert(id) }
        engine.lobbyNote = ""
        publishMenu()
    }

    func togglePlayer(_ id: String) {
        guard engine.phase == .lobby, let uid = UUID(uuidString: id) else { return }
        if engine.sitOut.contains(uid) { engine.sitOut.remove(uid) } else { engine.sitOut.insert(uid) }
        sync()
    }

    func start() {
        let verses = pool.filter { picked.contains($0.id) }
        guard !verses.isEmpty else { engine.lobbyNote = "Pick a verse first."; return }
        guard !engine.players.isEmpty else { engine.lobbyNote = "Waiting for players. Join with the code."; return }
        guard !engine.plan.isEmpty else { engine.lobbyNote = "Pick at least one game."; return }
        engine.lobbyNote = ""
        engine.verses = verses
        engine.start()
    }

    // MARK: During the game

    func advance() { engine.next() }
    func skipGame() { engine.skipGame() }
    func playAgain() { engine.playAgain() }
    func backToLobby() { engine.end(); sync() }
    var autoAdvance: Bool { engine.autoAdvance }
    func setAutoAdvance(_ on: Bool) { engine.autoAdvance = on; UserDefaults.standard.set(on, forKey: "mv.tv.auto"); objectWillChange.send() }
}
