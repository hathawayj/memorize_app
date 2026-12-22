import Foundation

/// What the group can do from the lobby with the remote. The Apple TV either runs the game itself (TVHost)
/// or relays the choice to the phone that is hosting (TVReceiver).
@MainActor
protocol LobbyActions: AnyObject {
    func toggle(_ game: String)
    func start()
    func toggleVerse(_ id: String)
    func togglePlayer(_ id: String)
}

extension TVReceiver: LobbyActions {}
