import SwiftUI

@main
struct MemoryVerseApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            Group {
                if ProcessInfo.processInfo.arguments.contains("-widgetGallery") { WidgetGallery() } else { RootView() }
            }
                .environmentObject(model)
                .onChange(of: scenePhase) { _, phase in if phase == .active { Task { await CloudSync.shared.syncNow() } } }
                .task {
                    CloudSync.shared.start(model: model)
                    // Debug hook: runs the widget's Done button logic without a widget.
                    if ProcessInfo.processInfo.arguments.contains("-testIntent"), let card = model.profile.currentCard(on: model.day) {
                        var intent = CountCardIntent(); intent.cardID = card.id
                        _ = try? await intent.perform()
                        model.refresh()
                    }
                    if ProcessInfo.processInfo.arguments.contains("-sampleData") && !model.hasExampleBox { await model.addExampleBox(select: true) }
                    if ProcessInfo.processInfo.arguments.contains("-gameSelfTest") { NSLog("GAMETEST %@", GameEngine.selfTest())
                        NSLog("GAMETEST blanks %@", GameEngine.shared.blankStats("For God so loved the world, that he gave his only begotten Son, that whosoever believeth in him should not perish, but have everlasting life."))
                        let st = GameEngine.shared.tvState
                        if let d = try? JSONEncoder().encode(TVMsg.state(st, deadlineLeft: 12)), case .state(let back, let left)? = try? JSONDecoder().decode(TVMsg.self, from: d) { NSLog("GAMETEST tvwire roundtrip=%@ bytes=%d left=%@", back == st ? "equal" : "DIFFERENT", d.count, String(describing: left)) } else { NSLog("GAMETEST tvwire FAILED to encode/decode") } }
                    if ProcessInfo.processInfo.arguments.contains("-seedHistory") && GameHistory.load().isEmpty {
                        let names = [("Josh", "🦊"), ("Ava", "🐼"), ("Sam", "🦁"), ("Mia", "🐸")]
                        for n in 0..<4 {
                            let people = names.enumerated().map { i, p in GameSession.Person(key: "guest:\(p.0.lowercased())", name: p.0, emoji: p.1, points: 40 + ((i * 7 + n * 13) % 50), right: 8 + i + n, wrong: 4 - (i % 3)) }
                            GameHistory.add(GameSession(date: Date().addingTimeInterval(Double(-n) * 86_400 * 3), verses: ["Psalms 23:1", "John 3:16"], people: people,
                                                        games: [.init(game: "fakeVerse", points: [:]), .init(game: "duel", points: [:]), .init(game: n % 2 == 0 ? "lastWord" : "beatClock", points: [:])],
                                                        awards: ["🦊 Josh: best faker, fooled 3"], verseTally: ["Psalms 23:1": [9, 1 + n], "John 3:16": [4, 5 + n]]))
                        }
                    }
                    if ProcessInfo.processInfo.arguments.contains("-shareSelfTest") { NSLog("SHARETEST %@", model.shareSelfTest()) }
                    // Test hook: -importFile /path/to/file.epub reads that file as if it was opened in the app.
                    if let i = ProcessInfo.processInfo.arguments.firstIndex(of: "-importFile"), let path = ProcessInfo.processInfo.arguments[safe: i + 1] {
                        model.pendingImport = [URL(fileURLWithPath: path)]; model.tab = .library
                    }
                    if let tab = ProcessInfo.processInfo.arguments.firstIndex(of: "-tab").flatMap({ i in ProcessInfo.processInfo.arguments[safe: i + 1] }),
                       let t = AppTab(rawValue: tab) { model.tab = t }
                }
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
