import SwiftUI

/// The guide content; the presenting screen owns its title, scrolling and dismissal.
struct HowToPlayView: View {
    var onPractice: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            goal
            if let onPractice {
                Button(action: onPractice) {
                    Label(L10n.content("튜토리얼 다시 연습"), systemImage: "hand.draw")
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(ArcadeSkin.color(0x80ebcf))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background { PixelCorner(step: 2).fill(ArcadeSkin.key) }
                }
                .buttonStyle(PixelButton())
                .accessibilityIdentifier("help-tutorial")
            }
            section(L10n.content("손가락 조작"), icon: "hand.tap", tint: ArcadeSkin.lilac, id: "help-controls") {
                entry(L10n.content("탭"), detail: L10n.content("블록을 돌려요."), icon: "arrow.clockwise", tint: ArcadeSkin.lilac)
                separator
                entry(L10n.content("좌우로 밀기"), detail: L10n.content("블록을 좌우로 옮겨요."), icon: "arrow.left.and.right", tint: ArcadeSkin.lilac)
                separator
                entry(L10n.content("아래로 천천히 밀기"), detail: L10n.content("블록을 한 칸 내려요."), icon: "arrow.down", tint: ArcadeSkin.lilac)
                separator
                entry(L10n.content("아래로 빠르게 쓸기"), detail: L10n.content("블록을 바로 떨어뜨려요."), icon: "bolt.fill", tint: ArcadeSkin.lilac)
            }
            Text(L10n.content("게임판뿐 아니라 오른쪽 점수판과 아래 터치 영역에서도 조작할 수 있어요."))
                .font(.footnote)
                .foregroundStyle(ArcadeSkin.ink.opacity(0.76))
                .fixedSize(horizontal: false, vertical: true)


            section(L10n.content("블루투스 게임패드"), icon: "gamecontroller.fill", tint: ArcadeSkin.lilac, id: "help-gamepad") {
                entry(L10n.content("아이폰과 연결하면 바로 사용"), detail: L10n.content("방향키나 왼쪽 스틱으로 좌우 이동·하강, 아래쪽 버튼(A·×)으로 회전, 오른쪽 버튼(B·○) 또는 오른쪽 범퍼로 즉시 낙하해요."), icon: "gamecontroller", tint: ArcadeSkin.lilac)
            }

            section(L10n.content("모드 선택"), icon: "square.grid.2x2", tint: ArcadeSkin.lilac, id: "help-modes") {
                entry(L10n.content("클래식"), detail: L10n.content("기본 블록 7가지로 줄을 쌓고 지워요."), icon: "square.grid.2x2.fill", tint: ArcadeSkin.lilac)
                separator
                entry(L10n.content("아케이드"), detail: L10n.content("한 칸부터 다섯 칸까지의 모양과 2×3 블록이 같은 확률로 나와요. 가끔 폭탄이나 모래 효과도 붙어요."), icon: "sparkles", tint: ArcadeSkin.amber)
                separator
                entry(L10n.content("챌린지"), detail: L10n.content("이미 블록이 놓인 판에서 시작해요. 주어진 블록으로 목표 줄 수를 지우면 다음 스테이지가 열려요. 테마마다 시작 속도가 다르고, 단계가 올라갈수록 블록이 빨리 내려와요."), icon: "flag.checkered", tint: ArcadeSkin.color(0x9ddaef))
            }
            section(L10n.content("코인과 상점"), icon: "centsign.circle.fill", tint: ArcadeSkin.amber, id: "help-shop") {
                entry(L10n.content("코인 획득"), detail: L10n.content("클래식·아케이드는 코인이 박힌 줄을 지우면 코인을 얻어요. 한 판에 나오는 개수는 정해져 있어요. 챌린지는 스테이지 첫 클리어 때 보상을 받아요."), icon: "centsign.circle.fill", tint: ArcadeSkin.amber)
                separator
                entry(L10n.content("아이템"), detail: L10n.content("상점에서 산 아이템은 아케이드의 게임 화면 위쪽에서만 사용해요. 교체는 다음 블록만 바꾸고, 폭탄은 쌓인 블록을 터뜨려요."), icon: "burst.fill", tint: ArcadeSkin.amber)
            }
            section(L10n.content("아케이드 특수 효과"), icon: "sparkles", tint: ArcadeSkin.amber, id: "help-powers") {
                entry(L10n.content("폭탄"), detail: L10n.content("폭탄이 놓인 줄을 지우면 주변 5×5칸이 터져요. 범위 안의 다른 폭탄도 이어서 터져요."),
                      icon: "burst.fill", tint: ArcadeSkin.color(0xffab88))
                separator
                entry(L10n.content("모래"), detail: L10n.content("조각 전체가 낱알로 풀려요. 낱알은 같은 열의 가장 아래 빈칸을 메워요. 중간에 다른 블록이 있어도 그 아래까지 가지만, 옆 열로는 안 가요."),
                      icon: "circle.grid.3x3.fill", tint: ArcadeSkin.color(0xffd995))

            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var goal: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(L10n.content("가로줄을 채워 점수를 얻어요"), systemImage: "line.3.horizontal")
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(ArcadeSkin.lilac)
                .accessibilityAddTraits(.isHeader)
            Text(L10n.content("빈칸 없이 채운 줄은 사라져요. 더 이상 새 블록이 들어갈 자리가 없으면 끝이에요. 클래식과 아케이드는 10줄마다 빨라져요. 레벨이 10에 도달해도 점수는 계속 쌓여요."))
                .font(.footnote)
                .foregroundStyle(ArcadeSkin.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            PixelCorner(step: 3)
                .fill(ArcadeSkin.lilac.opacity(0.10))
        }
        .overlay {
            PixelCorner(step: 3)
                .strokeBorder(ArcadeSkin.lilac.opacity(0.35), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .accessibilityIdentifier("help-goal")
    }

    private func section<Content: View>(_ title: String, icon: String, tint: Color, id: String,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.heavy))
                .foregroundStyle(tint)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(id)
            VStack(alignment: .leading, spacing: 8, content: content)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { PixelCorner(step: 3).fill(ArcadeSkin.well) }
                .overlay {
                    PixelCorner(step: 3)
                        .strokeBorder(ArcadeSkin.seam.opacity(0.55), lineWidth: 1)
                        .allowsHitTesting(false)
                }
        }
    }

    private func entry(_ title: String, detail: String, icon: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background { PixelCorner(step: 2).fill(tint.opacity(0.14)) }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ArcadeSkin.ink)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(ArcadeSkin.ink.opacity(0.76))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var separator: some View {
        Rectangle()
            .fill(ArcadeSkin.seam.opacity(0.28))
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}
