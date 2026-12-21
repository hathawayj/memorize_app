import SwiftUI

@main
struct MemoryVerseTVApp: App {
    @StateObject private var receiver = TVReceiver()
    var body: some Scene {
        WindowGroup {
            ZStack {
                Color(hex: 0x0E0F10)
                TVHome(receiver: receiver)
            }
            .ignoresSafeArea()
                .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
                .preferredColorScheme(.dark)
        }
    }
}

/// Waiting screen until a phone starts a game, then the board.
struct TVHome: View {
    @ObservedObject var receiver: TVReceiver
    private let text = Color(hex: 0xE8E4DC), dim = Color(hex: 0xA39D93), gold = Color(hex: 0xD2AB61)

    var body: some View {
        if ProcessInfo.processInfo.arguments.contains("-tvDemo") {
            GameTVView(state: TVHome.demo, reactions: [Reaction(emoji: "😂", name: "Ava"), Reaction(emoji: "🔥", name: "Sam")])
        } else if let state = receiver.state {
            GameTVView(state: state, reactions: receiver.reactions)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 36) {
                Text("MemoryVerse").font(.custom("SortsMillGoudy-Regular", fixedSize: 110)).foregroundStyle(text)
                Text(receiver.host == nil ? "Ready for game night" : "Connected to \(receiver.host ?? "")’s phone")
                    .font(.system(size: 36, weight: .semibold)).tracking(4).textCase(.uppercase).foregroundStyle(dim)
                if receiver.host == nil {
                    Text("On your iPhone, open MemoryVerse › Family › Host a game, then choose “\(receiver.name)” under Big screen.")
                        .font(.system(size: 34)).foregroundStyle(dim).multilineTextAlignment(.center).frame(maxWidth: 1200)
                } else {
                    Text("Pick your verses and games on the phone. The board shows here when you start.").font(.system(size: 34)).foregroundStyle(gold)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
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
