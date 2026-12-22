import Foundation
import MultipeerConnectivity
import Combine

/// The phone side of the Apple TV app: finds MemoryVerse on an Apple TV nearby and keeps it drawing the game.
/// The TV never decides anything. It only receives what to draw.
@MainActor
final class TVCast: NSObject, ObservableObject {
    static let shared = TVCast()
    private static let service = "mvtv"
    private static let lastKey = "mv.tv.last"

    @Published private(set) var found: [FoundHost] = []
    /// The Apple TV that is showing the game now.
    @Published private(set) var connected: String?
    @Published private(set) var message = ""
    /// The group picked a game, or pressed Start, with the Apple TV remote.
    var onToggle: ((String) -> Void)?
    var onStart: (() -> Void)?
    var onToggleVerse: ((String) -> Void)?
    var onTogglePlayer: ((String) -> Void)?

    private let me = MCPeerID(displayName: "Phone·\(Int.random(in: 100...999))")
    private var session: MCSession?
    private var browser: MCNearbyServiceBrowser?
    private var target: MCPeerID?
    private var watchers: [AnyCancellable] = []
    private var lastSent: TVState?
    private var sentReactions: Set<UUID> = []
    private var wantsAuto = true

    func start() {
        guard browser == nil else { return }
        let s = MCSession(peer: me, securityIdentity: nil, encryptionPreference: .required)
        s.delegate = self; session = s
        let b = MCNearbyServiceBrowser(peer: me, serviceType: Self.service)
        b.delegate = self; b.startBrowsingForPeers(); browser = b
        watchers = [
            GameEngine.shared.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in Task { @MainActor in self?.push() } },
            GameEngine.shared.$reactions.receive(on: DispatchQueue.main).sink { [weak self] list in self?.pushReactions(list) }
        ]
    }

    func stop() {
        session?.disconnect(); browser?.stopBrowsingForPeers()
        session = nil; browser = nil; target = nil; watchers = []; found = []; connected = nil; message = ""
        lastSent = nil; sentReactions = []; wantsAuto = true
    }

    func connect(_ tv: FoundHost) {
        guard let s = session, let b = browser else { return }
        NSLog("TVCAST invite %@", tv.name)
        target = tv.id; message = "Connecting to \(tv.name)…"
        b.invitePeer(tv.id, to: s, withContext: nil, timeout: 20)
    }

    func disconnect() {
        wantsAuto = false
        session?.disconnect(); connected = nil; target = nil; message = ""
        // A new session so the TV can be picked again.
        let s = MCSession(peer: me, securityIdentity: nil, encryptionPreference: .required)
        s.delegate = self; session = s; lastSent = nil
    }

    private func send(_ m: TVMsg) {
        guard let s = session, !s.connectedPeers.isEmpty, let data = try? JSONEncoder().encode(m) else { return }
        try? s.send(data, toPeers: s.connectedPeers, with: .reliable)
    }

    private func push(force: Bool = false) {
        guard connected != nil else { return }
        var state = GameEngine.shared.tvState
        let left = state.board.deadline.map { max(0, $0.timeIntervalSinceNow) }
        state.board.deadline = nil
        if !force, state == lastSent, left == nil { return }
        lastSent = state
        send(.state(state, deadlineLeft: left))
    }

    private func pushReactions(_ list: [Reaction]) {
        guard connected != nil else { return }
        for r in list where !sentReactions.contains(r.id) {
            sentReactions.insert(r.id); send(.reaction(emoji: r.emoji, name: r.name))
        }
    }
}

extension TVCast: MCSessionDelegate {
    nonisolated func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        Task { @MainActor in
            switch state {
            case .connected:
                NSLog("TVCAST connected %@", peerID.displayName)
                connected = peerID.displayName; message = ""; lastSent = nil
                UserDefaults.standard.set(peerID.displayName, forKey: Self.lastKey)
                send(.hello("MemoryVerse")); push(force: true)
            case .notConnected:
                if connected == peerID.displayName { connected = nil; message = "The Apple TV disconnected." }
                else if connected == nil, target == peerID { target = nil; message = "Couldn't connect to \(peerID.displayName). Make sure the phone and TV are on the same Wi-Fi, and that MemoryVerse is open on the TV." }
            default: break
            }
        }
    }
    nonisolated func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        guard let m = try? JSONDecoder().decode(TVMsg.self, from: data) else { return }
        Task { @MainActor in
            switch m {
            case .toggle(let id): onToggle?(id)
            case .start: onStart?()
            case .toggleVerse(let id): onToggleVerse?(id)
            case .togglePlayer(let id): onTogglePlayer?(id)
            default: break
            }
        }
    }
    nonisolated func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    nonisolated func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    nonisolated func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

extension TVCast: MCNearbyServiceBrowserDelegate {
    nonisolated func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        let name = info?["name"] ?? peerID.displayName
        NSLog("TVCAST found %@", name)
        Task { @MainActor in
            if !found.contains(where: { $0.id == peerID }) { found.append(FoundHost(id: peerID, name: name)) }
            // The TV used last time connects by itself.
            if wantsAuto, connected == nil, target == nil, peerID.displayName == UserDefaults.standard.string(forKey: Self.lastKey) || ProcessInfo.processInfo.arguments.contains("-castAuto") {
                connect(FoundHost(id: peerID, name: name))
            }
        }
    }
    nonisolated func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        Task { @MainActor in found.removeAll { $0.id == peerID }; if target == peerID { target = nil } }
    }
}
