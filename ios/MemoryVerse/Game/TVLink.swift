import SwiftUI
import UIKit

/// What the phone knows about a TV right now.
/// - separate: the system gave the app a second screen, so the TV shows the board and the phone stays a controller.
/// - mirroring: the phone's own screen is being copied to a TV (or recorded). The TV shows whatever the phone shows.
/// - none: nothing is connected.
@MainActor
final class TVLink: ObservableObject {
    static let shared = TVLink()
    enum State { case none, mirroring, separate }
    @Published private(set) var state: State = .none
    /// While true the whole app may turn to landscape (the full-screen board).
    static var landscapeOnly = false

    private var tokens: [NSObjectProtocol] = []

    private init() {
        let nc = NotificationCenter.default
        for name in [UIScene.willConnectNotification, UIScene.didDisconnectNotification, UIScreen.capturedDidChangeNotification,
                     UIScreen.didConnectNotification, UIScreen.didDisconnectNotification] {
            tokens.append(nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.refresh() }
            })
        }
        refresh()
    }

    func refresh() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if scenes.contains(where: { $0.session.role == .windowExternalDisplayNonInteractive }) { state = .separate; return }
        state = scenes.contains(where: { $0.screen.isCaptured }) ? .mirroring : .none
    }

    /// Asks iOS to turn the app to landscape (or back to portrait) for the full-screen board.
    static func rotate(toLandscape: Bool) {
        landscapeOnly = toLandscape
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first(where: { $0.session.role == .windowApplication }) else { return }
        scene.windows.first?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: toLandscape ? .landscape : .portrait)) { _ in }
    }
}
