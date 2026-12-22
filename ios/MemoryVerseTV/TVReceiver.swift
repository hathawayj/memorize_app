import SwiftUI
import MultipeerConnectivity

/// The Apple TV side: waits for a phone running MemoryVerse and draws whatever it sends.
@MainActor
final class TVReceiver: NSObject, ObservableObject {
    static let service = "mvtv"
    @Published private(set) var state: TVState?
    @Published private(set) var reactions: [Reaction] = []
    @Published private(set) var host: String?
    /// What the link is doing, shown small on the waiting screen to help find a connection problem.
    @Published private(set) var diag = "waiting for a phone"
    private var received = 0

    let name: String
    private let me: MCPeerID
    private var session: MCSession
    private var advertiser: MCNearbyServiceAdvertiser

    override init() {
        let device = UIDevice.current.name
        name = device
        me = MCPeerID(displayName: device)
        session = MCSession(peer: me, securityIdentity: nil, encryptionPreference: .required)
        advertiser = MCNearbyServiceAdvertiser(peer: me, discoveryInfo: ["name": device], serviceType: Self.service)
        super.init()
        session.delegate = self
        advertiser.delegate = self
        advertiser.startAdvertisingPeer()
    }

    /// Tell the phone the group picked or dropped a game, or pressed Start.
    func toggle(_ game: String) { send(.toggle(game)) }
    func start() { send(.start) }
    func toggleVerse(_ id: String) { send(.toggleVerse(id)) }
    func togglePlayer(_ id: String) { send(.togglePlayer(id)) }
    private func send(_ m: TVMsg) {
        guard !session.connectedPeers.isEmpty, let data = try? JSONEncoder().encode(m) else { return }
        try? session.send(data, toPeers: session.connectedPeers, with: .reliable)
    }

    fileprivate func received(_ m: TVMsg) {
        received += 1
        switch m {
        case .state(var s, let left):
            diag = "got \(received) messages, last: board \(s.phase.rawValue), \(s.menu.count) games"
            if let left { s.board.deadline = Date().addingTimeInterval(left) }
            state = s
        case .reaction(let emoji, let who):
            reactions = (reactions + [Reaction(emoji: emoji, name: who)]).filter { Date().timeIntervalSince($0.at) < 6 }
        case .hello, .toggle, .start, .toggleVerse, .togglePlayer: break
        }
    }
}

extension TVReceiver: MCSessionDelegate {
    nonisolated func session(_ session: MCSession, peer peerID: MCPeerID, didChange s: MCSessionState) {
        Task { @MainActor in
            switch s {
            case .connected: host = peerID.displayName.split(separator: "·").first.map(String.init) ?? peerID.displayName; diag = "phone connected, waiting for its first message"
            case .connecting: diag = "phone is connecting…"
            case .notConnected: if session.connectedPeers.isEmpty { host = nil; state = nil; reactions = []; diag = "phone disconnected" }
            default: break
            }
        }
    }
    nonisolated func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        do { let m = try JSONDecoder().decode(TVMsg.self, from: data); Task { @MainActor in received(m) } }
        catch { let why = String(describing: error).prefix(300); Task { @MainActor in self.diag = "could not read a message (\(data.count) bytes): \(why)" } }
    }
    nonisolated func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    nonisolated func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    nonisolated func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

extension TVReceiver: MCNearbyServiceAdvertiserDelegate {
    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        Task { @MainActor in
            // One phone at a time. A second phone has to wait until the first one lets go.
            diag = "invitation from \(peerID.displayName)"
            invitationHandler(session.connectedPeers.isEmpty, session)
        }
    }
}
