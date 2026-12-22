import SwiftUI

// MARK: A person's phone screen

/// One player's screen. The same view runs on the host phone and on a joined phone; the level sets text size and help.
struct PlayerScreenView: View {
    let screen: PlayerScreen
    let level: ReadingLevel
    let submit: (_ index: Int?, _ order: [Int]?, _ text: String?, _ done: Bool?) -> Void
    var react: ((String) -> Void)? = nil
    @State private var typed = ""
    @State private var picked: [Int] = []
    @StateObject private var speaker = Speaker()
    private var k: CGFloat { level.textScale }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(screen.title).font(.system(size: 14 * k, weight: .semibold)).tracking(1.5).textCase(.uppercase).foregroundStyle(Theme.ink2)
                Spacer()
                if let score = screen.score { Label("\(score)", systemImage: "star.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent) }
            }
            if let good = screen.good {
                Label(screen.title, systemImage: good ? "checkmark.circle.fill" : "arrow.uturn.right.circle.fill")
                    .font(.system(size: 22 * k, weight: .semibold)).foregroundStyle(good ? Theme.ok : Theme.band)
            }
            if !screen.prompt.isEmpty { Text(screen.prompt).font(.system(size: 20 * k, weight: .semibold)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true) }
            if let p = screen.passage {
                Text(p).font(.custom("SortsMillGoudy-Regular", fixedSize: 24 * k)).foregroundStyle(Theme.cardInk).lineSpacing(5 * k)
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.paper(.ivory), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            if let f = screen.feedback { Text(f).font(.system(size: 18 * k)).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true) }
            controls
            if let st = screen.standings, !st.isEmpty, screen.mode == .wait || screen.mode == .info {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Standings").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2).textCase(.uppercase)
                    ForEach(st, id: \.self) { Text($0).font(.system(size: 16 * k)).foregroundStyle(Theme.ink) }
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
            }
            if !screen.speak.isEmpty && screen.mode != .wait {
                Button { speaker.speaking ? speaker.stop() : speaker.speak(screen.speak) } label: {
                    Label(speaker.speaking ? "Stop" : "Read to me", systemImage: speaker.speaking ? "speaker.slash" : "speaker.wave.2").frame(minHeight: 44)
                }.buttonStyle(.bordered).tint(Theme.accent)
            }
        }
        .onChange(of: screen) { _, new in
            typed = ""; picked = []; speaker.stop()
            if let g = new.good { UINotificationFeedbackGenerator().notificationOccurred(g ? .success : .warning) }
            else if new.mode == .choose || new.mode == .type || new.mode == .order { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
        }
        .safeAreaInset(edge: .bottom) { if let react { reactionBar(react) } }
    }

    private func reactionBar(_ send: @escaping (String) -> Void) -> some View {
        HStack(spacing: 6) {
            ForEach(["😂", "🔥", "👏", "😮", "❤️", "🙏"], id: \.self) { e in
                Button { send(e); UIImpactFeedbackGenerator(style: .soft).impactOccurred() } label: { Text(e).font(.title2).frame(maxWidth: .infinity, minHeight: 44) }
                    .buttonStyle(.plain).accessibilityLabel("Send \(e)")
            }
        }
        .padding(.horizontal, 8).background(Theme.surface, in: Capsule()).overlay(Capsule().stroke(Theme.line))
    }

    @ViewBuilder private var controls: some View {
        switch screen.mode {
        case .draw:
            DrawingPad(limit: screen.limit) { png in submit(nil, nil, png.base64EncodedString(), nil) }
        case .choose, .say:
            VStack(spacing: 10) {
                ForEach(Array(screen.choices.enumerated()), id: \.offset) { i, c in
                    Button { submit(i, nil, nil, screen.mode == .say ? true : nil) } label: {
                        Text(c).font(.system(size: 20 * k, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 56 * k).padding(.horizontal, 8)
                    }.buttonStyle(.borderedProminent).tint(Theme.accent)
                }
            }
        case .type:
            VStack(spacing: 10) {
                TextField(screen.placeholder ?? "Missing word", text: $typed).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .font(.system(size: 22 * k)).padding(14).background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line)).submitLabel(.done).onSubmit { send() }
                Button { send() } label: { Text(screen.action ?? "Check").font(.headline).frame(maxWidth: .infinity, minHeight: 50) }
                    .buttonStyle(.borderedProminent).tint(Theme.accent).disabled(typed.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        case .order:
            VStack(alignment: .leading, spacing: 10) {
                if !picked.isEmpty {
                    Text(picked.map { screen.tiles[$0] }.joined(separator: " ")).font(.custom("SortsMillGoudy-Regular", fixedSize: 22 * k)).foregroundStyle(Theme.ink)
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Theme.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                }
                ForEach(Array(screen.tiles.enumerated()), id: \.offset) { i, t in
                    Button { if !picked.contains(i) { picked.append(i) } } label: {
                        Text(t).font(.system(size: 19 * k)).multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 48 * k, alignment: .leading).padding(.horizontal, 12)
                    }.buttonStyle(.bordered).tint(picked.contains(i) ? Theme.ink2 : Theme.accent).disabled(picked.contains(i))
                }
                HStack {
                    Button("Undo") { _ = picked.popLast() }.buttonStyle(.bordered).disabled(picked.isEmpty).frame(minHeight: 44)
                    Button { submit(nil, picked, nil, nil) } label: { Text("Check").font(.headline).frame(maxWidth: .infinity, minHeight: 50) }
                        .buttonStyle(.borderedProminent).tint(Theme.accent).disabled(picked.count != screen.tiles.count)
                }
            }
        default: EmptyView()
        }
    }

    private func send() { let t = typed.trimmingCharacters(in: .whitespaces); if !t.isEmpty { submit(nil, nil, t, nil) } }
}

// MARK: Who is playing on this phone

struct LocalPlayersEditor: View {
    @EnvironmentObject var model: AppModel
    @Binding var players: [Player]
    @State private var guest = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(model.state.profiles.filter { !$0.isExample }) { prof in
                let on = players.first { $0.profileID == prof.id }
                HStack {
                    Button { toggle(prof) } label: {
                        Label(prof.name, systemImage: on == nil ? "circle" : "checkmark.circle.fill").foregroundStyle(on == nil ? Theme.ink2 : Theme.accent).frame(minHeight: 44)
                    }.buttonStyle(.plain)
                    Spacer()
                    if let on { emojiMenu(on); levelMenu(on) }
                }
            }
            ForEach(players.filter { $0.profileID == nil }) { g in
                HStack { Label(g.name, systemImage: "person.fill").foregroundStyle(Theme.ink); Spacer(); emojiMenu(g); levelMenu(g)
                    Button { players.removeAll { $0.id == g.id } } label: { Image(systemName: "minus.circle").frame(width: 44, height: 44) }.accessibilityLabel("Remove \(g.name)") }
            }
            HStack {
                TextField("Add a guest", text: $guest).textInputAutocapitalization(.words)
                Button("Add") { let n = guest.trimmingCharacters(in: .whitespaces); if !n.isEmpty { players.append(Player(name: n)); guest = "" } }.disabled(guest.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.horizontal, 12).frame(minHeight: 48).background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private func toggle(_ prof: Profile) {
        if let i = players.firstIndex(where: { $0.profileID == prof.id }) { players.remove(at: i) }
        else { players.append(Player(id: prof.id, name: prof.name, level: ReadingLevel.saved(for: prof.id), emoji: UserDefaults.standard.string(forKey: "mv.emoji.\(prof.id.uuidString)") ?? "", profileID: prof.id)) }
    }

    private func emojiMenu(_ p: Player) -> some View {
        Menu {
            Button("Choose for me") { setFace("", for: p) }
            ForEach(GameEngine.faces + ["🌟", "🚀", "🎸", "🍕", "🐻", "🦖"], id: \.self) { e in Button(e) { setFace(e, for: p) } }
        } label: { Text(p.emoji.isEmpty ? "🙂" : p.emoji).font(.title3).frame(width: 44, height: 36).background(Theme.surface2, in: Capsule()) }
        .accessibilityLabel("Pick a face for \(p.name)")
    }

    private func setFace(_ e: String, for p: Player) {
        if let i = players.firstIndex(where: { $0.id == p.id }) { players[i].emoji = e }
        if let pid = p.profileID { UserDefaults.standard.set(e, forKey: "mv.emoji.\(pid.uuidString)") }
    }

    private func levelMenu(_ p: Player) -> some View {
        Menu {
            ForEach(ReadingLevel.allCases) { l in
                Button { set(l, for: p) } label: { Text(l.title + (l == p.level ? "  ✓" : "")) }
            }
        } label: { Text(p.level.title).font(.footnote.weight(.semibold)).padding(.horizontal, 10).frame(minHeight: 36).background(Theme.surface2, in: Capsule()) }
    }

    private func set(_ l: ReadingLevel, for p: Player) {
        if let i = players.firstIndex(where: { $0.id == p.id }) { players[i].level = l }
        if let pid = p.profileID { ReadingLevel.save(l, for: pid) }
    }
}

// MARK: Host

struct GameHostView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject private var engine = GameEngine.shared
    @ObservedObject private var net = GameNet.shared
    @ObservedObject private var tv = TVLink.shared
    @ObservedObject private var cast = TVCast.shared
    @Environment(\.dismiss) private var dismiss
    @State private var local: [Player] = []
    @State private var picked: Set<String> = []
    @State private var seenOffers: Set<String> = []
    @State private var plan: Set<GameKind> = [.blankOut, .whereIsIt, .discuss]
    @State private var acting: UUID?
    @State private var showTV = false
    @State private var note = ""
    @State private var leaving = false
    @State private var confirmEnd = false
    @State private var infoGame: GameKind?
    @State private var openCats: Set<String> = []
    @State private var revealedFor: UUID?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if engine.phase == .lobby { setup } else { running }
                }.padding(18)
            }
            .background(Theme.bg)
            .navigationTitle("Family game").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button(engine.phase == .lobby ? "Close" : "Minimize") { if engine.phase == .lobby { close() } else { leaving = true } } } }
            .confirmationDialog("The game is running", isPresented: $leaving, titleVisibility: .visible) {
                Button("Keep it running and use the app") { dismiss() }
                Button("End the game", role: .destructive) { close() }
                Button("Cancel", role: .cancel) {}
            } message: { Text("The TV keeps showing the game. A banner at the top brings you back.") }
            .fullScreenCover(isPresented: $showTV) { TVFull(engine: engine, controls: engine.phase != .lobby) }
            .confirmationDialog("End the game?", isPresented: $confirmEnd, titleVisibility: .visible) {
                Button("End the game", role: .destructive) { engine.end() }
                Button("Keep playing", role: .cancel) {}
            } message: { Text("Scores so far are not kept.") }
            .sheet(item: $infoGame) { GameInfoSheet(game: $0) }
            .safeAreaInset(edge: .bottom) { if engine.phase == .lobby { startBar } }
            .onChange(of: picked) { _, new in publishMenu(); UserDefaults.standard.set(Array(new), forKey: "mv.game.picked") }
            .onChange(of: local) { _, new in if let d = try? JSONEncoder().encode(new) { UserDefaults.standard.set(d, forKey: "mv.game.local") } }
            .onChange(of: plan) { _, new in engine.plan = GameKind.allCases.filter { new.contains($0) }; engine.lobbyNote = ""; UserDefaults.standard.set(new.map(\.rawValue), forKey: "mv.game.plan") }
            .onChange(of: engine.phase) { old, new in
                // Mirroring copies this phone's screen, so once the game starts the big board takes over this screen.
                if old == .lobby, new != .lobby, tv.state == .mirroring { showTV = true }
            }
        }
        .onAppear(perform: begin)
    }

    private func begin() {
        TVLink.shared.registerTV()
        UIApplication.shared.isIdleTimerDisabled = true
        if engine.hosting {
            // Coming back to a game that kept running: pick it up as it is.
            local = engine.players.filter { $0.peer == nil }
            acting = acting ?? local.first?.id
            net.onAnswer = { engine.submit($0) }
            net.onReact = { engine.react($0, $1) }
            return
        }
        if let saved = UserDefaults.standard.stringArray(forKey: "mv.game.plan") {
            let kinds = Set(saved.compactMap(GameKind.init(rawValue:)))
            if !kinds.isEmpty { plan = kinds }
        }
        if let d = UserDefaults.standard.data(forKey: "mv.game.local"), let saved = try? JSONDecoder().decode([Player].self, from: d), !saved.isEmpty { local = saved.map { var p = $0; p.peer = nil; return p } }
        if let ids = UserDefaults.standard.stringArray(forKey: "mv.game.picked") {
            let own = Set(model.cards.map(\.id)); picked = Set(ids).intersection(own)
        }
        TVCast.shared.start()
        TVCast.shared.onToggle = { id in
            guard engine.phase == .lobby, let g = GameKind(rawValue: id) else { return }
            if plan.contains(g) { plan.remove(g) } else { plan.insert(g) }
        }
        TVCast.shared.onStart = { if engine.phase == .lobby { startGame() } }
        TVCast.shared.onToggleVerse = { id in
            guard engine.phase == .lobby else { return }
            if picked.contains(id) { picked.remove(id) } else { picked.insert(id) }
            engine.lobbyNote = ""
        }
        TVCast.shared.onTogglePlayer = { id in
            guard engine.phase == .lobby, let uid = UUID(uuidString: id) else { return }
            if engine.sitOut.contains(uid) { engine.sitOut.remove(uid) } else { engine.sitOut.insert(uid) }
            sync()
        }
        net.onOffer = { offersChanged() }
        engine.plan = GameKind.allCases.filter { plan.contains($0) }
        engine.hosting = true
        if local.isEmpty { local = [Player(id: model.profile.id, name: model.profile.name, level: ReadingLevel.saved(for: model.profile.id), profileID: model.profile.id)] }
        if picked.isEmpty, let c = model.hand.first ?? model.cards.first { picked = [c.id] }
        engine.reset()
        GameNet.shared.host(name: model.profile.name, code: engine.code, engine: engine)
        net.onJoin = { _ in sync() }
        net.onLeave = { _ in sync() }
        net.onAnswer = { engine.submit($0) }
        net.onReact = { engine.react($0, $1) }
        engine.onCredit = { p, card in
            if let peer = p.peer { net.sendCredit(peer: peer, player: p.id, card: card) }
            else if let pid = p.profileID { model.credit(profile: pid, cardID: card) }
        }
        sync()
        if ProcessInfo.processInfo.arguments.contains("-gameDemo") { Task { try? await Task.sleep(nanoseconds: 2_000_000_000); demo() } }
    }

    /// Verses the game can use: this phone's box, plus what other phones chose to share.
    private var pool: [GameVerse] {
        var out: [GameVerse] = []
        var seen = Set<String>()
        for c in Array(model.hand.prefix(1) + model.cards.filter { c in !model.hand.prefix(1).contains { $0.id == c.id } }.prefix(11)) where seen.insert(c.id).inserted {
            out.append(GameVerse(id: c.id, ref: c.ref, text: c.text))
        }
        for k in net.offers.keys.sorted() {
            let who = (net.phones[k] ?? []).first?.name ?? k.split(separator: "·").first.map(String.init) ?? "A guest"
            for v in net.offers[k] ?? [] where seen.insert(v.id).inserted { out.append(GameVerse(id: v.id, ref: v.ref, text: v.text, from: who)) }
        }
        return out
    }

    private func publishMenu() {
        engine.verseMenu = pool.map { TVVerse(id: $0.id, ref: $0.ref, preview: String($0.text.prefix(90)), owner: $0.from ?? "", picked: picked.contains($0.id)) }
    }

    private func sync() {
        guard engine.phase == .lobby else { return }
        engine.roster = local + net.phones.values.flatMap { $0 }
        engine.sitOut = engine.sitOut.intersection(Set(engine.roster.map(\.id)))
        engine.players = engine.roster.filter { !engine.sitOut.contains($0.id) }
        engine.reset()
        acting = acting ?? local.first?.id
        publishMenu()
    }

    /// A phone shared or took back verses. New ones are picked for the game; ones taken back are dropped.
    private func offersChanged() {
        let offered = Set(net.offers.values.flatMap { $0 }.map(\.id))
        let ownIDs = Set(model.cards.map(\.id))
        picked = picked.filter { ownIDs.contains($0) || offered.contains($0) }
        for id in offered where !seenOffers.contains(id) { picked.insert(id) }
        seenOffers = offered
        publishMenu()
    }

    private func close() {
        engine.reset(); engine.hosting = false; engine.sitOut = []; engine.verseMenu = []; engine.roster = []; GameNet.shared.stop(); TVCast.shared.stop()
        TVLink.shared.unregisterTV(); UIApplication.shared.isIdleTimerDisabled = false
        model.gameHostOpen = false; dismiss()
    }

    // Setup

    private var chosenVerses: Int { pool.filter { picked.contains($0.id) }.count }

    /// Why a game can't be played right now, and whether that stops it being picked.
    private func reason(_ g: GameKind) -> (text: String, blocks: Bool)? {
        if g == .bracket, chosenVerses < 2 { return ("Needs 2 or more verses picked.", true) }
        if g.minPlayers > engine.players.count { return ("Needs \(g.minPlayers)+ players. It will be skipped for now.", false) }
        return nil
    }

    private func preset(_ kinds: [GameKind]) { plan = Set(kinds) }

    private func surprise() {
        let n = max(1, engine.players.count)
        var out: [GameKind] = []
        for c in GameCategory.allCases {
            let ok = GameKind.allCases.filter { $0.category == c && $0.minPlayers <= n && !($0 == .bracket && chosenVerses < 2) && $0 != .discuss }
            if let g = ok.randomElement() { out.append(g) }
        }
        plan = Set(out)
    }

    private var startBar: some View {
        VStack(spacing: 6) {
            if !note.isEmpty { Text(note).font(.footnote).foregroundStyle(Theme.band) }
            Button { startGame() } label: { Text("Start  ·  \(plan.count) \(plan.count == 1 ? "game" : "games")").font(.headline).frame(maxWidth: .infinity, minHeight: 52) }
                .buttonStyle(.borderedProminent).tint(Theme.accent)
        }
        .padding(.horizontal, 18).padding(.vertical, 10).background(.regularMaterial)
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 18) {
            section("Big screen") { appleTV }
            section("Verses") {
                if model.cards.isEmpty { Text("Add a verse in the Library first.").foregroundStyle(Theme.ink2) }
                ForEach(pool, id: \.id) { c in
                    Button { if picked.contains(c.id) { picked.remove(c.id) } else { picked.insert(c.id) } } label: {
                        HStack { Image(systemName: picked.contains(c.id) ? "checkmark.circle.fill" : "circle").foregroundStyle(picked.contains(c.id) ? Theme.accent : Theme.ink2)
                            Text(c.ref).foregroundStyle(Theme.ink)
                            if let who = c.from { Text("from \(who)").font(.footnote).foregroundStyle(Theme.ink2) }
                            Spacer() }.frame(minHeight: 44)
                    }.buttonStyle(.plain)
                }
                Text("Other players can share verses from their own box. The TV shows them all too.").font(.footnote).foregroundStyle(Theme.ink2)
            }
            section("On this phone") { LocalPlayersEditor(players: $local).onChange(of: local) { _, _ in sync() } }
            section("On other phones") {
                if net.phones.isEmpty {
                    Text("Others open MemoryVerse › Family › Join a game and enter the code \(engine.code).").font(.footnote).foregroundStyle(Theme.ink2)
                }
                ForEach(Array(net.phones.keys.sorted()), id: \.self) { k in
                    Text("\(k.split(separator: "·").first.map(String.init) ?? k): \((net.phones[k] ?? []).map(\.name).joined(separator: ", "))").foregroundStyle(Theme.ink)
                }
            }
            section("Games") {
                Menu {
                    Button("Quick, about 15 minutes") { preset([.blankOut, .jumble, .whereIsIt, .beatClock]) }
                    Button("Party night") { preset([.fakeVerse, .quip, .findFaker, .drawVerse, .lastWord]) }
                    Button("Learning together") { preset([.blankOut, .scramble, .wordScramble, .chain, .discuss]) }
                    Button("Teams and face-offs") { preset([.coverMe, .duel, .noSay, .talk]) }
                    Button("Know the words") { preset([.archaic, .fakeFact, .ark, .whereIsIt]) }
                    Button("Surprise me") { surprise() }
                    Divider()
                    Button("Clear all", role: .destructive) { plan = [] }
                } label: { Label("Quick picks", systemImage: "sparkles").frame(minHeight: 44) }
                Toggle("How each game works, before it starts", isOn: Binding(get: { engine.showRules }, set: { engine.showRules = $0; UserDefaults.standard.set($0, forKey: "mv.game.rules") }))
                Toggle("Move on by itself after each answer", isOn: Binding(get: { engine.autoAdvance }, set: { engine.autoAdvance = $0; UserDefaults.standard.set($0, forKey: "mv.game.auto") }))
                Toggle("Sounds", isOn: Binding(get: { GameSounds.on }, set: { UserDefaults.standard.set($0, forKey: "mv.game.sounds") }))
                Toggle("Quiet music on the Apple TV", isOn: Binding(get: { engine.musicOn }, set: { engine.musicOn = $0; UserDefaults.standard.set($0, forKey: "mv.game.music") }))
                ForEach(GameCategory.allCases) { cat in
                    let games = GameKind.allCases.filter { $0.category == cat }
                    let n = games.filter { plan.contains($0) }.count
                    DisclosureGroup(isExpanded: Binding(get: { openCats.contains(cat.id) }, set: { if $0 { openCats.insert(cat.id) } else { openCats.remove(cat.id) } })) {
                        ForEach(games) { g in gameRow(g) }
                    } label: {
                        HStack { Label(cat.title, systemImage: cat.icon).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                            Spacer(); Text(n == 0 ? "none" : "\(n) picked").font(.footnote).foregroundStyle(n == 0 ? Theme.ink2 : Theme.accent) }.frame(minHeight: 44)
                    }.tint(Theme.ink2)
                }
            }
            DisclosureGroup("Other ways to show a TV") { otherTV.padding(.top, 8) }.tint(Theme.ink2).foregroundStyle(Theme.ink2)
        }
    }

    private func gameRow(_ g: GameKind) -> some View {
        let why = reason(g)
        return HStack(alignment: .top, spacing: 10) {
            Button { if plan.contains(g) { plan.remove(g) } else { plan.insert(g) } } label: {
                Image(systemName: plan.contains(g) ? "checkmark.square.fill" : "square").foregroundStyle(plan.contains(g) ? Theme.accent : Theme.ink2).frame(width: 36, height: 44)
            }.accessibilityLabel(g.title).disabled(why?.blocks ?? false)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(g.title).font(.headline).foregroundStyle(Theme.ink)
                    Spacer()
                    Button { infoGame = g } label: { Image(systemName: "info.circle").font(.title3).frame(width: 44, height: 44) }.accessibilityLabel("How \(g.title) works")
                }
                Text(g.blurb).font(.footnote).foregroundStyle(Theme.ink2)
                if let why { Text(why.text).font(.caption).foregroundStyle(Theme.band) }
                if plan.contains(g), g.scoreModes.count > 1 {
                    Picker("Scoring", selection: Binding(get: { engine.modes[g] ?? .team }, set: { engine.modes[g] = $0 })) {
                        ForEach(g.scoreModes) { Text($0.title).tag($0) }
                    }.pickerStyle(.segmented)
                }
            }
        }
        .opacity(why?.blocks ?? false ? 0.5 : 1)
    }

    private var otherTV: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch tv.state {
            case .separate:
                Label("A TV is connected and has its own screen. It shows the board while this phone stays free: tap Minimize and use any part of the app.", systemImage: "tv.fill").foregroundStyle(Theme.ok)
            case .mirroring:
                Label("This phone is being mirrored to a screen. When the game starts, this phone becomes the big board.", systemImage: "rectangle.on.rectangle").foregroundStyle(Theme.ok)
                Text("A mirrored phone shows the TV exactly what its own screen shows, so you cannot also play on it. Play from other phones: Family › Join a game.")
                    .font(.footnote).foregroundStyle(Theme.ink2)
            case .none:
                Label("No TV connected yet.", systemImage: "tv").foregroundStyle(Theme.ink2)
                Text("1. Open Control Center, tap Screen Mirroring, pick the TV (or plug in a cable).\n2. Come back to this app. This line changes when the TV gets its own screen.\n3. If the TV just copies this phone, use the button below instead.")
                    .font(.footnote).foregroundStyle(Theme.ink2)
            }
            Button { showTV = true } label: { Label("Use this phone as the big screen", systemImage: "rectangle.landscape.rotate").frame(minHeight: 44) }.buttonStyle(.bordered)
            Text("Full-screen, sideways, with the controls a tap away. Mirror this phone to the TV, and other people join from their own phones.")
                .font(.footnote).foregroundStyle(Theme.ink2)
        }
    }

    /// The MemoryVerse app on an Apple TV: the phone sends only what to draw, so nothing is mirrored.
    @ViewBuilder private var appleTV: some View {
        if let name = cast.connected {
            HStack {
                Label("Showing on \(name)", systemImage: "appletv.fill").foregroundStyle(Theme.ok)
                Spacer()
                Button("Disconnect") { cast.disconnect() }.buttonStyle(.bordered)
            }
        } else {
            Label("Apple TV app", systemImage: "appletv").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
            if cast.found.isEmpty {
                Text("Open MemoryVerse on your Apple TV and it appears here. Both need the same Wi-Fi.").font(.footnote).foregroundStyle(Theme.ink2)
            }
            ForEach(cast.found) { tvHost in
                Button { cast.connect(tvHost) } label: { Label("Show on \(tvHost.name)", systemImage: "tv").frame(maxWidth: .infinity, minHeight: 44) }.buttonStyle(.borderedProminent).tint(Theme.accent)
            }
            if !cast.message.isEmpty { Text(cast.message).font(.footnote).foregroundStyle(Theme.band) }
        }
    }

    private func startGame() {
        let verses = pool.filter { picked.contains($0.id) }
        guard !verses.isEmpty else { note = "Pick at least one verse."; engine.lobbyNote = "Pick a verse on the phone first."; return }
        guard !engine.players.isEmpty else { note = "Choose who is playing."; engine.lobbyNote = "Waiting for players to join."; return }
        let chosen = GameKind.allCases.filter { plan.contains($0) }
        guard !chosen.isEmpty else { note = "Pick at least one game."; engine.lobbyNote = "Pick at least one game."; return }
        note = ""; engine.lobbyNote = ""
        engine.verses = verses
        engine.plan = chosen
        engine.start()
    }

    // Running

    private var running: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let name = cast.connected {
                Label("\(name) is showing the board.", systemImage: "appletv.fill").font(.footnote.weight(.semibold)).foregroundStyle(Theme.ok)
            } else if tv.state == .separate {
                Label("The TV is showing the board.", systemImage: "tv.fill").font(.footnote.weight(.semibold)).foregroundStyle(Theme.ok)
            } else {
                GameTVView(state: engine.tvState, reactions: engine.reactions).clipShape(RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line))
                    .onTapGesture { showTV = true }
                Button { showTV = true } label: { Label("Use this phone as the big screen", systemImage: "rectangle.landscape.rotate").frame(minHeight: 44) }.buttonStyle(.bordered)
            }
            HStack(spacing: 10) {
                Button { engine.next() } label: { Text(nextTitle).font(.headline).frame(maxWidth: .infinity, minHeight: 50) }.buttonStyle(.borderedProminent).tint(Theme.accent)
                Button("End") { confirmEnd = true }.buttonStyle(.bordered).frame(minHeight: 50)
            }
            if engine.phase == .play || engine.phase == .discuss {
                Button { engine.skipGame() } label: { Label(engine.nextGameTitle.map { "Skip to \($0)" } ?? "Skip to the end", systemImage: "forward.end").frame(maxWidth: .infinity, minHeight: 44) }.buttonStyle(.bordered)
            }
            if engine.phase == .wrap {
                Button { engine.playAgain() } label: { Label("Play again with the same group", systemImage: "arrow.counterclockwise").frame(maxWidth: .infinity, minHeight: 50) }.buttonStyle(.bordered).tint(Theme.accent)
            }
            if engine.phase == .wrap, let m = engine.memento { Label("A memento of \(m.ref) is on the Family shelf.", systemImage: "archivebox").font(.footnote).foregroundStyle(Theme.ink2) }
            let mine = engine.players.filter { $0.peer == nil }
            if mine.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack { ForEach(mine) { p in
                        Button(p.name) { acting = p.id }.buttonStyle(.bordered).tint(acting == p.id ? Theme.accent : Theme.ink2)
                    } }
                }
            }
            if let p = mine.first(where: { $0.id == acting }) ?? mine.first, let s = engine.screens[p.id] {
                if mine.count > 1, revealedFor != p.id, [.choose, .order, .type, .say, .draw].contains(s.mode) {
                    VStack(spacing: 14) {
                        Image(systemName: "hand.point.up.left.fill").font(.largeTitle).foregroundStyle(Theme.accent)
                        Text("Pass the phone to \(p.name)").font(.title3.weight(.semibold)).foregroundStyle(Theme.ink)
                        Text("So the others don't see the question.").font(.footnote).foregroundStyle(Theme.ink2)
                        Button { revealedFor = p.id } label: { Text("I'm \(p.name)").font(.headline).frame(maxWidth: .infinity, minHeight: 50) }.buttonStyle(.borderedProminent).tint(Theme.accent)
                    }.padding(24).frame(maxWidth: .infinity).background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                } else {
                PlayerScreenView(screen: { var t = s; if !engine.standingLines().isEmpty { t.standings = engine.standingLines() }; return t }(), level: p.level, submit: { i, o, t, d in engine.submit(Answer(player: p.id, index: i, order: o, text: t, done: d)) }, react: { engine.react(p.id, $0) })
                }
            }
        }
        .onChange(of: engine.round) { _, _ in revealedFor = nil }
        .onChange(of: engine.phase) { _, _ in revealedFor = nil }
        .onChange(of: engine.screens) { _, new in
            // After one person answers on the shared phone, offer it to the next who still has something to do.
            let mine = engine.players.filter { $0.peer == nil }
            guard mine.count > 1, let a = acting, let cur = new[a], cur.mode == .wait || cur.mode == .info else { return }
            if let nextUp = mine.first(where: { p in p.id != a && (new[p.id]?.mode ?? .wait) != .wait && (new[p.id]?.mode ?? .wait) != .info }) { acting = nextUp.id; revealedFor = nil }
        }
    }

    private var nextTitle: String { engine.nextLabel }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) { Text(title).font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2); content() }
    }

    private func demo() {
        local = [Player(name: "Josh", level: .reader), Player(name: "Ava", level: .learning), Player(name: "Sam", level: .listener)]
        picked = Set(model.cards.prefix(1).map(\.id)); acting = local.first?.id; sync()
        let args = ProcessInfo.processInfo.arguments
        let steps = args.firstIndex(of: "-gameSteps").flatMap { args[safe: $0 + 1] }.flatMap(Int.init) ?? 0
        if let k = args.firstIndex(of: "-gameKind").flatMap({ args[safe: $0 + 1] }).flatMap(GameKind.init(rawValue:)) { plan = [k] }
        local.append(contentsOf: [Player(name: "Mia", level: .reader), Player(name: "Eli", level: .reader), Player(name: "Zoe", level: .learning)].filter { _ in args.contains("-gameMore") })
        sync()
        startGame()
        for _ in 0..<steps { engine.next() }
        if args.contains("-gameBots") { for p in engine.players { if let a = engine.debugCorrect(for: p) { engine.submit(a) } } }
        if args.contains("-gameTV") { showTV = true }
    }
}

/// The board on its own, sideways, full screen. Mirror the phone to a TV and this is what the room sees.
/// A tap shows the host's controls for a moment; the board never has buttons on it otherwise.
private struct TVFull: View {
    @ObservedObject var engine: GameEngine
    var controls: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var bar = true

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()
            GameTVView(state: engine.tvState, reactions: engine.reactions).frame(maxWidth: .infinity, maxHeight: .infinity).ignoresSafeArea()
            if bar {
                HStack(spacing: 12) {
                    if controls && engine.phase != .wrap {
                        Button(nextTitle) { engine.next() }.buttonStyle(.borderedProminent).tint(Theme.accent)
                    }
                    Button("Leave big screen") { dismiss() }.buttonStyle(.bordered).tint(.white)
                }
                .controlSize(.large).padding(10).background(.black.opacity(0.6), in: Capsule()).padding(.bottom, 12)
                .transition(.opacity)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { withAnimation { bar.toggle() } }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onAppear {
            TVLink.rotate(toLandscape: true)
            UIApplication.shared.isIdleTimerDisabled = true
            Task { try? await Task.sleep(nanoseconds: 4_000_000_000); withAnimation { bar = false } }
        }
        .onDisappear { TVLink.rotate(toLandscape: false); UIApplication.shared.isIdleTimerDisabled = false }
    }

    private var nextTitle: String { engine.nextLabel }
}

// MARK: Join

struct GameJoinView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject private var net = GameNet.shared
    @Environment(\.dismiss) private var dismiss
    @State private var local: [Player] = []
    @State private var code = ""
    @State private var choosing: FoundHost?
    @State private var acting: UUID?
    @State private var sharing: Set<String> = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if net.joined == nil { finder } else { playing }
                }.padding(18)
            }
            .background(Theme.bg)
            .navigationTitle("Join a game").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Close") { net.stop(); dismiss() } } }
        }
        .onAppear {
            if local.isEmpty { local = [Player(id: model.profile.id, name: model.profile.name, level: ReadingLevel.saved(for: model.profile.id), profileID: model.profile.id)] }
            acting = local.first?.id
            net.browse(name: model.profile.name)
            net.onCredit = { player, card in
                if let pid = local.first(where: { $0.id == player })?.profileID { model.credit(profile: pid, cardID: card) }
            }
        }
    }

    private var finder: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Who is playing on this phone?").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2)
            LocalPlayersEditor(players: $local)
            Text("Games nearby").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2).padding(.top, 8)
            if net.hosts.isEmpty { HStack(spacing: 10) { ProgressView(); Text("Looking for a game on your Wi-Fi…").foregroundStyle(Theme.ink2) } }
            ForEach(net.hosts) { h in
                Button { choosing = h } label: {
                    HStack { Image(systemName: "tv"); Text("\(h.name)'s game").font(.headline); Spacer(); Image(systemName: "chevron.right") }
                        .padding(14).frame(minHeight: 56).background(Theme.surface, in: RoundedRectangle(cornerRadius: 14)).overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line))
                }.buttonStyle(.plain)
            }
            if !net.message.isEmpty { Text(net.message).font(.footnote).foregroundStyle(Theme.ink2) }
        }
        .alert("Enter the code on the TV", isPresented: Binding(get: { choosing != nil }, set: { if !$0 { choosing = nil } })) {
            TextField("Code", text: $code).keyboardType(.numberPad)
            Button("Join") { if let h = choosing { net.join(h, code: code.trimmingCharacters(in: .whitespaces), players: local) }; choosing = nil }
            Button("Cancel", role: .cancel) { choosing = nil }
        }
    }

    private var myVerses: [Card] {
        Array(model.hand.prefix(1) + model.cards.filter { c in !model.hand.prefix(1).contains { $0.id == c.id } }.prefix(11))
    }

    /// Before the game starts, a player can put verses from their own box into it.
    private var shareVerses: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Share verses with the game").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2)
            Text("The ones you tick show up on the TV for everyone to play.").font(.footnote).foregroundStyle(Theme.ink2)
            ForEach(myVerses) { c in
                Button { if sharing.contains(c.id) { sharing.remove(c.id) } else { sharing.insert(c.id) } } label: {
                    HStack { Image(systemName: sharing.contains(c.id) ? "checkmark.circle.fill" : "circle").foregroundStyle(sharing.contains(c.id) ? Theme.accent : Theme.ink2)
                        Text(c.ref).foregroundStyle(Theme.ink); Spacer() }.frame(minHeight: 44)
                }.buttonStyle(.plain)
            }
        }
        .onChange(of: sharing) { _, now in net.offer(myVerses.filter { now.contains($0.id) }.map { GameVerse(id: $0.id, ref: $0.ref, text: $0.text) }) }
    }

    private var playing: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("In \(net.joined ?? "the") game", systemImage: "checkmark.circle.fill").foregroundStyle(Theme.ok).font(.subheadline.weight(.semibold))
            if local.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(local) { p in Button(p.name) { acting = p.id }.buttonStyle(.bordered).tint(acting == p.id ? Theme.accent : Theme.ink2) } } }
            }
            if let p = local.first(where: { $0.id == acting }) ?? local.first, let s = net.screens[p.id] {
                PlayerScreenView(screen: s, level: p.level, submit: { i, o, t, d in net.answer(Answer(player: p.id, index: i, order: o, text: t, done: d)) }, react: { net.react(p.id, $0) })
            } else { Text("Waiting for the game to start…").foregroundStyle(Theme.ink2) }
            if let p = local.first(where: { $0.id == acting }) ?? local.first, (net.screens[p.id]?.mode ?? .wait) == .wait { shareVerses }
        }
    }
}


/// A finger-drawing pad for Draw the Verse. Colors, three brush sizes and an eraser. Sends a small PNG when done.
struct DrawingPad: View {
    var limit: Int? = nil
    let done: (Data) -> Void
    struct Stroke { var points: [CGPoint]; var color: Color; var ui: UIColor; var width: CGFloat }
    @State private var strokes: [Stroke] = []
    @State private var started = Date()
    @State private var sent = false
    @State private var size = CGSize(width: 320, height: 240)
    @State private var tool = 0
    @State private var width: CGFloat = 5
    private static let inks: [(Color, UIColor)] = [(.black, .black), (Color(red: 0.8, green: 0.15, blue: 0.15), UIColor(red: 0.8, green: 0.15, blue: 0.15, alpha: 1)),
        (Color(red: 0.15, green: 0.35, blue: 0.8), UIColor(red: 0.15, green: 0.35, blue: 0.8, alpha: 1)), (Color(red: 0.15, green: 0.6, blue: 0.25), UIColor(red: 0.15, green: 0.6, blue: 0.25, alpha: 1)),
        (Color(red: 0.55, green: 0.35, blue: 0.15), UIColor(red: 0.55, green: 0.35, blue: 0.15, alpha: 1)), (.white, .white)]

    private func finish() { guard !sent, !strokes.isEmpty else { return }; sent = true; done(png()) }

    var body: some View {
        VStack(spacing: 10) {
            if let limit {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    let left = max(0, limit - Int(Date().timeIntervalSince(started)))
                    Label("\(left)s left", systemImage: "timer").font(.subheadline.weight(.semibold)).foregroundStyle(left <= 10 ? Theme.band : Theme.ink2)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            Canvas { ctx, _ in
                for s in strokes where !s.points.isEmpty {
                    var path = Path(); path.move(to: s.points[0])
                    if s.points.count == 1 { path.addLine(to: CGPoint(x: s.points[0].x + 0.1, y: s.points[0].y)) }
                    for pt in s.points.dropFirst() { path.addLine(to: pt) }
                    ctx.stroke(path, with: .color(s.color), style: StrokeStyle(lineWidth: s.width, lineCap: .round, lineJoin: .round))
                }
            }
            .frame(maxWidth: .infinity).aspectRatio(4.0 / 3.0, contentMode: .fit)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.line))
            .background(GeometryReader { g in Color.clear.onAppear { size = g.size }.onChange(of: g.size) { _, n in size = n } })
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { v in
                    if v.translation == .zero {
                        let ink = Self.inks[tool]
                        strokes.append(Stroke(points: [v.location], color: ink.0, ui: ink.1, width: tool == 5 ? width * 3 : width))
                    } else if !strokes.isEmpty { strokes[strokes.count - 1].points.append(v.location) }
                })
            HStack(spacing: 10) {
                ForEach(Array(Self.inks.enumerated()), id: \.offset) { i, ink in
                    Button { tool = i } label: {
                        ZStack {
                            Circle().fill(ink.0).frame(width: 30, height: 30).overlay(Circle().stroke(Theme.line, lineWidth: 1))
                            if i == 5 { Image(systemName: "eraser.fill").font(.caption).foregroundStyle(.black) }
                            if tool == i { Circle().stroke(Theme.accent, lineWidth: 3).frame(width: 38, height: 38) }
                        }.frame(width: 44, height: 44)
                    }.buttonStyle(.plain).accessibilityLabel(i == 5 ? "Eraser" : "Color \(i + 1)")
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 10) {
                ForEach([3.0, 6.0, 12.0], id: \.self) { w in
                    Button { width = w } label: {
                        Circle().fill(Theme.ink).frame(width: 6 + w, height: 6 + w).frame(width: 44, height: 44)
                            .background(width == w ? Theme.accent.opacity(0.25) : .clear, in: Circle())
                    }.buttonStyle(.plain).accessibilityLabel("Brush size \(Int(w))")
                }
                Spacer()
                Button("Undo") { if !strokes.isEmpty { strokes.removeLast() } }.buttonStyle(.bordered).disabled(strokes.isEmpty)
                Button("Clear") { strokes = [] }.buttonStyle(.bordered).disabled(strokes.isEmpty)
                Button("Done") { finish() }.buttonStyle(.borderedProminent).tint(Theme.accent).disabled(strokes.isEmpty)
            }.frame(minHeight: 44)
        }
        .onAppear { started = Date() }
        .task {
            guard let limit else { return }
            try? await Task.sleep(nanoseconds: UInt64(max(1, limit - 3)) * 1_000_000_000)
            finish()
        }
    }

    private func png() -> Data {
        let target = CGSize(width: 480, height: 360)
        let k = target.width / max(1, size.width)
        let img = UIGraphicsImageRenderer(size: target).image { c in
            UIColor.white.setFill(); c.fill(CGRect(origin: .zero, size: target))
            let cg = c.cgContext
            cg.setLineCap(.round); cg.setLineJoin(.round)
            for s in strokes where !s.points.isEmpty {
                cg.setStrokeColor(s.ui.cgColor); cg.setLineWidth(s.width * k)
                cg.beginPath(); cg.move(to: CGPoint(x: s.points[0].x * k, y: s.points[0].y * k))
                if s.points.count == 1 { cg.addLine(to: CGPoint(x: s.points[0].x * k + 0.1, y: s.points[0].y * k)) }
                for pt in s.points.dropFirst() { cg.addLine(to: CGPoint(x: pt.x * k, y: pt.y * k)) }
                cg.strokePath()
            }
        }
        return img.pngData() ?? Data()
    }
}

/// The rules and a picture of a game, from the setup list.
struct GameInfoSheet: View {
    let game: GameKind
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Label(game.title, systemImage: game.icon).font(.title2.weight(.semibold)).foregroundStyle(Theme.ink)
                    Text(game.facts).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                    ForEach(Array(game.rules.enumerated()), id: \.offset) { i, r in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text("\(i + 1)").font(.headline).foregroundStyle(Theme.accent).frame(width: 22)
                            Text(r).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Text("How it looks on the TV").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2).textCase(.uppercase).padding(.top, 6)
                    GameTVView(state: TVPreviews.state(for: game.rawValue), reactions: [])
                        .aspectRatio(16.0 / 9.0, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line))
                }.padding(18)
            }
            .background(Theme.bg)
            .navigationTitle("How it works").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
