import SwiftUI

/// The guide content; the presenting screen owns its title, scrolling and dismissal.
struct HowToPlayView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            goal
            section("손가락 조작", icon: "hand.tap", tint: ArcadeSkin.lilac, id: "help-controls") {
                entry("탭", detail: "블록을 돌려요.", icon: "arrow.clockwise", tint: ArcadeSkin.lilac)
                separator
                entry("좌우로 밀기", detail: "블록을 좌우로 옮겨요.", icon: "arrow.left.and.right", tint: ArcadeSkin.lilac)
                separator
                entry("아래로 천천히 밀기", detail: "블록을 한 칸 내려요.", icon: "arrow.down", tint: ArcadeSkin.lilac)
                separator
                entry("아래로 빠르게 쓸기", detail: "블록을 바로 떨어뜨려요.", icon: "bolt.fill", tint: ArcadeSkin.lilac)
            }
            Text("게임판뿐 아니라 오른쪽 점수판과 아래 터치 영역에서도 조작할 수 있어요.")
                .font(.footnote)
                .foregroundStyle(ArcadeSkin.ink.opacity(0.76))
                .fixedSize(horizontal: false, vertical: true)

            section("모드 선택", icon: "square.grid.2x2", tint: ArcadeSkin.lilac, id: "help-modes") {
                entry("클래식", detail: "기본 블록 7가지로 줄을 쌓고 지워요.", icon: "square.grid.2x2.fill", tint: ArcadeSkin.lilac)
                separator
                entry("아케이드", detail: "한 칸부터 다섯 칸까지의 모양과 2×3 블록이 같은 확률로 나와요. 가끔 폭탄이나 모래 효과도 붙어요.", icon: "sparkles", tint: ArcadeSkin.amber)
            }
            section("아케이드 특수 효과", icon: "sparkles", tint: ArcadeSkin.amber, id: "help-powers") {
                entry("폭탄", detail: "폭탄이 놓인 줄을 지우면 주변 5×5칸이 터져요. 범위 안의 다른 폭탄도 이어서 터져요.",
                      icon: "burst.fill", tint: ArcadeSkin.color(0xffab88))
                separator
                entry("모래", detail: "조각 전체가 낱알로 풀려요. 낱알은 같은 열의 가장 아래 빈칸을 메워요. 중간에 다른 블록이 있어도 그 아래까지 가지만, 옆 열로는 안 가요.",
                      icon: "circle.grid.3x3.fill", tint: ArcadeSkin.color(0xffd995))

            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var goal: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("가로줄을 채워 점수를 얻어요", systemImage: "line.3.horizontal")
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(ArcadeSkin.lilac)
                .accessibilityAddTraits(.isHeader)
            Text("빈칸 없이 채운 줄은 사라져요. 더 이상 새 블록이 들어갈 자리가 없으면 끝이에요. 10줄마다 빨라지고, 레벨은 10에서 멈춰도 점수는 계속 쌓여요.")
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
