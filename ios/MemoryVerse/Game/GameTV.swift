import SwiftUI
import UIKit

/// A TV connected by AirPlay or a cable: the app draws the game there, and the phone stays the host.
final class TVSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let ws = scene as? UIWindowScene else { return }
        let w = UIWindow(windowScene: ws)
        w.rootViewController = UIHostingController(rootView: TVRoot())
        w.isHidden = false
        window = w
    }
}

private struct TVRoot: View {
    @ObservedObject private var engine = GameEngine.shared
    var body: some View { GameTVView(state: engine.tvState, reactions: engine.reactions).background(Color(hex: 0x0E0F10)).ignoresSafeArea() }
}
