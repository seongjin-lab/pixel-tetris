import SwiftUI

enum VersusOutcome: Equatable {
    case win, opponentForfeitWin, loss, draw, forfeit, disconnected

    var title: String {
        switch self {
        case .win, .opponentForfeitWin: L10n.game("승리")
        case .loss: L10n.game("패배")
        case .draw: L10n.game("무승부")
        case .forfeit: L10n.game("대전 포기")
        case .disconnected: L10n.game("대전 연결 종료")
        }
    }

    var message: String {
        switch self {
        case .win: L10n.game("상대 판에 새 블록이 들어갈 공간이 없어요.")
        case .opponentForfeitWin: L10n.game("상대가 이 대전을 포기했어요.")
        case .loss: L10n.game("내 판에 블록이 너무 높게 쌓였어요.")
        case .draw: L10n.game("두 판 모두 더 진행할 수 없어요.")
        case .forfeit: L10n.game("이 대전에서 나왔어요.")
        case .disconnected: L10n.game("상대와 연결이 끊어졌어요. 로비에서 다시 매칭할 수 있어요.")
        }
    }
}

struct VersusLobbyView: View {
    let status: String
    let isSearching: Bool
    let onConnect: () -> Void
    let onBack: () -> Void
    private let mint = ArcadeSkin.color(0x81e6cc)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .heavy))
                            .frame(width: 44, height: 44)
                            .background { PixelCorner(step: 2).fill(ArcadeSkin.key) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.game("메인 화면"))
                    .accessibilityIdentifier("versus-lobby-back")
                    Spacer()
                    Text("GAME CENTER")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .tracking(1.4)
                        .foregroundStyle(mint)
                }
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        duelIcon
                        Text(L10n.game("클래식 1:1"))
                            .font(.system(.largeTitle, design: .monospaced, weight: .black))
                            .lineLimit(1)
                            .minimumScaleFactor(0.68)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Text(L10n.game("1줄을 지울 때마다 상대 판 바닥에 지울 수 없는 철갑 줄이 1줄 쌓여요. 먼저 판이 넘치는 쪽이 져요."))
                        .font(.subheadline)
                        .foregroundStyle(ArcadeSkin.ink.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("versus-rules")
                    Text(L10n.game("두 사람의 블록 순서는 같고, 상점 아이템은 사용할 수 없어요."))
                        .font(.footnote)
                        .foregroundStyle(ArcadeSkin.ink.opacity(0.68))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { PixelCorner(step: 3).fill(ArcadeSkin.cabinet) }
                .overlay { PixelCorner(step: 3).strokeBorder(mint.opacity(0.38), lineWidth: 1).allowsHitTesting(false) }
                Button(action: onConnect) {
                    HStack(spacing: 8) {
                        if isSearching {
                            ProgressView().tint(ArcadeSkin.backdrop).accessibilityHidden(true)
                        } else {
                            Image(systemName: "person.2.fill")
                        }
                        Text(isSearching ? L10n.game("상대 찾는 중") : L10n.game("친구 초대 / 자동 매칭"))
                    }
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(ArcadeSkin.backdrop)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background { PixelCorner(step: 2).fill(mint.opacity(isSearching ? 0.55 : 1)) }
                }
                .buttonStyle(.plain)
                .disabled(isSearching)
                .accessibilityIdentifier("versus-connect")
                if !status.isEmpty {
                    Text(status)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(ArcadeSkin.ink.opacity(0.75))
                        .accessibilityIdentifier("versus-status")
                }
            }
            .frame(maxWidth: 450)
            .padding(19)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(ArcadeSkin.ink)
        .background(ArcadeSkin.backdrop.ignoresSafeArea())
        .accessibilityIdentifier("versus-lobby")
    }

    private var duelIcon: some View {
        Canvas { context, size in
            let s = min(size.width / 19, size.height / 15)
            for (n, x) in [1, 11].enumerated() {
                let rect = CGRect(x: Double(x) * s, y: 1 * s, width: 7 * s, height: 12 * s)
                let tint = n == 0 ? mint : ArcadeSkin.amber
                context.stroke(Path(rect.insetBy(dx: s * 0.3, dy: s * 0.3)), with: .color(tint.opacity(0.7)), lineWidth: s * 0.5)
                for (cx, cy) in (n == 0 ? [(1, 6), (2, 6), (2, 7), (3, 7)] : [(3, 3), (4, 3), (3, 4), (4, 4)]) {
                    context.fill(Path(CGRect(x: rect.minX + CGFloat(cx) * s, y: rect.minY + CGFloat(cy) * s, width: s, height: s)), with: .color(tint))
                }
            }
        }
        .frame(width: 60, height: 50)
        .accessibilityHidden(true)
    }
}

struct VersusOpponentMap: View {
    let cells: [Int]
    let name: String
    let lines: Int

    var body: some View {
        VStack(spacing: 5) {
            Text(name.isEmpty ? L10n.game("상대") : name)
                .font(.system(size: 10, weight: .heavy))
                .lineLimit(1)
                .truncationMode(.tail)
            Canvas { context, size in
                guard cells.count == 200 else { return }
                let pitch = min(size.width / 10, size.height / 20)
                let ox = (size.width - pitch * 10) / 2
                for (index, tile) in cells.enumerated() where tile > 0 {
                    let rect = CGRect(x: ox + CGFloat(index % 10) * pitch, y: CGFloat(index / 10) * pitch,
                                      width: pitch, height: pitch).insetBy(dx: 0.32, dy: 0.32)
                    let colors = [0x26c6da, 0x6486ff, 0xffa44b, 0xffd553, 0x63d98b, 0xcc7cf4, 0xff6786]
                    let fill = (1...7).contains(tile) ? ArcadeSkin.color(colors[tile-1])
                        : tile == 13 ? ArcadeSkin.color(0x9aafc0) : ArcadeSkin.ink.opacity(0.7)
                    context.fill(Path(rect), with: .color(fill))
                }
            }
            .aspectRatio(0.5, contentMode: .fit)
            .padding(2)
            .background(ArcadeSkin.well)
            .overlay { Rectangle().strokeBorder(ArcadeSkin.seam.opacity(0.55), lineWidth: 1) }
            Text(L10n.game("%lld줄", Int64(lines)))
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(ArcadeSkin.lilac)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.game("상대 게임판, 지운 줄 %lld", Int64(lines)))
        .accessibilityIdentifier("versus-opponent-board")
    }
}
