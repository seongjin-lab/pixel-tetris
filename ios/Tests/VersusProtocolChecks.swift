import Foundation

/// swiftc ios/PixelVersusSession.swift ios/Tests/VersusProtocolChecks.swift -o /tmp/versus-checks
/// /tmp/versus-checks
@main
enum VersusProtocolChecks {
    static func main() {
        packetsRoundTrip()
        rejectsMalformedPackets()
        seedHandshakeStartsOnceOnBothPeers()
        attackAndBoardDeduplication()
        simultaneousLossIsNotDiscarded()
        print("Game Center versus codec, two-sided seed handshake, and deduplication checks passed")
    }

    private static func link(_ message: VersusPacket?) -> VersusPacket {
        guard let message, let data = message.data(), let decoded = VersusPacket.decode(data) else {
            fatalError("Valid example packet didn't cross transport")
        }
        assert(message == decoded)
        return decoded
    }

    private static func packetsRoundTrip() {
        for kind in [VersusPacket.Kind.hello, .lost, .left] {
            _ = link(.init(kind: kind))
        }
        for seed in [UInt64.min, 1, UInt64.max] {
            for kind in [VersusPacket.Kind.seed, .ready, .go] {
                _ = link(.init(kind: kind, seed: seed))
            }
        }
        _ = link(.init(kind: .lines, total: 1))
        _ = link(.init(kind: .board, seq: .max, cells: board(13)))
    }

    private static func rejectsMalformedPackets() {
        func decode(_ data: String) -> VersusPacket? { VersusPacket.decode(Data(data.utf8)) }
        assert(decode("{}") == nil)
        assert(decode(#"{"v":2,"kind":"hello"}"#) == nil)
        assert(decode(#"{"v":1,"kind":"unlisted"}"#) == nil)
        assert(decode(#"{"v":1,"kind":"seed","seed":-1}"#) == nil)
        assert(decode(#"{"v":1,"kind":"lines","total":10001}"#) == nil)
        assert(decode(#"{"v":1,"kind":"left","total":3}"#) == nil)
        assert(decode(#"{"v":1,"kind":"board","seq":1,"cells":[1]}"#) == nil)
        assert(VersusPacket.decode(Data(repeating: 32, count: VersusPacket.byteLimit + 1)) == nil)
        assert(VersusPacket(kind: .board, seq: 0, cells: board(1)).data() == nil)
        assert(VersusPacket(kind: .board, seq: 1, cells: board(-3)).data() == nil)
        assert(VersusPacket(kind: .board, seq: 1, cells: board(8)).data() == nil)
    }

    private static func seedHandshakeStartsOnceOnBothPeers() {
        var host = VersusHandshake(localID: "GK:0", remoteID: "GK:9", hostSeed: .max)
        var peer = VersusHandshake(localID: "GK:9", remoteID: "GK:0", hostSeed: 42)
        assert(host.isHost && !peer.isHost)
        assert(peer.receive(link(.init(kind: .go, seed: .max))).start == nil)
        assert(host.receive(link(.init(kind: .ready, seed: .max))).start == nil)
        let hello = link(.init(kind: .hello))
        let offer = host.receive(hello)
        assert(offer.start == nil)
        assert(host.receive(hello).reply == offer.reply)
        let ready = peer.receive(link(offer.reply))
        assert(ready.start == nil)
        assert(peer.receive(link(.init(kind: .seed, seed: 73))).reply == nil)
        assert(host.receive(link(.init(kind: .ready, seed: 19))).start == nil)
        let begin = host.receive(link(ready.reply))
        assert(begin.start == .max)
        assert(peer.receive(link(begin.reply)).start == begin.start)
        assert(peer.receive(link(begin.reply)).start == nil)
        assert(host.receive(link(ready.reply)).start == nil)
    }

    private static func attackAndBoardDeduplication() {
        var state = VersusReceiveState()
        assert(state.receiveLines(5) == nil)
        assert(state.receiveLines(Int.max) == nil)
        assert(state.receiveLines(2) == 2)
        assert(state.receiveLines(1) == nil)
        assert(state.receiveLines(2) == nil)
        assert(state.receiveLines(6) == 4)
        assert(state.lines == 6)
        assert(state.receiveBoard(sequence: 7, cells: board(15)))
        assert(!state.receiveBoard(sequence: 6, cells: board(13)))
        assert(!state.receiveBoard(sequence: 7, cells: board(13)))
        assert(!state.receiveBoard(sequence: 8, cells: board(100)))
        assert(state.receiveBoard(sequence: 8, cells: board(16)))
    }

    private static func simultaneousLossIsNotDiscarded() {
        var first = VersusOutcomeState()
        var second = VersusOutcomeState()
        assert(first.reportLocalLoss())
        assert(first.reportRemoteLoss())
        assert(second.reportRemoteLoss())
        assert(second.reportLocalLoss())
        assert(first.localLost && first.remoteLost && second.localLost && second.remoteLost)
        assert(!first.reportLocalLoss() && !second.reportRemoteLoss())
    }

    private static func board(_ id: Int) -> [Int] {
        Array(repeating: id, count: VersusPacket.boardCount)
    }
}
