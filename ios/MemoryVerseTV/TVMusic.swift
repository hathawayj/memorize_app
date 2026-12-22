import AVFoundation

/// Quiet background music on the Apple TV, picked from what the game is doing. It stays low and has no words, so it doesn't
/// compete with remembering a verse. The phone decides if it plays (the Music switch on the host screen).
@MainActor
final class TVMusic {
    enum Mood: String { case lobby = "music-lobby", focus = "music-focus", pulse = "music-pulse", wrap = "music-wrap" }
    private var players: [Mood: AVAudioPlayer] = [:]
    private var current: Mood?
    private let level: Float = 0.30

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func update(_ state: TVState?) {
        guard let state, state.music else { stop(); return }
        switch state.phase {
        case .lobby: play(.lobby)
        case .wrap: play(.wrap)
        case .board: play(state.board.deadline != nil ? .pulse : .focus)
        }
    }

    func stop() {
        guard let c = current, let p = players[c] else { current = nil; return }
        p.setVolume(0, fadeDuration: 1.5)
        current = nil
        Task { try? await Task.sleep(nanoseconds: 1_700_000_000); if self.current == nil { p.stop() } }
    }

    private func play(_ mood: Mood) {
        guard mood != current else { return }
        if let old = current, let p = players[old] {
            p.setVolume(0, fadeDuration: 2)
            Task { try? await Task.sleep(nanoseconds: 2_200_000_000); if self.current != old { p.stop() } }
        }
        guard let p = player(mood) else { return }
        p.currentTime = 0; p.volume = 0; p.play()
        p.setVolume(mood == .focus ? level * 0.8 : level, fadeDuration: 2)
        current = mood
    }

    private func player(_ mood: Mood) -> AVAudioPlayer? {
        if let p = players[mood] { return p }
        guard let url = Bundle.main.url(forResource: mood.rawValue, withExtension: "m4a"), let p = try? AVAudioPlayer(contentsOf: url) else { return nil }
        p.numberOfLoops = mood == .wrap ? 0 : -1
        p.prepareToPlay()
        players[mood] = p
        return p
    }
}
