import SwiftUI

@main
struct MemoryVerseTVApp: App {
    @StateObject private var receiver = TVReceiver()
    @StateObject private var host = TVHost()
    @StateObject private var prefs: MusicPrefs
    private let music: TVMusic
    init() {
        let p = MusicPrefs()
        _prefs = StateObject(wrappedValue: p)
        music = TVMusic(prefs: p)
    }
    var body: some Scene {
        WindowGroup {
            ZStack {
                Color(hex: 0x0E0F10)
                TVHome(receiver: receiver, host: host, prefs: prefs, music: music)
            }
            .ignoresSafeArea()
                .onAppear { UIApplication.shared.isIdleTimerDisabled = true; host.begin() }
                .onChange(of: receiver.state) { _, new in music.update(new ?? host.engine.tvState) }
                .onReceive(host.engine.objectWillChange.receive(on: DispatchQueue.main)) { _ in if receiver.state == nil { music.update(host.engine.tvState) } }
                .onChange(of: prefs.mode) { _, _ in music.refresh() }
                .onChange(of: prefs.volume) { _, _ in music.refresh() }
                .onChange(of: prefs.playlist) { _, _ in if prefs.mode == .playlist { music.refresh() } }
                .preferredColorScheme(.dark)
        }
    }
}

/// Waiting screen until a phone starts a game, then the board.
struct TVHome: View {
    @ObservedObject var receiver: TVReceiver
    @ObservedObject var host: TVHost
    @ObservedObject var prefs: MusicPrefs
    let music: TVMusic
    private let text = Color(hex: 0xE8E4DC), dim = Color(hex: 0xA39D93), gold = Color(hex: 0xD2AB61)

    var body: some View {
        if ProcessInfo.processInfo.arguments.contains("-tvMenu") {
            TVLobby(state: TVHome.demoMenu, actions: host, prefs: prefs, music: music)
        } else if ProcessInfo.processInfo.arguments.contains("-tvDemo") {
            GameTVView(state: TVHome.demo, reactions: [Reaction(emoji: "😂", name: "Ava"), Reaction(emoji: "🔥", name: "Sam")])
        } else if let state = receiver.state {
            if state.phase == .lobby && !state.menu.isEmpty {
                TVLobby(state: state, actions: receiver, prefs: prefs, music: music)
            } else {
                GameTVView(state: state, reactions: receiver.reactions)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            TVStandalone(host: host, prefs: prefs, music: music)
        }
    }
}

extension TVHome {
    /// A made-up board for checking the layout without a phone.
    static var demo: TVState {
        let a = TVPlayer(id: UUID(), name: "Josh", label: "🦊 Josh"), b = TVPlayer(id: UUID(), name: "Ava", label: "🐼 Ava"), c = TVPlayer(id: UUID(), name: "Sam", label: "🦁 Sam")
        var board = TVBoard(kicker: "Fake Verse · vote", reference: "Psalms 23:1", headline: "Which one is the real verse?")
        board.options = [TVOption(text: "The LORD is my shepherd; I shall not want."), TVOption(text: "The LORD is my guide; I shall not wander."),
                         TVOption(text: "The LORD is my shepherd; I will never lack."), TVOption(text: "My shepherd is the LORD; I shall not fear.")]
        board.answered = [a.id, b.id]
        board.deadline = Date().addingTimeInterval(18)
        return TVState(phase: .board, playing: true, code: "4821", players: [a, b, c], scores: [:], board: board)
    }
}

extension TVHome {
    static var demoMenu: TVState {
        let kinds: [(String, String, String, String, Int)] = [
            ("blankOut", "Blank Out", "Words vanish one at a time. Fill in the missing word.", "text.badge.minus", 1),
            ("scramble", "Scramble", "Put the pieces of the verse back in order.", "arrow.triangle.swap", 1),
            ("whereIsIt", "Where Is It?", "Hear the verse, find where it comes from.", "magnifyingglass", 1),
            ("chain", "Chain Recite", "The family says the verse together, a part each.", "link", 1),
            ("sayIt", "Say It", "One person at a time says it from memory.", "mic", 1),
            ("discuss", "Discuss", "A question to talk about. No points.", "bubble.left.and.bubble.right", 1),
            ("fakeVerse", "Fake Verse", "Everyone writes a fake phrase. Can you spot the real one?", "theatermasks", 3),
            ("duel", "Verse Duel", "Two players race to rebuild the verse.", "bolt.horizontal", 2),
            ("coverMe", "Cover Me", "Teams. Each player knows a word their teammate is missing.", "person.2", 2),
            ("remix", "Say It Your Way", "Say the verse as a movie trailer or a weather report.", "wand.and.stars", 3),
            ("lastWord", "Last Word Standing", "One word each around the table. Miss it and you're out.", "person.fill.xmark", 2),
            ("beatClock", "Beat the Clock", "Sixty seconds. Fill in as many missing words as you can.", "timer", 1)]
        var s = TVState(phase: .lobby, code: "4821", players: ["🦊 Josh", "🐼 Ava", "🦁 Sam"].map { TVPlayer(id: UUID(), name: $0, label: $0) })
        let cat: [String: (String, String)] = ["blankOut": ("Fill the Blanks", "text.badge.minus"), "beatClock": ("Fill the Blanks", "text.badge.minus"), "lastWord": ("Fill the Blanks", "text.badge.minus"),
            "scramble": ("Put It in Order", "arrow.up.arrow.down"), "wordScramble": ("Put It in Order", "arrow.up.arrow.down"), "whereIsIt": ("Know Where It Is", "magnifyingglass"),
            "fakeVerse": ("Bluff & Laugh", "theatermasks"), "remix": ("Bluff & Laugh", "theatermasks"), "findFaker": ("Bluff & Laugh", "theatermasks"), "drawVerse": ("Bluff & Laugh", "theatermasks")]
        let order = ["blankOut", "beatClock", "lastWord", "scramble", "wordScramble", "whereIsIt", "fakeVerse", "remix", "findFaker", "drawVerse", "chain", "coverMe", "duel", "sayIt", "discuss"]
        let byID = Dictionary(uniqueKeysWithValues: (kinds + [("wordScramble", "Word Scramble", "Every word is its own tile. Put the words back in order.", "textformat.abc", 1),
            ("findFaker", "Find the Faker", "Everyone but one person sees the verse. Add a word, then find the faker.", "person.fill.questionmark", 3),
            ("drawVerse", "Draw the Verse", "Draw a verse with no words. Can the others tell which verse it is?", "scribble", 3)]).map { ($0.0, $0) })
        s.menu = order.enumerated().compactMap { i, id in byID[id].map { k in
            TVGame(id: k.0, title: k.1, blurb: k.2, icon: k.3, minPlayers: k.4, picked: [0, 2, 6, 11].contains(i), category: cat[id]?.0 ?? "Together & Face-off", categoryIcon: cat[id]?.1 ?? "person.3",
                   rules: ["Sample rule one for \(k.1).", "Sample rule two: everyone answers on their own phone.", "Fastest correct answer scores most."], facts: "\(k.4)–8 players · about 5 minutes") } }
        s.verseMenu = [TVVerse(id: "a", ref: "Psalms 23:1", preview: "The LORD is my shepherd; I shall not want.", owner: "", picked: true),
                       TVVerse(id: "b", ref: "John 3:16", preview: "For God so loved the world, that he gave his only begotten Son…", owner: "Ava", picked: true),
                       TVVerse(id: "c", ref: "Proverbs 3:5", preview: "Trust in the LORD with all thine heart; and lean not unto thine own understanding.", owner: "Sam", picked: false)]
        s.seats = [TVSeat(id: "1", label: "🦊 Josh", onPhone: "", playing: true), TVSeat(id: "2", label: "🐼 Ava", onPhone: "Ava", playing: true), TVSeat(id: "3", label: "🦁 Sam", onPhone: "Sam", playing: false)]
        s.canStart = true
        return s
    }
}

/// The menu on the TV: every game, picked with the Siri Remote. The phone keeps the rules and runs the game.
struct TVLobby: View {
    let state: TVState
    let actions: LobbyActions
    @ObservedObject var prefs: MusicPrefs
    let music: TVMusic
    @ObservedObject private var engine = GameEngine.shared
    private let text = Color(hex: 0xE8E4DC), dim = Color(hex: 0xA39D93), gold = Color(hex: 0xD2AB61), warn = Color(hex: 0xE5806B)
    @FocusState private var focused: String?
    @State private var tab: Tab = ProcessInfo.processInfo.arguments.contains("-tvVerses") ? .verses : (ProcessInfo.processInfo.arguments.contains("-tvPlayers") ? .players : (ProcessInfo.processInfo.arguments.contains("-tvMusic") ? .music : (ProcessInfo.processInfo.arguments.contains("-tvSettings") ? .settings : .games)))
    enum Tab { case games, verses, players, music, settings }
    @State private var category = ""
    @State private var lastGame = ""
    /// The menu groups, in the order the phone sent the games.
    private var categories: [(title: String, icon: String)] {
        var seen = Set<String>(), out: [(String, String)] = []
        for g in state.menu where !g.category.isEmpty && seen.insert(g.category).inserted { out.append((g.category, g.categoryIcon)) }
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Pick tonight’s games").font(.custom("SortsMillGoudy-Regular", fixedSize: 56)).foregroundStyle(text)
                    Text(state.players.isEmpty ? "Others join from MemoryVerse › Games › Join a game, code \(state.code)" : state.players.map(\.label).joined(separator: "   "))
                        .font(.system(size: 30)).foregroundStyle(state.players.isEmpty ? dim : gold)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    Button { actions.start() } label: { Text("Start  ▶").font(.system(size: 38, weight: .bold)).padding(.horizontal, 28).padding(.vertical, 8) }
                        .disabled(!state.canStart)
                    if !state.lobbyNote.isEmpty { Text(state.lobbyNote).font(.system(size: 26)).foregroundStyle(warn) }
                    else { Text("\(state.menu.filter(\.picked).count) picked").font(.system(size: 26)).foregroundStyle(dim) }
                }
            }
            HStack(spacing: 16) {
                tabButton(.games, "Games", "\(state.menu.filter(\.picked).count) picked")
                tabButton(.verses, "Verses", "\(state.verseMenu.filter(\.picked).count) picked")
                tabButton(.players, "Players", "\(state.seats.filter(\.playing).count) playing")
                tabButton(.music, "Music", prefs.mode == .off ? "off" : (prefs.mode == .auto ? "auto" : "\(prefs.playlist.count) songs"))
                Spacer()
                tabButton(.settings, "Settings", "")
            }.focusSection()
            switch tab {
            case .games:
                let cats = categories
                HStack(spacing: 14) {
                    ForEach(cats, id: \.title) { c in
                        Button { category = c.title } label: {
                            HStack(spacing: 10) {
                                Image(systemName: c.icon).font(.system(size: 26))
                                Text(c.title).font(.system(size: 28, weight: category == c.title ? .bold : .regular))
                                Text("\(state.menu.filter { $0.category == c.title && $0.picked }.count)").font(.system(size: 24)).foregroundStyle(dim)
                            }.padding(.horizontal, 20).padding(.vertical, 10).foregroundStyle(category == c.title ? gold : text)
                                .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(category == c.title ? 0.12 : 0.04)))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(category == c.title ? gold : Color.clear, lineWidth: 3))
                        }.buttonStyle(MenuCardStyle()).focused($focused, equals: "cat-\(c.title)")
                    }
                }.focusSection()
                HStack(alignment: .top, spacing: 40) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 24), count: 2), spacing: 24) {
                        ForEach(state.menu.filter { $0.category == (category.isEmpty ? (cats.first?.title ?? "") : category) }) { g in
                            Button { actions.toggle(g.id) } label: { card(g) }
                                .buttonStyle(MenuCardStyle()).focused($focused, equals: g.id)
                        }
                    }
                    if let g = state.menu.first(where: { $0.id == (focused ?? lastGame) }) ?? state.menu.first(where: { $0.id == lastGame }) { detail(g) }
                }.focusSection()
            case .verses:
                if state.verseMenu.isEmpty { Text("No verses yet. Add verses in the Library on the phone, or ask players to share theirs.").font(.system(size: 30)).foregroundStyle(dim) }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 28), count: 3), spacing: 28) {
                    ForEach(state.verseMenu) { v in
                        Button { actions.toggleVerse(v.id) } label: { verseCard(v) }
                            .buttonStyle(MenuCardStyle()).focused($focused, equals: v.id)
                    }
                }.focusSection()
            case .music: musicPage
            case .settings: settingsPage
            case .players:
                if state.seats.isEmpty { Text("Nobody yet. Players join from MemoryVerse › Games › Join a game, code \(state.code).").font(.system(size: 30)).foregroundStyle(dim) }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 28), count: 3), spacing: 28) {
                    ForEach(state.seats) { p in
                        Button { actions.togglePlayer(p.id) } label: { seatCard(p) }
                            .buttonStyle(MenuCardStyle()).focused($focused, equals: p.id)
                    }
                }.focusSection()
            }
            Spacer(minLength: 0)
            Text("Move with the remote and click to add or remove. Press ▶︎ to start. Menu takes you back to the tabs.").font(.system(size: 26)).foregroundStyle(dim)
        }
        .padding(.horizontal, 90).padding(.vertical, 36)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onChange(of: focused) { _, f in
            guard let f else { return }
            if state.menu.contains(where: { $0.id == f }) { lastGame = f }
            // Moving onto a tab or a category opens it, so pushing down always goes straight to what's inside.
            switch f {
            case "tab-Games": tab = .games
            case "tab-Verses": tab = .verses
            case "tab-Players": tab = .players
            case "tab-Music": tab = .music
            case "tab-Settings": tab = .settings
            default: if f.hasPrefix("cat-") { category = String(f.dropFirst(4)) }
            }
        }
        .onExitCommand { if prefs.previewing != nil { music.stopPreview() } else { focused = tab == .games ? "tab-Games" : (tab == .verses ? "tab-Verses" : (tab == .players ? "tab-Players" : (tab == .music ? "tab-Music" : "tab-Settings"))) } }
        .onPlayPauseCommand {
            if tab == .music, let f = focused, f.hasPrefix("song-") { music.preview(String(f.dropFirst(5))) }
            else if state.canStart { actions.start() }
        }
        .onAppear { focused = tab == .music ? "song-\(TVSong.hymns[0].id)" : (tab == .settings ? "set-music-0" : state.menu.first?.id); lastGame = state.menu.first?.id ?? ""; category = categories.first?.title ?? "" }
    }

    /// The rules and a picture of the game, shown beside the menu while a game is highlighted.
    private func detail(_ g: TVGame) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Image(systemName: g.icon).font(.system(size: 36)).foregroundStyle(gold)
                Text(g.title).font(.custom("SortsMillGoudy-Regular", fixedSize: 46)).foregroundStyle(text)
            }
            Text(g.facts).font(.system(size: 26, weight: .semibold)).foregroundStyle(gold)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(g.rules.enumerated()), id: \.offset) { i, r in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(i + 1)").font(.system(size: 24, weight: .bold)).foregroundStyle(gold).frame(width: 26)
                        Text(r).font(.system(size: 26)).foregroundStyle(text).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Text("How it looks on the TV").font(.system(size: 22, weight: .semibold)).tracking(2).textCase(.uppercase).foregroundStyle(dim).padding(.top, 4)
            GameTVView(state: TVPreviews.state(for: g.id), reactions: [])
                .frame(width: 600, height: 337.5).clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.18), lineWidth: 2))
        }
        .padding(22).frame(width: 660, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 22).fill(Color.white.opacity(0.05)))
    }

    // MARK: Music

    private var musicPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                ForEach(MusicPrefs.Mode.allCases, id: \.self) { m in
                    Button { prefs.mode = m } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(m.title).font(.system(size: 30, weight: prefs.mode == m ? .bold : .semibold))
                            Text(m.blurb).font(.system(size: 22)).foregroundStyle(dim)
                        }
                        .foregroundStyle(prefs.mode == m ? gold : text)
                        .padding(.horizontal, 24).padding(.vertical, 14).frame(width: 400, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(prefs.mode == m ? 0.12 : 0.04)))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(prefs.mode == m ? gold : Color.clear, lineWidth: 3))
                    }.buttonStyle(MenuCardStyle()).focused($focused, equals: "mode-\(m.rawValue)")
                }
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    Text("Volume").font(.system(size: 24)).foregroundStyle(dim).lineLimit(1).fixedSize()
                    ForEach(MusicPrefs.Volume.allCases, id: \.self) { v in
                        Button { prefs.volume = v } label: {
                            Text(v.title).font(.system(size: 26, weight: prefs.volume == v ? .bold : .regular)).foregroundStyle(prefs.volume == v ? gold : text).lineLimit(1).fixedSize()
                                .padding(.horizontal, 20).padding(.vertical, 10)
                                .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(prefs.volume == v ? 0.12 : 0.04)))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(prefs.volume == v ? gold : Color.clear, lineWidth: 3))
                        }.buttonStyle(MenuCardStyle()).focused($focused, equals: "vol-\(v.rawValue)")
                    }
                }
            }.focusSection()
            HStack(spacing: 14) {
                Text("Hymns").font(.system(size: 30, weight: .semibold))
                Text("Public-domain tunes on a soft harp").font(.system(size: 22)).foregroundStyle(dim)
                Spacer()
                chip("All hymns", "chip-all") { prefs.playlist.formUnion(TVSong.hymns.map(\.id)) }
                chip("Loops too", "chip-loops") { prefs.playlist.formUnion(TVSong.loops.map(\.id)) }
                chip("Clear", "chip-none") { prefs.playlist = [] }
            }.focusSection()
            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 22), count: 2), spacing: 16) {
                    ForEach(TVSong.hymns + TVSong.loops) { s in songRow(s) }
                }.padding(.vertical, 8).padding(.horizontal, 10)
            }.focusSection()
            Text("Hymn tunes: public-domain settings from the Mutopia Project, played by a synthesised harp (How Firm a Foundation: CC BY-SA 2.0, credited to Mutopia). Loops made for MemoryVerse. Click to add to your playlist, press ▶︎ on a song to hear it.")
                .font(.system(size: 20)).foregroundStyle(dim.opacity(0.8))
        }
    }

    // MARK: Settings

    private var isDev: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }
    private var version: String {
        let i = Bundle.main.infoDictionary
        return "\(i?["CFBundleShortVersionString"] as? String ?? "1.0") (\(i?["CFBundleVersion"] as? String ?? "1"))" + (isDev ? " · dev build" : "")
    }

    private func setting(_ title: String, _ note: String, _ id: String, options: [(String, Bool)], pick: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 32, weight: .semibold)).foregroundStyle(text)
                Text(note).font(.system(size: 22)).foregroundStyle(dim)
            }
            Spacer()
            ForEach(Array(options.enumerated()), id: \.offset) { i, o in
                Button { pick(i) } label: {
                    Text(o.0).font(.system(size: 28, weight: o.1 ? .bold : .regular)).foregroundStyle(o.1 ? gold : text).lineLimit(1).fixedSize()
                        .padding(.horizontal, 26).padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(o.1 ? 0.12 : 0.04)))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(o.1 ? gold : Color.clear, lineWidth: 3))
                }.buttonStyle(MenuCardStyle()).focused($focused, equals: "\(id)-\(i)")
            }
        }
        .padding(.horizontal, 28).padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(0.04)))
    }

    private var settingsPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            setting("Music", "What plays behind the game", "set-music", options: MusicPrefs.Mode.allCases.map { ($0 == .auto ? "Auto" : ($0 == .playlist ? "Playlist" : "Off"), prefs.mode == $0) }) { prefs.mode = MusicPrefs.Mode.allCases[$0] }.focusSection()
            setting("Volume", "Keep it low enough to talk over", "set-vol", options: MusicPrefs.Volume.allCases.map { ($0.title, prefs.volume == $0) }) { prefs.volume = MusicPrefs.Volume.allCases[$0] }.focusSection()
            setting("Rules card", "Show a quick “how this works” before each game", "set-rules", options: [("On", engine.showRules), ("Off", !engine.showRules)]) {
                engine.showRules = $0 == 0; UserDefaults.standard.set(engine.showRules, forKey: "mv.game.rules") }.focusSection()
            setting("Move on by itself", "After each answer, go to the next round without a click", "set-auto", options: [("Off", !engine.autoAdvance), ("On", engine.autoAdvance)]) {
                engine.autoAdvance = $0 == 1; UserDefaults.standard.set(engine.autoAdvance, forKey: "mv.tv.auto"); UserDefaults.standard.set(engine.autoAdvance, forKey: "mv.game.auto") }.focusSection()
            setting("Start fresh", "Back to the starting games, verses and music", "set-reset", options: [("Reset choices", false)]) {
                _ in for k in ["mv.tv.plan", "mv.tv.auto", "mv.game.auto", "mv.game.rules", "mv.tv.music.mode", "mv.tv.music.volume", "mv.tv.music.playlist"] { UserDefaults.standard.removeObject(forKey: k) }
                engine.showRules = true; engine.autoAdvance = false
                prefs.mode = .auto; prefs.volume = .medium; prefs.playlist = Set(TVSong.hymns.prefix(6).map(\.id))
                engine.plan = [.blankOut, .whereIsIt, .fakeVerse, .jumble] }.focusSection()
            VStack(alignment: .leading, spacing: 6) {
                Text("MemoryVerse for Apple TV \(version)").font(.system(size: 24, weight: .semibold)).foregroundStyle(dim)
                Text("Join code tonight: \(state.code). Scripture is the King James Version. Music: Mutopia Project hymn settings, harp sounds made for this app.")
                    .font(.system(size: 22)).foregroundStyle(dim.opacity(0.8))
            }.padding(.horizontal, 28).padding(.top, 6)
        }
    }

    private func chip(_ title: String, _ id: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 24)).foregroundStyle(text).padding(.horizontal, 20).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.06)))
        }.buttonStyle(MenuCardStyle()).focused($focused, equals: id)
    }

    private func songRow(_ s: TVSong) -> some View {
        let on = prefs.playlist.contains(s.id), playing = prefs.previewing == s.id
        return HStack(spacing: 10) {
            Button { prefs.toggle(s.id) } label: {
                HStack(spacing: 16) {
                    Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 34)).foregroundStyle(on ? gold : dim.opacity(0.5))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(s.title).font(.system(size: 29, weight: .semibold)).foregroundStyle(text).lineLimit(1).minimumScaleFactor(0.7)
                        Text(s.detail).font(.system(size: 20)).foregroundStyle(dim).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Text(s.length).font(.system(size: 22).monospacedDigit()).foregroundStyle(dim)
                }
                .padding(.horizontal, 20).padding(.vertical, 14).frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(on ? 0.1 : 0.04)))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(on ? gold : Color.clear, lineWidth: 3))
            }.buttonStyle(MenuCardStyle()).focused($focused, equals: "song-\(s.id)")
            Button { music.preview(s.id) } label: {
                Image(systemName: playing ? "stop.fill" : "play.fill").font(.system(size: 28)).foregroundStyle(playing ? gold : text)
                    .frame(width: 70, height: 70).background(Circle().fill(Color.white.opacity(playing ? 0.18 : 0.06)))
            }.buttonStyle(MenuCardStyle()).focused($focused, equals: "play-\(s.id)")
        }
    }

    private func tabButton(_ t: Tab, _ title: String, _ count: String) -> some View {
        Button { tab = t } label: {
            HStack(spacing: 12) {
                Text(title).font(.system(size: 32, weight: tab == t ? .bold : .regular))
                Text(count).font(.system(size: 24)).foregroundStyle(dim)
            }.padding(.horizontal, 26).padding(.vertical, 12).foregroundStyle(tab == t ? gold : text)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(tab == t ? 0.12 : 0.04)))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(tab == t ? gold : Color.clear, lineWidth: 3))
        }.buttonStyle(MenuCardStyle()).focused($focused, equals: "tab-\(title)")
    }

    private func verseCard(_ v: TVVerse) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(v.ref).font(.custom("SortsMillGoudy-Regular", fixedSize: 38)).foregroundStyle(text)
                Spacer()
                Image(systemName: v.picked ? "checkmark.circle.fill" : "circle").font(.system(size: 34)).foregroundStyle(v.picked ? gold : dim.opacity(0.5))
            }
            Text(v.preview).font(.system(size: 22)).foregroundStyle(dim).lineLimit(2)
            if !v.owner.isEmpty { Text("Shared by \(v.owner)").font(.system(size: 22, weight: .semibold)).foregroundStyle(gold) }
            Spacer(minLength: 0)
        }
        .padding(22).frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(v.picked ? 0.1 : 0.04)))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(v.picked ? gold : Color.clear, lineWidth: 3))
    }

    private func seatCard(_ p: TVSeat) -> some View {
        HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(p.label).font(.system(size: 38, weight: .semibold)).foregroundStyle(p.playing ? text : dim)
                Text(p.playing ? (p.onPhone.isEmpty ? "On the host phone" : "On \(p.onPhone)’s phone") : "Sitting out").font(.system(size: 24)).foregroundStyle(p.playing ? dim : warn)
            }
            Spacer()
            Image(systemName: p.playing ? "checkmark.circle.fill" : "circle").font(.system(size: 38)).foregroundStyle(p.playing ? gold : dim.opacity(0.5))
        }
        .padding(24).frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(p.playing ? 0.1 : 0.04)))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(p.playing ? gold : Color.clear, lineWidth: 3))
    }

    private func card(_ g: TVGame) -> some View {
        let short = state.players.count < g.minPlayers
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: g.icon).font(.system(size: 34)).foregroundStyle(g.picked ? gold : dim)
                Spacer()
                Image(systemName: g.picked ? "checkmark.circle.fill" : "circle").font(.system(size: 34)).foregroundStyle(g.picked ? gold : dim.opacity(0.5))
            }
            Text(g.title).font(.system(size: 32, weight: .semibold)).foregroundStyle(text).lineLimit(1).minimumScaleFactor(0.7)
            Text(g.blurb).font(.system(size: 22)).foregroundStyle(dim).lineLimit(3).fixedSize(horizontal: false, vertical: true)
            if short { Text("Needs \(g.minPlayers)+ players").font(.system(size: 22, weight: .semibold)).foregroundStyle(warn) }
            Spacer(minLength: 0)
        }
        .padding(22).frame(maxWidth: .infinity, minHeight: 190, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(g.picked ? 0.1 : 0.04)))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(g.picked ? gold : Color.clear, lineWidth: 3))
    }
}

/// Focus look for the menu: the card grows and gets a bright edge, and its text stays readable.
struct MenuCardStyle: ButtonStyle {
    @Environment(\.isFocused) private var focused
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white, lineWidth: focused ? 6 : 0))
            .scaleEffect(focused ? 1.06 : 1)
            .shadow(color: .black.opacity(focused ? 0.5 : 0), radius: 24, y: 12)
            .animation(.easeOut(duration: 0.15), value: focused)
    }
}


/// The Apple TV running game night by itself: the lobby, then the board, with the remote moving things along.
struct TVStandalone: View {
    @ObservedObject var host: TVHost
    @ObservedObject var prefs: MusicPrefs
    let music: TVMusic
    @State private var paused = false
    @FocusState private var focus: String?
    private let text = Color(hex: 0xE8E4DC), dim = Color(hex: 0xA39D93), gold = Color(hex: 0xD2AB61)

    var body: some View {
        let engine = host.engine
        let state = engine.tvState
        ZStack {
            if engine.phase == .lobby {
                TVLobby(state: state, actions: host, prefs: prefs, music: music)
            } else {
                GameTVView(state: state, reactions: engine.reactions).frame(maxWidth: .infinity, maxHeight: .infinity)
                Button { host.advance() } label: { Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle()) }
                    .buttonStyle(QuietStyle()).focused($focus, equals: "stage").disabled(paused || engine.phase == .wrap)
                if engine.phase != .wrap && !paused {
                    VStack { Spacer(); HStack { Spacer()
                        Text("Click: \(engine.nextLabel)   ·   Menu: options").font(.system(size: 24, weight: .semibold)).foregroundStyle(dim)
                            .padding(.horizontal, 20).padding(.vertical, 10).background(Capsule().fill(Color.black.opacity(0.45)))
                    } }.padding(40).allowsHitTesting(false)
                }
                if paused { overlay(title: "Paused", sub: nil, items: pauseItems) }
                else if engine.phase == .wrap { overlay(title: "That was a good night", sub: "Scores are saved in the phones' game history.", items: wrapItems) }
            }
        }
        .onExitCommand { if engine.phase != .lobby && engine.phase != .wrap { paused.toggle() } }
        .onPlayPauseCommand { if engine.phase != .lobby && !paused && engine.phase != .wrap { host.advance() } }
        .onChange(of: engine.phase) { _, p in paused = false; if p != .lobby { focus = p == .wrap ? "item-0" : "stage" } }
        .onChange(of: paused) { _, p in focus = p ? "item-0" : "stage" }
    }

    private struct Item { let title: String; let note: String; let warn: Bool; let action: () -> Void }

    private var pauseItems: [Item] {
        var out = [Item(title: "Resume", note: "", warn: false) { paused = false }]
        if let next = host.engine.nextGameTitle { out.append(Item(title: "Skip to \(next)", note: "", warn: false) { paused = false; host.skipGame() }) }
        else { out.append(Item(title: "Skip to the end", note: "", warn: false) { paused = false; host.skipGame() }) }
        out.append(Item(title: "Move on by itself", note: host.autoAdvance ? "On" : "Off", warn: false) { host.setAutoAdvance(!host.autoAdvance) })
        out.append(Item(title: "End the night", note: "Back to the game list", warn: true) { paused = false; host.backToLobby() })
        return out
    }
    private var wrapItems: [Item] { [Item(title: "Play again", note: "Same group, same verses", warn: false) { host.playAgain() },
                                     Item(title: "Change the games", note: "Back to the list", warn: false) { host.backToLobby() }] }

    private func overlay(title: String, sub: String?, items: [Item]) -> some View {
        ZStack {
            Color.black.opacity(0.7).ignoresSafeArea()
            VStack(spacing: 16) {
                Text(title).font(.custom("SortsMillGoudy-Regular", fixedSize: 80)).foregroundStyle(text)
                if let sub { Text(sub).font(.system(size: 28)).foregroundStyle(dim) }
                ForEach(Array(items.enumerated()), id: \.offset) { i, it in
                    Button(action: it.action) {
                        HStack { Text(it.title).font(.system(size: 36, weight: .semibold)).foregroundStyle(it.warn ? Color(hex: 0xE5806B) : text); Spacer()
                            Text(it.note).font(.system(size: 26)).foregroundStyle(dim) }
                            .padding(.horizontal, 32).padding(.vertical, 20).frame(width: 760)
                            .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(0.1)))
                    }.buttonStyle(MenuCardStyle()).focused($focus, equals: "item-\(i)")
                }
            }
        }
    }
}

/// No visible change when focused: the whole screen is one click target.
struct QuietStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}
