import AVFoundation
import Combine
import UIKit

final class GameClock: NSObject, ObservableObject {
    var tick: () -> Void = {}
    private var displayLink: CADisplayLink?
    private var deadline: CFTimeInterval = 0

    func start(_ action: @escaping () -> Void) {
        tick = action
        guard displayLink == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(render))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        link.isPaused = true
        displayLink = link
    }

    func schedule(after delay: Double) {
        deadline = CACurrentMediaTime() + max(0, delay)
        displayLink?.isPaused = delay < 0
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        tick = {}
    }

    @objc private func render() {
        if CACurrentMediaTime() >= deadline { tick() }
    }
}

final class GameAudio: ObservableObject {
    private let queue = DispatchQueue(label: "pixel-tetris.audio", qos: .userInitiated)
    private var players: [String: AVAudioPlayer] = [:]
    private var prepared = false
    private var musicPlayer: AVAudioPlayer?
    private var musicTrack: String?

    func prepare() {
        queue.async { [self] in
            guard !prepared else { return }
            prepared = true
            try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
            try? AVAudioSession.sharedInstance().setActive(true)
            for name in ["rotate", "lock", "clear", "multi", "combo", "over", "coin"] {
                if let url = Bundle.main.url(forResource: name, withExtension: "wav"),
                   let player = try? AVAudioPlayer(contentsOf: url) {
                    player.prepareToPlay()
                    players[name] = player
                }
            }
        }
    }

    func play(_ effects: [String], volume: Float) {
        guard !effects.isEmpty, volume > 0 else { return }
        queue.async { [self] in
            for effect in effects {
                players[effect]?.volume = volume
                players[effect]?.currentTime = 0
                players[effect]?.play()
            }
        }
    }

    func setMusic(_ track: String?, running: Bool, volume: Float) {
        queue.async { [self] in
            if track != musicTrack {
                musicPlayer?.stop()
                musicPlayer = nil
                musicTrack = track
                if let track,
                   let url = Bundle.main.url(forResource: track, withExtension: "caf")
                       ?? Bundle.main.url(forResource: track, withExtension: "caf", subdirectory: "Music"),
                   let player = try? AVAudioPlayer(contentsOf: url) {
                    player.numberOfLoops = -1
                    player.prepareToPlay()
                    musicPlayer = player
                }
            }
            musicPlayer?.volume = volume * 0.62
            if running && volume > 0 {
                if musicPlayer?.isPlaying == false {
                    try? AVAudioSession.sharedInstance().setActive(true)
                    musicPlayer?.play()
                }
            } else {
                musicPlayer?.pause()
            }
        }
    }

    func stop() {
        queue.async { [self] in
            for player in players.values { player.stop() }
        }
    }
}

final class MovementFeedback {
    private let selection = UISelectionFeedbackGenerator()
    private var lastPulse: CFTimeInterval = 0

    func prepare() { selection.prepare() }

    func pulse() {
        let now = CACurrentMediaTime()
        guard now - lastPulse >= 0.035 else { return }
        lastPulse = now
        selection.selectionChanged()
        selection.prepare()
    }
}
