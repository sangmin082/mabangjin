import SwiftUI

struct HomeView: View {
    @AppStorage("size") private var size = 4
    @AppStorage("difficulty") private var difficulty: Difficulty = .easy
    @AppStorage("glyphs") private var glyphs = false
    @State private var showRules = false
    /// 게임에서 돌아오면 기록을 다시 읽는다
    @State private var statsTick = 0

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.night.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        wordmark
                            .padding(.top, 36)
                            .padding(.bottom, 30)

                        menu

                        Toggle(isOn: $glyphs) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("고대 문자로 보기")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.text)
                                Text("숫자 대신 기호 일곱 개로 적힌 타일")
                                    .font(.caption)
                                    .foregroundStyle(Theme.textSoft)
                            }
                        }
                        .tint(Theme.gold)
                        .padding(.vertical, 16)
                        .accessibilityIdentifier("glyph-toggle")
                    }
                    .padding(.horizontal, 26)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showRules) { RulesView() }
            .onAppear { statsTick += 1 }
        }
        .tint(Theme.gold)
    }

    // MARK: - 워드마크

    private var wordmark: some View {
        HStack(alignment: .center, spacing: 18) {
            // 미니 그림: 3×3 마방진
            let sample = [4, 9, 2, 3, 5, 7, 8, 1, 6]
            VStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { r in
                    HStack(spacing: 3) {
                        ForEach(0..<3, id: \.self) { c in
                            let value = sample[r * 3 + c]
                            Text(verbatim: "\(value)")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.ink)
                                .frame(width: 24, height: 24)
                                .background(RoundedRectangle(cornerRadius: 4).fill(value == 5 ? Theme.gold : Theme.parchment))
                        }
                    }
                }
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text("마방진")
                    .font(.system(size: 42, weight: .black, design: .serif))
                    .foregroundStyle(Theme.text)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                Text("가로·세로·대각선, 모든 줄의 합을 같게")
                    .font(.system(.footnote, design: .serif))
                    .italic()
                    .foregroundStyle(Theme.textSoft)
            }
        }
    }

    // MARK: - 메뉴

    private var menu: some View {
        VStack(alignment: .leading, spacing: 0) {
            NavigationLink {
                GameScreen(mode: .daily(day: Stats.dayNumber()))
            } label: {
                rowLabel(title: "오늘의 퍼즐", detail: dailyDetail)
            }
            .accessibilityIdentifier("menu-daily")

            NavigationLink {
                GameScreen(mode: .stage(n: size, difficulty: difficulty,
                                        index: Stats.solved(n: size, difficulty: difficulty) + 1))
            } label: {
                rowLabel(title: "퍼즐 풀기", detail: "답이 하나뿐인 퍼즐")
            }
            .accessibilityIdentifier("menu-stage")

            picker(Array(Magic.sizes), selected: size, id: { "size-\($0)" },
                   label: { Text(verbatim: "\($0)×\($0)") }) { size = $0 }
                .padding(.bottom, 12)
            HStack(spacing: 0) {
                picker(Difficulty.allCases, selected: difficulty, id: { "difficulty-\($0.rawValue)" },
                       label: { Text($0.label) }) { difficulty = $0 }
                Spacer()
                record
            }
            .padding(.bottom, 18)

            NavigationLink {
                GameScreen(mode: .free(n: size))
            } label: {
                rowLabel(title: "자유 작성", detail: "1만 놓인 \(size)×\(size) 빈 판")
            }
            .accessibilityIdentifier("menu-free")

            NavigationLink {
                GameScreen(mode: .trial)
            } label: {
                rowLabel(title: "최종 시험", detail: trialDetail)
            }
            .accessibilityIdentifier("menu-trial")

            Button {
                showRules = true
            } label: {
                rowLabel(title: "규칙과 작성법", detail: "놓는 법, 합계 읽는 법")
            }
            .accessibilityIdentifier("menu-rules")

            Rectangle().fill(Theme.hairline).frame(height: 1)
        }
    }

    private var dailyDetail: LocalizedStringKey {
        _ = statsTick
        let streak = Stats.streak
        if Stats.lastDaily == Stats.dayNumber() { return "오늘 완료 · 연속 \(streak)일" }
        return streak > 0 ? "6×6 보통 · 연속 \(streak)일" : "6×6 보통 · 매일 새 퍼즐"
    }

    private var trialDetail: LocalizedStringKey {
        _ = statsTick
        let passes = Stats.trialPasses
        return passes > 0 ? "7×7 · 1시간 · 통과 \(passes)번" : "7×7 · 1시간 · 고대 문자"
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
        .font(.caption.monospacedDigit())
        .foregroundStyle(Theme.textSoft)
        .id(statsTick)
        .accessibilityIdentifier("record")
    }

    private func picker<Item: Hashable>(_ items: [Item], selected: Item, id: @escaping (Item) -> String,
                                        label: @escaping (Item) -> Text,
                                        choose: @escaping (Item) -> Void) -> some View {
        HStack(spacing: 20) {
            ForEach(items, id: \.self) { item in
                let isSelected = item == selected
                Button {
                    choose(item)
                    Haptics.tap()
                } label: {
                    label(item)
                        .font(.system(.subheadline, weight: isSelected ? .bold : .regular))
                        .foregroundStyle(isSelected ? Theme.gold : Theme.textSoft)
                        .overlay(alignment: .bottom) {
                            if isSelected {
                                Rectangle().fill(Theme.gold).frame(height: 2).offset(y: 4)
                            }
                        }
                }
                .accessibilityIdentifier(id(item))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private func rowLabel(title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(Theme.hairline).frame(height: 1)
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 23, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.text)
                Spacer()
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Theme.textSoft)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSoft)
            }
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
    }
}
