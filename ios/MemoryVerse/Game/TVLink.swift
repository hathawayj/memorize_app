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
    private var registration: AnyObject?
    private weak var registeredOn: UIViewController?
    /// True while this app has asked the system for a TV screen of its own.
    @Published private(set) var registered = false

    /// iOS 27 only gives the app a second screen when the app registers what to draw there (earlier versions
    /// ask the app delegate by themselves). Call this when a game starts; the TV then shows the board while
    /// the phone stays free. Without it the TV just copies the phone.
    func registerTV() {
        #if !targetEnvironment(macCatalyst)
        guard #available(iOS 27.0, *) else { registered = true; return }
        guard let root = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.session.role == .windowApplication })?.windows.first(where: \.isKeyWindow)?.rootViewController
            ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first?.windows.first?.rootViewController else { return }
        if registeredOn === root, registration != nil { return }
        unregisterTV()
        let configuration = UISceneConfiguration()
        configuration.delegateClass = TVSceneDelegate.self
        registration = root.registerSceneAccessory(.externalNonInteractive(sceneConfiguration: configuration))
        registeredOn = root
        registered = true
        #endif
    }

    func unregisterTV() {
        #if !targetEnvironment(macCatalyst)
        if #available(iOS 27.0, *), let r = registration as? UISceneAccessoryRegistration { registeredOn?.unregisterSceneAccessory(r) }
        #endif
        registration = nil; registeredOn = nil; registered = false
    }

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
