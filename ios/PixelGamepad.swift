#if os(iOS)
import Combine
import Foundation
import GameController
import UIKit
#endif

// GameController axes are positive upward. Prefer the digital pad while it is held.
enum PixelGamepadDirection: String {
    case left, right, down

    static func resolve(x: Float, y: Float, previous: Self?) -> Self? {
        let axial = max(abs(x), abs(y))
        guard axial >= (previous == nil ? 0.55 : 0.37) else { return nil }
        let horizontal: Self = x < 0 ? .left : .right
        if previous == horizontal, abs(x) >= 0.37, abs(x) >= abs(y) * 0.85 {
            return horizontal
        }
        if previous == .down, y <= -0.37, -y >= abs(x) * 0.85 { return .down }
        if abs(x) >= abs(y), abs(x) >= 0.37 { return horizontal }
        return y <= -0.37 ? .down : nil
    }
}

#if os(iOS)
@MainActor
final class PixelGamepad: ObservableObject {
    private var send: ((String) -> Void)?
    private var observers: [NSObjectProtocol] = []
    private var controller: GCController?
    private var pad: GCExtendedGamepad? { controller?.extendedGamepad }
    private var repeatTask: Task<Void, Never>?
    private var enabled = false
    private var bound = false
    private var generation = 0

    private var padDirection: PixelGamepadDirection?
    private var stickDirection: PixelGamepadDirection?
    private var heldDirection: PixelGamepadDirection?
    private var waitingForPadNeutral = false
    private var waitingForStickNeutral = false

    func start(send: @escaping (String) -> Void) {
        self.send = send
        if observers.isEmpty {
            let center = NotificationCenter.default
            for name in [NSNotification.Name.GCControllerDidConnect, .GCControllerDidDisconnect,
                         UIApplication.didBecomeActiveNotification, UIApplication.willResignActiveNotification] {
                observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        if name == UIApplication.willResignActiveNotification {
                            self.discardHandlers()
                            self.controller = nil
                        } else {
                            self.refreshController()
                        }
                    }
                })
            }
        }
        refreshController()
    }

    func stop() {
        enabled = false
        send = nil
        discardHandlers()
        controller = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
    }

    func setEnabled(_ enabled: Bool) {
        self.enabled = enabled
        refreshController()
    }

    private func refreshController() {
        guard send != nil, enabled, UIApplication.shared.applicationState == .active else {
            discardHandlers()
            controller = nil
            return
        }
        let connected = GCController.controllers().filter { $0.extendedGamepad != nil }
        if let controller, connected.contains(where: { $0 === controller }), bound { return }
        discardHandlers()
        controller = connected.first
        guard let pad else { return }
        bound = true
        waitingForPadNeutral = Self.displaced(pad.dpad.xAxis.value, pad.dpad.yAxis.value)
        waitingForStickNeutral = Self.displaced(pad.leftThumbstick.xAxis.value, pad.leftThumbstick.yAxis.value)
        let activeGeneration = generation
        pad.dpad.valueChangedHandler = { [weak self] _, x, y in
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == activeGeneration else { return }
                self.updateDirection(x: x, y: y, digital: true)
            }
        }
        pad.leftThumbstick.valueChangedHandler = { [weak self] _, x, y in
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == activeGeneration else { return }
                self.updateDirection(x: x, y: y, digital: false)
            }
        }
        pad.buttonA.pressedChangedHandler = buttonHandler("rotate", generation: activeGeneration)
        pad.buttonB.pressedChangedHandler = buttonHandler("drop", generation: activeGeneration)
        pad.rightShoulder.pressedChangedHandler = buttonHandler("drop", generation: activeGeneration)
    }

    private func buttonHandler(_ command: String, generation: Int) -> (GCControllerButtonInput, Float, Bool) -> Void {
        { [weak self] _, _, pressed in
            guard pressed else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == generation else { return }
                self.emit(command)
            }
        }
    }

    private static func displaced(_ x: Float, _ y: Float) -> Bool { max(abs(x), abs(y)) >= 0.37 }

    private func updateDirection(x: Float, y: Float, digital: Bool) {
        if digital {
            if waitingForPadNeutral {
                waitingForPadNeutral = Self.displaced(x, y)
                return
            }
            padDirection = .resolve(x: x, y: y, previous: padDirection)
        } else {
            if waitingForStickNeutral {
                waitingForStickNeutral = Self.displaced(x, y)
                return
            }
            stickDirection = .resolve(x: x, y: y, previous: stickDirection)
        }
        let next = padDirection ?? stickDirection
        guard next != heldDirection else { return }
        repeatTask?.cancel()
        repeatTask = nil
        heldDirection = next
        guard let next else { return }
        let activeGeneration = generation
        emit(next.rawValue)
        guard generation == activeGeneration else { return }
        repeatTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(next == .down ? 115 : 185))
                while !Task.isCancelled {
                    guard self?.heldDirection == next, self?.generation == activeGeneration else { return }
                    self?.emit(next.rawValue)
                    try await Task.sleep(for: .milliseconds(next == .down ? 55 : 65))
                }
            } catch { return }
        }
    }

    private func emit(_ command: String) {
        guard enabled, UIApplication.shared.applicationState == .active else { return }
        send?(command)
    }

    private func discardHandlers() {
        generation &+= 1
        repeatTask?.cancel()
        repeatTask = nil
        heldDirection = nil
        padDirection = nil
        stickDirection = nil
        bound = false
        pad?.dpad.valueChangedHandler = nil
        pad?.leftThumbstick.valueChangedHandler = nil
        pad?.buttonA.pressedChangedHandler = nil
        pad?.buttonB.pressedChangedHandler = nil
        pad?.rightShoulder.pressedChangedHandler = nil
    }
}
#endif
