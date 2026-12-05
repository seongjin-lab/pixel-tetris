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

    func prepare() {
        queue.async { [self] in
            guard !prepared else { return }
            prepared = true
            try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
            try? AVAudioSession.sharedInstance().setActive(true)
            for name in ["rotate", "lock", "clear", "multi", "combo", "over"] {
                if let url = Bundle.main.url(forResource: name, withExtension: "wav"),
                   let player = try? AVAudioPlayer(contentsOf: url) {
                    player.prepareToPlay()
                    players[name] = player
                }
            }
        }
    }

    func play(_ effects: [String]) {
        guard !effects.isEmpty else { return }
        queue.async { [self] in
            for effect in effects {
                players[effect]?.currentTime = 0
                players[effect]?.play()
            }
        }
    }

    func stop() {
        queue.async { [self] in
            for player in players.values { player.stop() }
        }
    }
}

final class SwipeInput {
    var gesture = BoardSwipe()
    func reset() { gesture = BoardSwipe() }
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
