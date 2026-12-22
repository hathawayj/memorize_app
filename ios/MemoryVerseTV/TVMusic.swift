import AVFoundation
import SwiftUI

/// One piece of music on the Apple TV: a quiet loop made for the game, or a public-domain hymn tune.
struct TVSong: Identifiable, Equatable {
    let id: String
    let file: String
    let title: String
    let detail: String
    let seconds: Int
    let hymn: Bool
    static var all: [TVSong] { loops + hymns }
    var length: String { "\(seconds / 60):" + String(format: "%02d", seconds % 60) }
}

/// What the group chose to listen to. Kept on the TV.
@MainActor
final class MusicPrefs: ObservableObject {
    enum Mode: String, CaseIterable { case auto, playlist, off
        var title: String { switch self { case .auto: "Match the moment"; case .playlist: "My playlist"; case .off: "No music" } }
        var blurb: String { switch self { case .auto: "Quiet loops that follow the game"; case .playlist: "Only the songs you tick below"; case .off: "Silence" } }
    }
    enum Volume: String, CaseIterable { case quiet, medium, louder
        var title: String { rawValue.capitalized }
        var level: Float { switch self { case .quiet: 0.18; case .medium: 0.30; case .louder: 0.5 } }
    }
    @Published var mode: Mode { didSet { UserDefaults.standard.set(mode.rawValue, forKey: "mv.tv.music.mode") } }
    @Published var volume: Volume { didSet { UserDefaults.standard.set(volume.rawValue, forKey: "mv.tv.music.volume") } }
    @Published var playlist: Set<String> { didSet { UserDefaults.standard.set(Array(playlist), forKey: "mv.tv.music.playlist") } }
    /// The song being previewed from the Music page.
    @Published var previewing: String?

    init() {
        let d = UserDefaults.standard
        mode = Mode(rawValue: d.string(forKey: "mv.tv.music.mode") ?? "") ?? .auto
        volume = Volume(rawValue: d.string(forKey: "mv.tv.music.volume") ?? "") ?? .medium
        playlist = Set(d.stringArray(forKey: "mv.tv.music.playlist") ?? TVSong.hymns.prefix(6).map(\.id))
    }
    func toggle(_ id: String) { if playlist.contains(id) { playlist.remove(id) } else { playlist.insert(id) } }
}

/// Quiet background music on the Apple TV. It stays low and has no words, so it doesn't compete with remembering a verse.
/// The phone still has a switch for it (the Music line on the host screen); the group chooses what plays on the TV.
@MainActor
final class TVMusic: NSObject, AVAudioPlayerDelegate {
    private let prefs: MusicPrefs
    private var players: [String: AVAudioPlayer] = [:]
    private var current: String?
    private var lastState: TVState?
    private var queue: [String] = []
    private var cancel: Any?

    init(prefs: MusicPrefs) {
        self.prefs = prefs
        super.init()
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    private var level: Float { prefs.volume.level }

    /// Called when the phone's state changes or a setting does.
    func update(_ state: TVState?) {
        lastState = state
        refresh()
    }

    func refresh() {
        if let p = prefs.previewing { play(p, loop: true); return }
        guard lastState?.music ?? true, prefs.mode != .off else { stop(); return }
        switch prefs.mode {
        case .off: stop()
        case .auto:
            queue = []
            switch lastState?.phase ?? .lobby {
            case .lobby: play("music-lobby", loop: true)
            case .wrap: play("music-wrap", loop: false)
            case .board: play(lastState?.board.deadline != nil ? "music-pulse" : "music-focus", loop: true)
            }
        case .playlist:
            if let c = current, prefs.playlist.contains(c), players[c]?.isPlaying == true { setLevel(); return }
            startPlaylist()
        }
    }

    func preview(_ id: String) { prefs.previewing = prefs.previewing == id ? nil : id; refresh() }
    func stopPreview() { if prefs.previewing != nil { prefs.previewing = nil; refresh() } }

    private func startPlaylist() {
        let ids = TVSong.all.map(\.id).filter { prefs.playlist.contains($0) }
        guard !ids.isEmpty else { stop(); return }
        queue = ids.shuffled()
        next()
    }

    private func next() {
        guard !queue.isEmpty else { startPlaylist(); return }
        play(queue.removeFirst(), loop: false)
    }

    func stop() {
        guard let c = current, let p = players[c] else { current = nil; return }
        p.setVolume(0, fadeDuration: 1.5)
        current = nil
        Task { try? await Task.sleep(nanoseconds: 1_700_000_000); if self.current != c { p.stop() } }
    }

    private func setLevel() { if let c = current, let p = players[c] { p.setVolume(level, fadeDuration: 0.6) } }

    private func play(_ id: String, loop: Bool) {
        guard id != current else { setLevel(); return }
        if let old = current, let p = players[old] {
            p.setVolume(0, fadeDuration: 2)
            Task { try? await Task.sleep(nanoseconds: 2_200_000_000); if self.current != old { p.stop() } }
        }
        guard let p = player(id) else { return }
        p.numberOfLoops = loop ? -1 : 0
        p.currentTime = 0; p.volume = 0; p.play()
        p.setVolume(id == "music-focus" ? level * 0.8 : level, fadeDuration: 2)
        current = id
    }

    private func player(_ id: String) -> AVAudioPlayer? {
        if let p = players[id] { return p }
        guard let song = TVSong.all.first(where: { $0.id == id }), let url = Bundle.main.url(forResource: song.file, withExtension: "m4a"),
              let p = try? AVAudioPlayer(contentsOf: url) else { return nil }
        p.delegate = self
        p.prepareToPlay()
        players[id] = p
        return p
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard self.prefs.mode == .playlist, self.prefs.previewing == nil, let c = self.current, self.players[c] === player else { return }
            self.current = nil
            self.next()
        }
    }
}
