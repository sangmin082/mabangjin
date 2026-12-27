import GameKit
import SwiftUI

/// 앱의 뿌리: 맨 아래 탭 네 개 (스테이지 지도, 퍼즐, 대전, 더보기)
struct HomeView: View {
    @State private var router = TabRouter()
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var ads = Ads.shared
    @ObservedObject private var store = Store.shared

    enum Tab: Hashable { case stages, puzzles, versus, more }

    var body: some View {
        @Bindable var router = router
        // 시스템 탭 막대는 숨기고, 각 탭 첫 화면에 직접 그린 탭 막대(HomeTabBar)를 붙인다
        TabView(selection: $router.tab) {
            LevelMapView()
                .tag(Tab.stages)
            PuzzlesView()
                .tag(Tab.puzzles)
            NavigationStack { VersusView().homeTabBar() }
                .tag(Tab.versus)
            MoreView()
                .tag(Tab.more)
        }
        .environment(router)
        .onChange(of: scenePhase) { _, phase in
            // 앱이 뒤로 갈 때 알림을 지금 상태(하트, 오늘의 퍼즐)에 맞춰 다시 잡는다
            if phase == .background { Reminders.reschedule() }
        }
        .tint(Theme.gold)
        .task {
            store.start()
            // Game Center는 조용히 로그인해 둔다 (로그인 화면은 대전 탭이나 순위표를 열 때 띄운다)
            if !ProcessInfo.processInfo.arguments.contains("-uiTestReset") {
                VersusSession.shared.signIn(interactive: false)
            }
            // 추적 허용 창은 앱이 완전히 뜬 뒤에야 나온다
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            ads.start()
        }
        .alert("결제를 마치지 못했습니다", isPresented: $store.purchaseFailed) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("잠시 뒤에 다시 시도해 주세요")
        }
        .alert("복원할 구매가 없습니다", isPresented: $store.nothingToRestore) {
            Button("확인", role: .cancel) {}
        }
    }
}

// MARK: - 카드 공통

private struct Card<Content: View>: View {
    var highlight = false
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20).fill(Theme.slate))
            .overlay(RoundedRectangle(cornerRadius: 20)
                .strokeBorder(highlight ? Theme.gold.opacity(0.55) : Theme.hairline, lineWidth: 1))
    }
}

/// 카드 머리: 둥근 그림, 제목, 설명
private struct CardTitle: View {
    let icon: MenuIcon
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    var chevron = true

    var body: some View {
        HStack(spacing: 14) {
            MenuIconView(icon: icon)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 20, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.text)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.textSoft)
            }
        }
        .contentShape(Rectangle())
    }
}

/// 3×3 마방진 미니 그림
private struct MiniSquare: View {
    var cell: CGFloat = 16

    var body: some View {
        let sample = [4, 9, 2, 3, 5, 7, 8, 1, 6]
        VStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { r in
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { c in
                        let value = sample[r * 3 + c]
                        Text(verbatim: "\(value)")
                            .font(.system(size: cell * 0.56, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.ink)
                            .frame(width: cell, height: cell)
                            .background(RoundedRectangle(cornerRadius: 3).fill(value == 5 ? Theme.gold : Theme.parchment))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 퍼즐 탭

struct PuzzlesView: View {
    @AppStorage("size") private var size = 4
    @AppStorage("difficulty") private var difficulty: Difficulty = .easy
    /// 게임에서 돌아오면 기록을 다시 읽는다
    @State private var statsTick = 0

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.night.ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        header
                            .padding(.top, 20)
                            .padding(.bottom, 8)
                        daily
                        practice
                        HStack(spacing: 12) {
                            free
                            trial
                        }
                        // 두 카드를 높은 쪽에 맞춘다
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .homeTabBar()
            .onAppear { statsTick += 1 }
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            MiniSquare(cell: 15)
            VStack(alignment: .leading, spacing: 2) {
                Text("마방진")
                    .font(.system(size: 30, weight: .black, design: .serif))
                    .foregroundStyle(Theme.text)
                Text("가로, 세로, 대각선의 합을 모두 같게")
                    .font(.system(.footnote, design: .serif))
                    .italic()
                    .foregroundStyle(Theme.textSoft)
            }
        }
    }

    private var daily: some View {
        NavigationLink {
            GameScreen(mode: .daily(day: Stats.dayNumber()))
        } label: {
            Card(highlight: true) {
                CardTitle(icon: .daily, title: "오늘의 퍼즐", detail: dailyDetail)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("menu-daily")
    }

    private var practice: some View {
        Card {
            VStack(alignment: .leading, spacing: 16) {
                CardTitle(icon: .puzzle, title: "퍼즐 풀기", detail: "답이 하나뿐인 퍼즐", chevron: false)
                    .accessibilityElement(children: .combine)

                chips(Array(Magic.sizes), selected: size, id: { "size-\($0)" },
                      label: { Text(verbatim: "\($0)×\($0)") }) { size = $0 }
                chips(Difficulty.allCases, selected: difficulty, id: { "difficulty-\($0.rawValue)" },
                      label: { Text($0.label) }) { difficulty = $0 }

                HStack(alignment: .center) {
                    record
                    Spacer()
                    NavigationLink {
                        GameScreen(mode: .stage(n: size, difficulty: difficulty,
                                                index: Stats.solved(n: size, difficulty: difficulty) + 1))
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "play.fill")
                            Text("시작")
                        }
                        .font(.system(.body, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(Theme.gold))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("menu-stage")
                }
            }
        }
    }

    private var free: some View {
        NavigationLink {
            GameScreen(mode: .free(n: size))
        } label: {
            smallCard(icon: .free, title: "자유 작성", detail: "1만 놓인 \(size)×\(size) 빈 판")
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("menu-free")
    }

    private var trial: some View {
        NavigationLink {
            GameScreen(mode: .trial)
        } label: {
            smallCard(icon: .trial, title: "최종 시험", detail: trialDetail)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("menu-trial")
    }

    private func smallCard(icon: MenuIcon, title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                MenuIconView(icon: icon)
                Text(title)
                    .font(.system(size: 18, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.text)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Theme.textSoft)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
    }

    private var dailyDetail: LocalizedStringKey {
        _ = statsTick
        let streak = Stats.streak
        if Stats.lastDaily == Stats.dayNumber() { return "오늘 완료, \(streak)일 연속" }
        return streak > 0 ? "6×6 보통, \(streak)일 연속" : "6×6 보통, 매일 새 퍼즐"
    }

    private var trialDetail: LocalizedStringKey {
        _ = statsTick
        let passes = Stats.trialPasses
        return passes > 0 ? "7×7 한 시간 제한, \(passes)번 통과" : "7×7 한 시간 제한, 1만 놓인 빈 판"
    }

    private var record: some View {
        let solved = Stats.solved(n: size, difficulty: difficulty)
        let best = Stats.best(n: size, difficulty: difficulty)
        return Group {
            if let best {
                Text("\(solved)개 풀이, 최고 기록 \(clock(best))")
            } else {
                Text("\(solved)개 풀이")
            }
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(Theme.textSoft)
        .id(statsTick)
        .accessibilityIdentifier("record")
    }

    /// 고르기 칩: 고른 것은 금색으로 채운다
    private func chips<Item: Hashable>(_ items: [Item], selected: Item, id: @escaping (Item) -> String,
                                       label: @escaping (Item) -> Text,
                                       choose: @escaping (Item) -> Void) -> some View {
        HStack(spacing: 6) {
            ForEach(items, id: \.self) { item in
                let isSelected = item == selected
                Button {
                    choose(item)
                    Haptics.tap()
                } label: {
                    label(item)
                        .font(.system(.subheadline, design: .rounded).weight(isSelected ? .bold : .medium))
                        .foregroundStyle(isSelected ? Theme.ink : Theme.textSoft)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(RoundedRectangle(cornerRadius: 11).fill(isSelected ? Theme.gold : Theme.slot))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(id(item))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

// MARK: - 더보기 탭

struct MoreView: View {
    @State private var showRules = false
    @State private var tick = 0
    @State private var remindersOn = Reminders.enabled
    @Environment(\.openURL) private var openURL
    @ObservedObject private var ads = Ads.shared
    @ObservedObject private var store = Store.shared

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.night.ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("더보기")
                            .font(.system(size: 30, weight: .black, design: .serif))
                            .foregroundStyle(Theme.text)
                            .padding(.top, 20)
                            .padding(.bottom, 8)
                        stats
                        Button {
                            showRules = true
                        } label: {
                            Card {
                                CardTitle(icon: .rules, title: "규칙과 작성법", detail: "놓는 법, 합계 읽는 법")
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("menu-rules")
                        Button {
                            GameCenter.show(.dashboard)
                        } label: {
                            Card {
                                CardTitle(icon: .trophy, title: "순위표와 업적", detail: "Game Center에서 별, 단계, 대전 순위 보기")
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("menu-gamecenter")
                        shop
                        reminders
                        Button {
                            openURL(ReviewPrompt.writeReviewURL)
                        } label: {
                            Card {
                                CardTitle(icon: .star, title: "별점 남기기", detail: "마방진이 마음에 드셨다면 App Store에서 응원해 주세요")
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("menu-rate")
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .homeTabBar()
            .sheet(isPresented: $showRules) { RulesView() }
            .onAppear { tick += 1 }
        }
    }

    private var reminders: some View {
        Card {
            HStack(spacing: 14) {
                MenuIconView(icon: .bell)
                VStack(alignment: .leading, spacing: 3) {
                    Text("알림")
                        .font(.system(size: 20, weight: .bold, design: .serif))
                        .foregroundStyle(Theme.text)
                    Text("하트가 다 찼을 때, 오늘의 퍼즐이 열렸을 때")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Toggle(isOn: $remindersOn) { Text("알림") }
                    .labelsHidden()
                    .tint(Theme.gold)
                    .accessibilityIdentifier("reminders-toggle")
            }
        }
        .onChange(of: remindersOn) { _, on in Reminders.enabled = on }
    }

    private var stats: some View {
        _ = tick
        return Card {
            VStack(alignment: .leading, spacing: 14) {
                Text("기록")
                    .font(.system(size: 20, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.text)
                SwiftUI.Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 14) {
                    SwiftUI.GridRow {
                        stat("map.fill", "\(Levels.cleared)/\(Levels.count)", "단계")
                        stat("star.fill", "\(Levels.totalStars)", "별")
                        stat("flame.fill", "\(Stats.streak)", "연속")
                    }
                    SwiftUI.GridRow {
                        stat("hourglass", "\(Stats.trialPasses)", "시험 통과")
                        stat("trophy.fill", "\(VersusStats.wins)", "승")
                        stat("xmark.circle", "\(VersusStats.losses)", "패")
                    }
                }
            }
        }
        .accessibilityIdentifier("more-stats")
    }

    private func stat(_ symbol: String, _ value: String, _ label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Image(systemName: symbol)
                .font(.caption)
                .foregroundStyle(Theme.gold)
            Text(verbatim: value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.text)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(label)
                .font(.caption2)
                .foregroundStyle(Theme.textSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var shop: some View {
        if ads.enabled {
            Card(highlight: true) {
                VStack(alignment: .leading, spacing: 14) {
                    CardTitle(icon: .removeAds, title: "광고 제거",
                              detail: "한 번 구매하면 배너와 전면 광고가 사라지고 힌트를 광고 없이 씁니다", chevron: false)
                    Button {
                        Task { await store.buy() }
                    } label: {
                        HStack(spacing: 8) {
                            Text("광고 제거")
                            if let product = store.product {
                                Text(verbatim: product.displayPrice)
                            }
                            if store.busy {
                                ProgressView().tint(Theme.ink)
                            }
                        }
                    }
                    .buttonStyle(GoldButtonStyle(filled: true))
                    .disabled(store.busy)
                    .accessibilityIdentifier("remove-ads")

                    HStack(spacing: 18) {
                        Button("구매 복원") {
                            Task { await store.restore() }
                        }
                        .disabled(store.busy)
                        .accessibilityIdentifier("restore")
                        if ads.privacyOptionsRequired {
                            Button("개인정보 설정") { ads.showPrivacyOptions() }
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.gold)
                }
            }
        }
    }
}
