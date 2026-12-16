import SwiftUI

struct HomeView: View {
    @AppStorage("size") private var size = 4
    @AppStorage("difficulty") private var difficulty: Difficulty = .easy
    @State private var showRules = false
    /// 게임에서 돌아오면 기록을 다시 읽는다
    @State private var statsTick = 0
    @ObservedObject private var ads = Ads.shared
    @ObservedObject private var store = Store.shared

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        masthead
                            .padding(.top, 28)
                            .padding(.bottom, 28)

                        dailyCard
                            .padding(.bottom, 32)

                        stageSection
                            .padding(.bottom, 32)

                        moreSection
                            .padding(.bottom, 28)

                        shop
                            .padding(.bottom, 28)
                    }
                    .padding(.horizontal, 22)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showRules) { RulesView() }
            .onAppear { statsTick += 1 }
            .task {
                store.start()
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
        .tint(Theme.ink)
    }

    // MARK: - 머리

    private var masthead: some View {
        HStack(alignment: .center, spacing: 16) {
            LogoSeal(size: 58)
            VStack(alignment: .leading, spacing: 3) {
                Text("마방진")
                    .font(Theme.display)
                    .foregroundStyle(Theme.ink)
                Text("가로·세로·대각선, 모든 줄의 합을 같게")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.inkSoft)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - 오늘의 퍼즐

    private var dailyCard: some View {
        _ = statsTick
        let done = Stats.lastDaily == Stats.dayNumber()
        return NavigationLink {
            GameScreen(mode: .daily(day: Stats.dayNumber()))
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Eyebrow("오늘의 퍼즐")
                    Spacer()
                    Text(verbatim: Date.now.formatted(.dateTime.month().day()))
                        .font(Theme.eyebrow)
                        .foregroundStyle(Theme.inkSoft)
                }
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(verbatim: "6×6")
                            .font(Theme.numeral(40, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Text(dailyDetail)
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.inkSoft)
                    }
                    Spacer()
                    if done {
                        Seal(size: 54, filled: false) {
                            Text("완료")
                                .font(.system(size: 15, weight: .black, design: .serif))
                                .foregroundStyle(Theme.seal)
                        }
                        .rotationEffect(.degrees(-8))
                    } else {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Theme.paper)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Theme.ink))
                    }
                }
                .padding(.top, 14)
            }
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.sheet)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Theme.rule, lineWidth: 1)
            )
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("menu-daily")
    }

    // MARK: - 퍼즐 풀기

    private var stageSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("퍼즐 풀기")
                    .font(Theme.heading)
                    .foregroundStyle(Theme.ink)
                Spacer()
                record
            }
            Text("답이 하나뿐인 퍼즐")
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSoft)
                .padding(.top, 3)

            Eyebrow("크기")
                .padding(.top, 18)
                .padding(.bottom, 8)
            HStack(spacing: 8) {
                ForEach(Array(Magic.sizes), id: \.self) { n in
                    chip(selected: n == size, id: "size-\(n)") {
                        size = n
                    } label: {
                        Text(verbatim: "\(n)")
                            .font(Theme.numeral(19, weight: .semibold))
                    }
                }
            }

            Eyebrow("난이도")
                .padding(.top, 16)
                .padding(.bottom, 8)
            HStack(spacing: 0) {
                ForEach(Difficulty.allCases, id: \.self) { item in
                    segment(selected: item == difficulty, id: "difficulty-\(item.rawValue)") {
                        difficulty = item
                    } label: {
                        Text(item.label)
                    }
                }
            }
            .padding(3)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.rule.opacity(0.6)))

            NavigationLink {
                GameScreen(mode: .stage(n: size, difficulty: difficulty,
                                        index: Stats.solved(n: size, difficulty: difficulty) + 1))
            } label: {
                HStack(spacing: 6) {
                    Text(verbatim: "\(size)×\(size)")
                        .monospacedDigit()
                    Text(difficulty.label)
                    Text("시작")
                }
            }
            .buttonStyle(InkButtonStyle())
            .padding(.top, 20)
            .accessibilityIdentifier("menu-stage")
        }
    }

    private func chip(selected: Bool, id: String, action: @escaping () -> Void,
                      @ViewBuilder label: () -> some View) -> some View {
        Button {
            action()
            Haptics.tap()
        } label: {
            label()
                .foregroundStyle(selected ? Theme.paper : Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(selected ? Theme.ink : Theme.sheet)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(selected ? Color.clear : Theme.rule, lineWidth: 1)
                )
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func segment(selected: Bool, id: String, action: @escaping () -> Void,
                         @ViewBuilder label: () -> some View) -> some View {
        Button {
            action()
            Haptics.tap()
        } label: {
            label()
                .font(.system(size: 15, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? Theme.ink : Theme.inkSoft)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.sheet)
                            .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
                    }
                }
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var record: some View {
        let solved = Stats.solved(n: size, difficulty: difficulty)
        let best = Stats.best(n: size, difficulty: difficulty)
        return Group {
            if let best {
                Text("\(solved)개 풀이 · 최고 \(clock(best))")
            } else {
                Text("\(solved)개 풀이")
            }
        }
        .font(.system(size: 13).monospacedDigit())
        .foregroundStyle(Theme.inkSoft)
        .id(statsTick)
        .accessibilityIdentifier("record")
    }

    // MARK: - 그 밖의 메뉴

    private var moreSection: some View {
        VStack(spacing: 0) {
            NavigationLink {
                GameScreen(mode: .free(n: size))
            } label: {
                row(icon: "square.grid.3x3", title: "자유 작성", detail: "1만 놓인 \(size)×\(size) 빈 판")
            }
            .buttonStyle(PressableStyle())
            .accessibilityIdentifier("menu-free")

            divider

            NavigationLink {
                GameScreen(mode: .trial)
            } label: {
                row(icon: "hourglass", title: "최종 시험", detail: trialDetail)
            }
            .buttonStyle(PressableStyle())
            .accessibilityIdentifier("menu-trial")

            divider

            Button {
                showRules = true
            } label: {
                row(icon: "book.closed", title: "규칙과 작성법", detail: "놓는 법, 합계 읽는 법")
            }
            .buttonStyle(PressableStyle())
            .accessibilityIdentifier("menu-rules")
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.sheet)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Theme.rule, lineWidth: 1)
        )
    }

    private var divider: some View {
        Rectangle().fill(Theme.rule).frame(height: 1).padding(.leading, 58)
    }

    private func row(icon: String, title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(Theme.ink)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkSoft)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.forward")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.inkFaint)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }

    // MARK: - 광고 제거

    @ViewBuilder
    private var shop: some View {
        if ads.enabled {
            VStack(alignment: .leading, spacing: 12) {
                Button {
                    Task { await store.buy() }
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("광고 제거")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                            Text("한 번 구매하면 배너·전면 광고가 사라지고 힌트를 광고 없이 씁니다")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.inkSoft)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        if store.busy {
                            ProgressView().tint(Theme.ink)
                        } else if let product = store.product {
                            Text(verbatim: product.displayPrice)
                                .font(.system(size: 14, weight: .semibold).monospacedDigit())
                                .foregroundStyle(Theme.ink)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Capsule().strokeBorder(Theme.ruleStrong.opacity(0.5), lineWidth: 1))
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Theme.rule, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    )
                }
                .buttonStyle(PressableStyle())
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
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.inkSoft)
                .padding(.leading, 4)
            }
        }
    }

    private var dailyDetail: LocalizedStringKey {
        _ = statsTick
        let streak = Stats.streak
        if Stats.lastDaily == Stats.dayNumber() { return "오늘 완료 · 연속 \(streak)일" }
        return streak > 0 ? "보통 · 연속 \(streak)일" : "보통 · 매일 새 퍼즐"
    }

    private var trialDetail: LocalizedStringKey {
        _ = statsTick
        let passes = Stats.trialPasses
        return passes > 0 ? "7×7 · 1시간 · 통과 \(passes)번" : "7×7 · 1시간 · 1만 놓인 빈 판"
    }
}
