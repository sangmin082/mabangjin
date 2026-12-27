import SwiftUI

/// 아래 탭 중 어느 것이 열려 있는지. 각 탭 첫 화면의 탭 막대가 함께 쓴다.
@Observable
final class TabRouter {
    var tab: HomeView.Tab = .stages
}

/// 직접 그린 아래 탭 막대. 시스템 탭 막대 대신 각 탭의 첫 화면 아래에 붙는다.
/// 게임 화면처럼 밀려 들어온 화면에는 보이지 않는다.
struct HomeTabBar: View {
    @Environment(TabRouter.self) private var router

    private struct Item: Identifiable {
        let tab: HomeView.Tab
        let icon: MenuIcon
        let title: LocalizedStringKey
        let index: Int
        var id: Int { index }
    }

    private let items = [
        Item(tab: .stages, icon: .tabMap, title: "스테이지", index: 0),
        Item(tab: .puzzles, icon: .puzzle, title: "퍼즐", index: 1),
        Item(tab: .versus, icon: .tabVersus, title: "대전", index: 2),
        Item(tab: .more, icon: .tabChest, title: "더보기", index: 3),
    ]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items) { item in
                button(item)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(alignment: .top) {
            // 위쪽만 둥근 판, 아래는 화면 끝까지
            UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26)
                .fill(Theme.slate)
                .overlay(alignment: .top) {
                    UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26)
                        .strokeBorder(LinearGradient(colors: [Theme.gold.opacity(0.45), Theme.hairline.opacity(0)],
                                                     startPoint: .top, endPoint: .bottom), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.35), radius: 14, y: -4)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func button(_ item: Item) -> some View {
        let selected = router.tab == item.tab
        return Button {
            guard router.tab != item.tab else { return }
            Haptics.tap()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                router.tab = item.tab
            }
        } label: {
            VStack(spacing: 3) {
                ZStack {
                    if selected {
                        Capsule()
                            .fill(Theme.gold.opacity(0.16))
                            .overlay(Capsule().strokeBorder(Theme.gold.opacity(0.45), lineWidth: 1))
                            .frame(width: 62, height: 40)
                            .transition(.scale.combined(with: .opacity))
                    }
                    MenuArtView(icon: item.icon)
                        .frame(width: 30, height: 30)
                        .saturation(selected ? 1 : 0.15)
                        .opacity(selected ? 1 : 0.6)
                        .scaleEffect(selected ? 1.12 : 1)
                        .offset(y: selected ? -1 : 0)
                }
                .frame(height: 42)
                Text(item.title)
                    .font(.system(size: 11, weight: selected ? .bold : .medium))
                    .foregroundStyle(selected ? Theme.gold : Theme.textSoft)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(item.title))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("tab-\(item.index)")
    }
}

extension View {
    /// 탭 첫 화면 아래에 직접 그린 탭 막대를 붙이고 시스템 탭 막대는 숨긴다
    func homeTabBar() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) { HomeTabBar() }
            .toolbar(.hidden, for: .tabBar)
    }
}
