import Foundation
import MultipeerConnectivity
import Combine
import UIKit

enum GameMsg: Codable {
    case join([Player])
    case answer(Answer)
    case screens([UUID: PlayerScreen])
    case credit(UUID, String)
    case react(UUID, String)
    /// A joined phone shares verses from its own box for the game.
    case offer([GameVerse])
    case bye
}

struct FoundHost: Identifiable, Hashable { let id: MCPeerID; let name: String }

/// Phones find each other over the local network (Wi-Fi or Bluetooth). No accounts and no server.
@MainActor
final class GameNet: NSObject, ObservableObject {
    static let shared = GameNet()
    enum Role { case none, host, client }

    @Published private(set) var role: Role = .none
    @Published private(set) var hosts: [FoundHost] = []
    /// Host side: which phone each joined player is on.
    @Published private(set) var phones: [String: [Player]] = [:]
    /// Client side: the host we are in, and what our players should show.
    @Published private(set) var joined: String?
    @Published private(set) var screens: [UUID: PlayerScreen] = [:]
    @Published private(set) var message = ""
    /// Host side: verses each phone shared, by phone.
    @Published private(set) var offers: [String: [GameVerse]] = [:]
    private var myOffer: [GameVerse] = []
    var onOffer: (() -> Void)?

    var onAnswer: ((Answer) -> Void)?
    var onJoin: (([Player]) -> Void)?
    var onLeave: ((String) -> Void)?
    var onCredit: ((UUID, String) -> Void)?
    var onReact: ((UUID, String) -> Void)?

    private var me = MCPeerID(displayName: "Phone")
    private var session: MCSession?
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?
    private var hostPeer: MCPeerID?
    private var code = ""
    private var watcher: AnyCancellable?
    private static let service = "mvgame"

    private func make(name: String) {
        me = MCPeerID(displayName: "\(name)·\(Int.random(in: 100...999))")
        let s = MCSession(peer: me, securityIdentity: nil, encryptionPreference: .required)
        s.delegate = self
        session = s
    }

    func stop() {
        if role == .client, let s = session, !s.connectedPeers.isEmpty { send(.bye, to: s.connectedPeers) }
        advertiser?.stopAdvertisingPeer(); browser?.stopBrowsingForPeers(); session?.disconnect()
        advertiser = nil; browser = nil; session = nil; watcher = nil
        role = .none; hosts = []; phones = [:]; offers = [:]; joined = nil; screens = [:]; message = ""; myOffer = []
    }

    // MARK: Host

    func host(name: String, code: String, engine: GameEngine) {
        stop(); make(name: name); self.code = code; role = .host
        let ad = MCNearbyServiceAdvertiser(peer: me, discoveryInfo: ["name": name], serviceType: Self.service)
        ad.delegate = self; ad.startAdvertisingPeer(); advertiser = ad
        watcher = engine.$screens.sink { [weak self, weak engine] all in self?.push(all, standings: engine?.standingLines() ?? []) }
    }

    private func push(_ all: [UUID: PlayerScreen], standings: [String] = []) {
        guard role == .host, let s = session else { return }
        for peer in s.connectedPeers {
            let mine = (phones[peer.displayName] ?? []).map(\.id)
            var slice = all.filter { mine.contains($0.key) }
            if !standings.isEmpty { for k in slice.keys { slice[k]?.standings = standings } }
            if !slice.isEmpty { send(.screens(slice), to: [peer]) }
        }
    }

    func sendCredit(peer: String, player: UUID, card: String) {
        guard let s = session, let target = s.connectedPeers.first(where: { $0.displayName == peer }) else { return }
        send(.credit(player, card), to: [target])
    }

    // MARK: Client

    func browse(name: String) {
        stop(); make(name: name); role = .client
        let b = MCNearbyServiceBrowser(peer: me, serviceType: Self.service)
        b.delegate = self; b.startBrowsingForPeers(); browser = b
    }

    func join(_ host: FoundHost, code: String, players: [Player]) {
        guard let s = session, let b = browser else { return }
        pendingPlayers = players; hostPeer = host.id
        message = "Joining \(host.name)…"
        b.invitePeer(host.id, to: s, withContext: code.data(using: .utf8), timeout: 20)
    }
    private var pendingPlayers: [Player] = []

    func answer(_ a: Answer) {
        guard let s = session, let h = hostPeer, s.connectedPeers.contains(h) else { return }
        send(.answer(a), to: [h])
    }

    /// Share these verses with the game (an empty list takes them back).
    func offer(_ verses: [GameVerse]) {
        myOffer = verses
        guard let s = session, let h = hostPeer, s.connectedPeers.contains(h) else { return }
        send(.offer(verses), to: [h])
    }

    func react(_ player: UUID, _ emoji: String) {
        guard let s = session, let h = hostPeer, s.connectedPeers.contains(h) else { return }
        send(.react(player, emoji), to: [h])
    }

    // MARK: Wire

    private func send(_ m: GameMsg, to peers: [MCPeerID]) {
        guard let s = session, let data = try? JSONEncoder().encode(m), !peers.isEmpty else { return }
        try? s.send(data, toPeers: peers, with: .reliable)
    }

    fileprivate func received(_ m: GameMsg, from peer: MCPeerID) {
        switch m {
        case .join(let players):
            guard role == .host else { return }
            let tagged = players.map { var p = $0; p.peer = peer.displayName; return p }
            phones[peer.displayName] = tagged
            onJoin?(tagged)
        case .answer(let a): if role == .host { onAnswer?(a) }
        case .screens(let s): if role == .client { screens.merge(s) { $1 } }
        case .credit(let player, let card): if role == .client { onCredit?(player, card) }
        case .react(let player, let emoji): if role == .host { onReact?(player, emoji) }
        case .offer(let verses):
            guard role == .host else { return }
            offers[peer.displayName] = verses.isEmpty ? nil : verses
            onOffer?()
        case .bye:
            if role == .host { phones[peer.displayName] = nil; offers[peer.displayName] = nil; onLeave?(peer.displayName); onOffer?() }
        }
    }
}

extension GameNet: MCSessionDelegate {
    nonisolated func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        Task { @MainActor in
            switch state {
            case .connected:
                if role == .client, peerID == hostPeer {
                    joined = peerID.displayName; message = ""
                    send(.join(pendingPlayers), to: [peerID])
                    if !myOffer.isEmpty { send(.offer(myOffer), to: [peerID]) }
                }
            case .notConnected:
                if role == .client, peerID == hostPeer { joined = nil; message = "Disconnected from the game." }
                if role == .host { phones[peerID.displayName] = nil; offers[peerID.displayName] = nil; onLeave?(peerID.displayName); onOffer?() }
            default: break
            }
        }
    }
    nonisolated func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        guard let m = try? JSONDecoder().decode(GameMsg.self, from: data) else { return }
        Task { @MainActor in received(m, from: peerID) }
    }
    nonisolated func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    nonisolated func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    nonisolated func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

extension GameNet: MCNearbyServiceAdvertiserDelegate {
    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        let sent = context.flatMap { String(data: $0, encoding: .utf8) }
        Task { @MainActor in invitationHandler(sent == code, session) }
    }
}

extension GameNet: MCNearbyServiceBrowserDelegate {
    nonisolated func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        let name = info?["name"] ?? peerID.displayName
        Task { @MainActor in if !hosts.contains(where: { $0.id == peerID }) { hosts.append(FoundHost(id: peerID, name: name)) } }
    }
    nonisolated func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        Task { @MainActor in hosts.removeAll { $0.id == peerID } }
    }
}
