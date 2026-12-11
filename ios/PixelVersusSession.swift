import Foundation

enum PixelVersusEvent: Equatable {
    case started(UInt64), attack(Int), opponentLost, opponentForfeited, opponentLeft
}

/// The peer protocol is deliberately small: no input, device, or account details on the wire.
/// Reliable: coordination, cumulative line totals and outcome. Unreliable: cosmetic boards.
struct VersusPacket: Codable, Equatable {
    static let protocolVersion = 1
    static let byteLimit = 2_048
    static let lineLimit = 10_000
    static let boardCount = 200

    enum Kind: String, Codable { case hello, seed, ready, go, lines, board, lost, left }

    var v = protocolVersion
    let kind: Kind
    var seed: UInt64?
    var total: Int?
    var seq: UInt32?
    var cells: [Int]?

    var valid: Bool {
        guard v == Self.protocolVersion else { return false }
        switch kind {
        case .hello, .lost, .left:
            return seed == nil && total == nil && seq == nil && cells == nil
        case .seed, .ready, .go:
            return seed != nil && total == nil && seq == nil && cells == nil
        case .lines:
            return seed == nil && seq == nil && cells == nil &&
                total.map { (1...Self.lineLimit).contains($0) } == true
        case .board:
            return seed == nil && total == nil && (seq ?? 0) > 0 &&
                cells.map(Self.validBoard) == true
        }
    }

    static func validBoard(_ cells: [Int]) -> Bool {
        cells.count == boardCount &&
            cells.allSatisfy { (0...7).contains($0) || $0 == 13 || $0 == 15 || $0 == 16 }
    }

    static func decode(_ data: Data) -> Self? {
        guard !data.isEmpty, data.count <= byteLimit,
              let packet = try? JSONDecoder().decode(Self.self, from: data),
              packet.valid else { return nil }
        return packet
    }

    func data() -> Data? {
        guard valid, let bytes = try? JSONEncoder().encode(self),
              bytes.count <= Self.byteLimit else { return nil }
        return bytes
    }
}

struct VersusHandshake {
    let isHost: Bool
    private let hostSeed: UInt64
    private var agreedSeed: UInt64?
    private var started = false

    init(localID: String, remoteID: String, hostSeed: UInt64) {
        // Identifier order, not player indexes or display names, is identical for both peers.
        self.isHost = localID.utf8.lexicographicallyPrecedes(remoteID.utf8)
        self.hostSeed = hostSeed
    }

    mutating func receive(_ packet: VersusPacket) -> (reply: VersusPacket?, start: UInt64?) {
        guard !started, packet.valid else { return (nil, nil) }
        switch packet.kind {
        case .hello where isHost:
            agreedSeed = hostSeed
            return (VersusPacket(kind: .seed, seed: hostSeed), nil)
        case .seed where !isHost:
            guard let seed = packet.seed, agreedSeed == nil || agreedSeed == seed else { break }
            agreedSeed = seed
            return (VersusPacket(kind: .ready, seed: seed), nil)
        case .ready where isHost:
            guard let seed = agreedSeed, packet.seed == seed else { break }
            started = true
            return (VersusPacket(kind: .go, seed: seed), seed)
        case .go where !isHost:
            guard let seed = agreedSeed, packet.seed == seed else { break }
            started = true
            return (nil, seed)
        default:
            break
        }
        return (nil, nil)
    }
}

struct VersusReceiveState {
    private(set) var lines = 0
    private var boardSequence: UInt32 = 0

    mutating func receiveLines(_ total: Int) -> Int? {
        // A normal classic placement can clear no more than four rows. Ignore
        // malformed jumps and duplicate/stale messages from the peer.
        guard total > lines, total <= VersusPacket.lineLimit, total - lines <= 4 else { return nil }
        let delta = total - lines
        lines = total
        return delta
    }

    mutating func receiveBoard(sequence: UInt32, cells: [Int]) -> Bool {
        guard sequence > boardSequence, VersusPacket.validBoard(cells) else { return false }
        boardSequence = sequence
        return true
    }
}

struct VersusOutcomeState {
    private(set) var localLost = false
    private(set) var remoteLost = false

    mutating func reportLocalLoss() -> Bool {
        guard !localLost else { return false }
        localLost = true
        return true
    }

    mutating func reportRemoteLoss() -> Bool {
        guard !remoteLost else { return false }
        remoteLost = true
        return true
    }
}

#if canImport(GameKit) && canImport(UIKit)
import Combine
@preconcurrency import GameKit
import UIKit

// The Objective-C GameKit delegate objects are handed straight to the main
// queue and are never read or mutated concurrently by our code.
private struct VersusMainHop<Value>: @unchecked Sendable {
    let value: Value
    init(_ value: Value) { self.value = value }
}

@MainActor
final class PixelVersusSession: NSObject, ObservableObject {
    @Published private(set) var statusText = ""
    @Published private(set) var opponentName = ""
    @Published private(set) var opponentCells = [Int](repeating: 0, count: VersusPacket.boardCount)
    @Published private(set) var opponentLines = 0
    @Published private(set) var isSearching = false

    @Published private(set) var gameCenterName: String?
    @Published private(set) var gameCenterPlayerID: String?
    @Published private(set) var profileSigningIn = false
    @Published private(set) var profileSignInMessage = ""

    func refreshGameCenterProfile() {
        let player = GKLocalPlayer.local
        gameCenterName = player.isAuthenticated ? player.displayName : nil
        gameCenterPlayerID = player.isAuthenticated && !player.gamePlayerID.isEmpty ? player.gamePlayerID : nil
    }

    func signInForProfile() { beginAuthentication(forMatch: false) }
    func findMatch() { beginAuthentication(forMatch: true) }

    var onEvent: ((PixelVersusEvent) -> Void)?

    private enum Phase { case idle, authenticating, matchmaking, connecting, playing, finished }
    private var phase = Phase.idle
    private var generation = UUID()
    private var isListening = false
    private weak var authController: UIViewController?
    private weak var matchmaker: GKMatchmakerViewController?
    private var activeMatch: GKMatch?
    private var opponentID: String?
    private var handshake: VersusHandshake?
    private var connectionTask: Task<Void, Never>?
    private var received = VersusReceiveState()
    private var outcome = VersusOutcomeState()
    private var sentLines = 0
    private var boardSeq: UInt32 = 0
    private var lastBoardTime: TimeInterval = -.infinity

    private func beginAuthentication(forMatch: Bool) {
        guard phase == .idle || phase == .finished else { return }
        reset(status: forMatch ? L10n.game("Game Center에 연결하는 중…") : "")
        profileSignInMessage = ""
        phase = .authenticating
        isSearching = forMatch
        profileSigningIn = !forMatch
        let attempt = generation
        let player = GKLocalPlayer.local
        if player.isAuthenticated {
            dismissAuthenticationAndContinue(forMatch: forMatch)
            return
        }
        player.authenticateHandler = { [weak self] controller, error in
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == attempt, self.phase == .authenticating else { return }
                if GKLocalPlayer.local.isAuthenticated {
                    self.dismissAuthenticationAndContinue(forMatch: forMatch)
                } else if let controller {
                    guard self.authController !== controller else { return }
                    guard let presenter = Self.topController() else {
                        self.finishAuthenticationFailure(L10n.game("Game Center 로그인 창을 열지 못했어요."), forMatch: forMatch)
                        return
                    }
                    self.authController = controller
                    presenter.present(controller, animated: true)
                } else if error != nil || controller == nil {
                    self.finishAuthenticationFailure(L10n.game("Game Center에 로그인하지 못했어요. 다시 시도해 주세요."), forMatch: forMatch)
                }
            }
        }
    }

    func leave(notifyOpponent: Bool = true) {
        let queued = notifyOpponent && (phase == .playing || phase == .connecting) &&
            send(.init(kind: .left), with: .reliable)
        reset(status: "", flushOutcome: queued || outcome.localLost)
    }

    func publishLines(_ total: Int) {
        guard phase == .playing, total > sentLines, total <= VersusPacket.lineLimit,
              total - sentLines <= 4 else { return }
        if send(.init(kind: .lines, total: total), with: .reliable) {
            sentLines = total
        } else {
            lostConnection()
        }
    }

    func publishBoard(_ cells: [Int]) {
        guard phase == .playing, VersusPacket.validBoard(cells), boardSeq < UInt32.max else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastBoardTime >= 1.0 / 6 else { return }
        lastBoardTime = now
        boardSeq += 1
        _ = send(.init(kind: .board, seq: boardSeq, cells: cells), with: .unreliable)
    }

    func reportLoss() {
        guard activeMatch != nil, phase == .playing || (phase == .finished && outcome.remoteLost),
              outcome.reportLocalLoss() else { return }
        phase = .finished
        _ = send(.init(kind: .lost), with: .reliable)
        statusText = L10n.game("대전 종료")
    }

    private func finishAuthenticationFailure(_ message: String, forMatch: Bool) {
        reset(status: forMatch ? message : "")
        if !forMatch { profileSignInMessage = message }
        refreshGameCenterProfile()
    }

    private func dismissAuthenticationAndContinue(forMatch: Bool) {
        let controller = authController
        authController = nil
        let attempt = generation
        func complete() {
            guard generation == attempt, phase == .authenticating else { return }
            refreshGameCenterProfile()
            if forMatch { presentMatcher() }
            else {
                phase = .idle
                profileSigningIn = false
            }
        }
        if let controller, controller.presentingViewController != nil {
            controller.dismiss(animated: true) { complete() }
        } else {
            complete()
        }
    }

    private func presentMatcher(invite: GKInvite? = nil) {
        let local = GKLocalPlayer.local
        guard local.isAuthenticated, !local.isMultiplayerGamingRestricted else {
            reset(status: L10n.game("이 Game Center 계정은 멀티플레이를 이용할 수 없어요."))
            return
        }
        if !isListening {
            // Only the didAccept callback acts on requests: incoming invitations
            // never cause us to join before the person accepts via Game Center.
            local.register(self)
            isListening = true
        }
        let request = GKMatchRequest()
        request.minPlayers = 2
        request.maxPlayers = 2
        // Do not match this mode with matches from other features/builds.
        request.playerGroup = 1
        let controller = invite.map { GKMatchmakerViewController(invite: $0) } ??
            GKMatchmakerViewController(matchRequest: request)
        guard let controller, let presenter = Self.topController() else {
            reset(status: L10n.game("대전 상대 찾기 화면을 열지 못했어요."))
            return
        }
        phase = .matchmaking
        isSearching = true
        statusText = L10n.game("대전 상대를 찾는 중…")
        controller.matchmakerDelegate = self
        matchmaker = controller
        presenter.present(controller, animated: true)
    }

    private func begin(_ match: GKMatch, from controller: GKMatchmakerViewController) {
        guard phase == .matchmaking, matchmaker === controller else { match.disconnect(); return }
        matchmaker = nil
        activeMatch = match
        phase = .connecting
        statusText = L10n.game("상대방과 연결하는 중…")
        match.delegate = self
        controller.dismiss(animated: true)
        pingConnection()
        let current = generation
        connectionTask = Task { @MainActor [weak self] in
            for _ in 0..<25 {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self,
                      self.generation == current, self.phase == .connecting else { return }
                self.pingConnection()
            }
            guard let self, self.generation == current, self.phase == .connecting else { return }
            self.reset(status: L10n.game("상대방과 연결되지 않았어요. 다시 시도해 주세요."))
        }
    }

    private func pingConnection() {
        guard phase == .connecting, let match = activeMatch,
              match.expectedPlayerCount == 0, match.players.count == 1,
              let peer = match.players.first else { return }
        if establishPeer(peer) {
            // Joining the native UI on each device may finish at different times.
            // A repeated hello also recovers a hello sent before the peer had a delegate.
            _ = send(.init(kind: .hello), with: .reliable)
        }
    }

    @discardableResult private func establishPeer(_ peer: GKPlayer) -> Bool {
        let remoteID = peer.gamePlayerID
        let localID = GKLocalPlayer.local.gamePlayerID
        guard !localID.isEmpty, !remoteID.isEmpty, localID != remoteID else { return false }
        if let opponentID { return opponentID == remoteID }
        opponentID = remoteID
        opponentName = String(peer.displayName.prefix(48))
        handshake = VersusHandshake(localID: localID, remoteID: remoteID,
                                    hostSeed: UInt64.random(in: 1...UInt64.max))
        return true
    }

    private func incoming(_ data: Data, match: GKMatch, peer: GKPlayer) {
        guard match === activeMatch, phase == .connecting || phase == .playing || phase == .finished,
              match.expectedPlayerCount == 0, match.players.count == 1,
              match.players.first?.gamePlayerID == peer.gamePlayerID,
              establishPeer(peer), let packet = VersusPacket.decode(data) else { return }
        if packet.kind == .left {
            lostConnection(forfeited: true)
            return
        }
        // We can receive the opponent's loss just after sending our own loss.
        // Deliver that once as well, so the presentation can resolve a draw.
        if phase == .finished {
            if outcome.localLost, packet.kind == .lost, outcome.reportRemoteLoss() {
                onEvent?(.opponentLost)
            }
            return
        }
        if phase == .connecting {
            let next = handshake?.receive(packet)
            if let reply = next?.reply, !send(reply, with: .reliable) {
                // The host has logically advanced the handshake; do not start a
                // local match if the peer couldn't receive our start signal.
                lostConnection()
                return
            }
            if let seed = next?.start {
                connectionTask?.cancel()
                connectionTask = nil
                phase = .playing
                isSearching = false
                statusText = L10n.game("대전 중")
                onEvent?(.started(seed))
            }
            return
        }
        switch packet.kind {
        case .lines:
            if let total = packet.total, let delta = received.receiveLines(total) {
                opponentLines = received.lines
                onEvent?(.attack(delta))
            }
        case .board:
            if let sequence = packet.seq, let cells = packet.cells,
               received.receiveBoard(sequence: sequence, cells: cells) {
                opponentCells = cells
            }
        case .lost:
            guard outcome.reportRemoteLoss() else { return }
            phase = .finished
            statusText = L10n.game("대전 종료")
            onEvent?(.opponentLost)
        default:
            break
        }
    }

    private func lostConnection(forfeited: Bool = false) {
        let wasPlaying = phase == .playing
        let wasFinished = phase == .finished
        guard phase == .connecting || wasPlaying || wasFinished else { return }
        connectionTask?.cancel()
        connectionTask = nil
        activeMatch?.delegate = nil
        activeMatch?.disconnect()
        activeMatch = nil
        handshake = nil
        phase = .finished
        isSearching = false
        // Keep the opponent's name, last board and score visible on results.
        if !wasFinished {
            statusText = forfeited ? L10n.game("상대방이 나갔어요.") : L10n.game("상대방과 연결이 끊겼어요.")
        }
        if wasPlaying { onEvent?(forfeited ? .opponentForfeited : .opponentLeft) }
    }

    private func send(_ packet: VersusPacket, with mode: GKMatch.SendDataMode) -> Bool {
        guard let match = activeMatch, let bytes = packet.data() else { return false }
        do {
            try match.sendData(toAllPlayers: bytes, with: mode)
            return true
        } catch {
            return false
        }
    }

    private func reset(status: String, flushOutcome: Bool = false) {
        generation = UUID()
        phase = .idle
        isSearching = false
        profileSigningIn = false
        connectionTask?.cancel()
        connectionTask = nil
        if let controller = matchmaker {
            controller.matchmakerDelegate = nil
            controller.dismiss(animated: true)
        }
        matchmaker = nil
        authController?.dismiss(animated: true)
        authController = nil
        let closing = activeMatch
        activeMatch = nil
        closing?.delegate = nil
        if let closing, flushOutcome {
            // GameKit accepted the reliable packet for sending. Allow a brief
            // send window before a disconnect event could hide that outcome.
            let handoff = VersusMainHop(closing)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))
                handoff.value.disconnect()
            }
        } else {
            closing?.disconnect()
        }
        opponentID = nil
        handshake = nil
        received = VersusReceiveState()
        outcome = VersusOutcomeState()
        sentLines = 0
        boardSeq = 0
        lastBoardTime = -.infinity
        opponentName = ""
        opponentCells = [Int](repeating: 0, count: VersusPacket.boardCount)
        opponentLines = 0
        statusText = status
    }

    private static func topController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let active = scenes.first { $0.activationState == .foregroundActive } ??
            scenes.first { $0.activationState == .foregroundInactive }
        var top = active?.windows.first(where: \.isKeyWindow)?.rootViewController
        while let controller = top {
            if let presented = controller.presentedViewController, !presented.isBeingDismissed {
                top = presented
            } else if let nav = controller as? UINavigationController, let visible = nav.visibleViewController {
                top = visible
            } else if let tabs = controller as? UITabBarController, let selected = tabs.selectedViewController {
                top = selected
            } else {
                break
            }
        }
        return top
    }
}

extension PixelVersusSession: GKMatchmakerViewControllerDelegate {
    nonisolated func matchmakerViewControllerWasCancelled(_ viewController: GKMatchmakerViewController) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.matchmaker === viewController else { return }
            self.reset(status: L10n.game("대전 찾기를 취소했어요."))
        }
    }

    nonisolated func matchmakerViewController(_ viewController: GKMatchmakerViewController,
                                             didFailWithError error: Error) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.matchmaker === viewController else { return }
            self.reset(status: L10n.game("상대를 찾지 못했어요. 잠시 후 다시 시도해 주세요."))
        }
    }

    nonisolated func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFind match: GKMatch) {
        let handoff = VersusMainHop(match)
        DispatchQueue.main.async { [weak self] in
            guard let self else { handoff.value.disconnect(); return }
            self.begin(handoff.value, from: viewController)
        }
    }
}

extension PixelVersusSession: GKMatchDelegate, GKLocalPlayerListener {
    nonisolated func match(_ match: GKMatch, didReceive data: Data, fromRemotePlayer player: GKPlayer) {
        // These callbacks are not guaranteed to arrive on the UI actor.
        guard data.count <= VersusPacket.byteLimit else { return }
        let handoff = VersusMainHop((match, player))
        DispatchQueue.main.async { [weak self] in
            self?.incoming(data, match: handoff.value.0, peer: handoff.value.1)
        }
    }

    nonisolated func match(_ match: GKMatch, player: GKPlayer, didChange state: GKPlayerConnectionState) {
        let handoff = VersusMainHop((match, player))
        DispatchQueue.main.async { [weak self] in
            guard let self, self.activeMatch === handoff.value.0 else { return }
            if state == .disconnected, self.opponentID == nil || self.opponentID == handoff.value.1.gamePlayerID {
                self.lostConnection()
            } else if state == .connected {
                self.pingConnection()
            }
        }
    }

    nonisolated func match(_ match: GKMatch, didFailWithError error: Error?) {
        let handoff = VersusMainHop(match)
        DispatchQueue.main.async { [weak self] in
            guard let self, self.activeMatch === handoff.value else { return }
            self.lostConnection()
        }
    }

    nonisolated func match(_ match: GKMatch, shouldReinviteDisconnectedPlayer player: GKPlayer) -> Bool { false }

    nonisolated func player(_ player: GKPlayer, didAccept invite: GKInvite) {
        let handoff = VersusMainHop(invite)
        DispatchQueue.main.async { [weak self] in
            guard let self, self.phase == .idle || self.phase == .finished || self.phase == .matchmaking else { return }
            if let current = self.matchmaker, current.presentingViewController != nil {
                current.matchmakerDelegate = nil
                self.matchmaker = nil
                self.reset(status: "")
                let attempt = self.generation
                current.dismiss(animated: true) { [weak self] in
                    guard let self, self.generation == attempt, self.phase == .idle else { return }
                    self.presentMatcher(invite: handoff.value)
                }
            } else {
                self.reset(status: "")
                self.presentMatcher(invite: handoff.value)
            }
        }
    }
}
#endif
