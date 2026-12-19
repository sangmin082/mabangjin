import SwiftUI

struct GameScreen: View {
    @StateObject private var model: GameModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var showRules = false
    @State private var confirmReset = false
    @State private var confirmHintAd = false
    @State private var hintCredits = HintBank.credits
    @ObservedObject private var ads = Ads.shared
    @ObservedObject private var store = Store.shared

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(mode: GameMode) {
        _model = StateObject(wrappedValue: GameModel(mode: mode))
    }

    var body: some View {
        ZStack {
            Theme.night.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                if let game = model.game {
                    GeometryReader { geo in
                        play(game, in: geo.size)
                    }
                } else {
                    Spacer()
                    ProgressView()
                        .tint(Theme.gold)
                    Text("퍼즐을 만드는 중…")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSoft)
                        .padding(.top, 12)
                    Spacer()
                }
                // 최종 시험은 한 시간 동안 판에만 집중하도록 배너를 두지 않는다
                if !model.mode.isTrial {
                    BannerSlot()
                }
            }
            if let outcome = model.outcome {
                resultCard(outcome)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: model.outcome)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showRules) { RulesView() }
        .onReceive(timer) { _ in
            if scenePhase == .active { model.tick() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.tick() } else { model.pause() }
        }
        .onDisappear { model.pause() }
        .onChange(of: model.outcome) { _, outcome in
            if outcome != nil { ads.gameFinished() }
        }
        .confirmationDialog("광고를 보고 힌트 \(HintBank.reward)개를 받을까요?", isPresented: $confirmHintAd,
                            titleVisibility: .visible) {
            Button("광고 보기") { watchAdForHints() }
            Button("취소", role: .cancel) {}
        }
        .confirmationDialog("놓은 타일을 모두 치울까요?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("모두 치우기", role: .destructive) { model.reset() }
            Button("취소", role: .cancel) {}
        }
    }

    // MARK: - 머리글

    private var topBar: some View {
        HStack(spacing: 0) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(.body, weight: .semibold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("나가기"))
            .accessibilityIdentifier("back")

            VStack(alignment: .leading, spacing: 1) {
                title
                    .font(.system(.headline, design: .serif))
                    .foregroundStyle(Theme.text)
                if let game = model.game {
                    Text("한 줄의 합 \(Magic.constant(game.n))")
                        .font(.caption)
                        .foregroundStyle(Theme.textSoft)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("title")

            Spacer()

            timeLabel
            Button {
                showRules = true
            } label: {
                Image(systemName: "questionmark.circle")
                    .font(.system(.body, weight: .semibold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("규칙"))
        }
        .foregroundStyle(Theme.gold)
        .padding(.horizontal, 4)
    }

    private var title: Text {
        switch model.mode {
        case let .stage(n, difficulty, index):
            Text(verbatim: "\(n)×\(n) ") + Text(difficulty.label) + Text(verbatim: " #\(index)")
        case .daily:
            Text("오늘의 퍼즐")
        case let .free(n):
            Text(verbatim: "\(n)×\(n) ") + Text("자유 작성")
        case .trial:
            Text("최종 시험")
        }
    }

    private var timeLabel: some View {
        let remaining = model.remaining
        let urgent = (remaining ?? .max) <= 300
        return HStack(spacing: 5) {
            Image(systemName: remaining == nil ? "clock" : "hourglass")
                .font(.caption.weight(.semibold))
            Text(verbatim: clock(remaining ?? model.elapsed))
                .font(.system(.body, design: .rounded).weight(.semibold))
                .monospacedDigit()
        }
        .foregroundStyle(urgent ? Theme.vermilion : Theme.text)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("time")
        .accessibilityLabel(Text(verbatim: clock(remaining ?? model.elapsed)))
    }

    // MARK: - 판과 트레이

    private func play(_ game: GameState, in size: CGSize) -> some View {
        let n = game.n
        let width = size.width - 24
        let unit = min(width / (CGFloat(n) + BoardView.badgeRatio), 66)
        let board = BoardView.size(n: n, unit: unit)
        let count = model.trayOrder.count
        // 판·안내·버튼을 빼고 남는 높이에 트레이를 맞춘다. 너무 작아지면 스크롤한다.
        let trayHeight = size.height - board.height - 132
        // 남는 자리를 가장 잘 채우는 열 수를 고른다: 타일이 가장 커지는 쪽
        let (columns, tile) = Self.trayLayout(count: count, width: width, height: trayHeight)

        return VStack(spacing: 0) {
            BoardView(
                game: game,
                selection: model.selection,
                showSums: !model.mode.isTrial,
                flashedCell: model.flashedCell,
                unit: unit,
                onTap: { model.tapCell($0) }
            )
            .padding(.top, 4)

            Text(status(game))
                .font(.system(.footnote, weight: .medium))
                .foregroundStyle(Theme.textSoft)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 36)
                .padding(.horizontal, 16)
                .accessibilityIdentifier("status")

            ScrollView(.vertical, showsIndicators: false) {
                TrayView(
                    game: game,
                    order: model.trayOrder,
                    selection: model.selection,
                        columns: columns,
                    tile: tile,
                    onTap: { model.tapTile($0) }
                )
                .padding(.top, 4)
                .frame(maxWidth: .infinity)
            }
            .accessibilityIdentifier("tray")

            controls
        }
        .frame(maxWidth: .infinity)
    }

    static func trayLayout(count: Int, width: CGFloat, height: CGFloat) -> (columns: Int, tile: CGFloat) {
        guard count > 0 else { return (1, 52) }
        var best = (columns: min(count, 9), tile: CGFloat(0))
        for columns in min(count, 5)...10 where columns <= count {
            let rows = Int((Double(count) / Double(columns)).rounded(.up))
            let byWidth = (width - TrayView.gap * CGFloat(columns - 1)) / CGFloat(columns)
            let byHeight = height / CGFloat(rows) - TrayView.gap
            let tile = min(byWidth, byHeight, 60)
            // 크기가 거의 같으면 열이 많은(줄이 적은) 쪽
            if tile > best.tile + 1 { best = (columns, tile) }
        }
        return (min(best.columns, count), max(30, best.tile))
    }

    private func status(_ game: GameState) -> LocalizedStringKey {
        switch model.notice {
        case let .hintRemoved(count): return "틀린 자리에 있던 타일 \(count)개를 돌려놓았습니다"
        case .hintFilled: return "한 칸을 채웠습니다"
        case .notMagic: return "다 채웠지만 합이 맞지 않는 줄이 있습니다"
        case nil: break
        }
        switch model.selection {
        case .tile: return "놓을 칸을 누르세요"
        case let .cell(cell):
            return game.cells[cell] == 0 ? "놓을 타일을 누르세요" : "옮길 칸을 누르세요. 한 번 더 누르면 타일이 빠집니다"
        case nil: break
        }
        if model.mode.isTrial { return "모든 줄의 합이 같아지도록 타일을 놓으세요" }
        return "타일을 고르고 칸을 누르세요. 가장자리 숫자는 그 줄에 남은 합입니다"
    }

    private var controls: some View {
        HStack(spacing: 0) {
            control("arrow.uturn.backward", "되돌리기", id: "undo", enabled: model.game?.canUndo ?? false) { model.undo() }
            control("arrow.uturn.forward", "다시 하기", id: "redo", enabled: model.game?.canRedo ?? false) { model.redo() }
            if model.game?.puzzle.unique ?? false {
                control(hintIcon, hintLabel, id: "hint", enabled: model.canHint) { hintTapped() }
            }
            control("trash", "모두 치우기", id: "reset", enabled: model.game?.canUndo ?? false) { confirmReset = true }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 4)
    }

    // MARK: - 힌트 (광고가 켜져 있으면 개수 제한)

    private var hintIcon: String {
        ads.enabled && hintCredits == 0 ? "play.rectangle" : "lightbulb"
    }

    private var hintLabel: LocalizedStringKey {
        guard ads.enabled else { return "힌트" }
        return hintCredits > 0 ? "힌트 \(hintCredits)" : "힌트 +\(HintBank.reward)"
    }

    private func hintTapped() {
        guard ads.enabled else {
            model.hint()
            return
        }
        if hintCredits > 0 {
            spendHint()
        } else {
            confirmHintAd = true
        }
    }

    private func spendHint() {
        HintBank.credits -= 1
        hintCredits = HintBank.credits
        model.hint()
    }

    private func watchAdForHints() {
        ads.showRewarded { earned in
            guard earned else { return }
            HintBank.credits += HintBank.reward
            hintCredits = HintBank.credits
            if model.canHint { spendHint() }
        }
    }

    private func control(_ icon: String, _ label: LocalizedStringKey, id: String, enabled: Bool,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .semibold))
                Text(label)
                    .font(.caption2)
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(Rectangle())
        }
        .foregroundStyle(Theme.gold)
        .opacity(enabled && model.isPlaying ? 1 : 0.3)
        .disabled(!enabled || !model.isPlaying)
        .accessibilityIdentifier(id)
    }

    // MARK: - 결과

    private func resultCard(_ outcome: Outcome) -> some View {
        let hints = model.game?.hints ?? 0
        return ZStack(alignment: .bottom) {
            // 완성한 판이 보이도록 위쪽은 거의 가리지 않는다
            LinearGradient(colors: [.clear, Theme.night.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(true)
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: outcome == .solved ? "sparkles" : "hourglass.bottomhalf.filled")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(outcome == .solved ? Theme.gold : Theme.vermilion)
                    Text(resultTitle(outcome))
                        .font(.system(size: 26, weight: .black, design: .serif))
                        .foregroundStyle(Theme.text)
                        .accessibilityIdentifier("result")
                }
                Group {
                    if outcome == .solved, hints > 0 {
                        Text(resultDetail(outcome)) + Text(verbatim: " (") + Text("힌트 \(hints)번") + Text(verbatim: ")")
                    } else {
                        Text(resultDetail(outcome))
                    }
                }
                .font(.subheadline)
                .foregroundStyle(Theme.textSoft)
                .multilineTextAlignment(.center)
                HStack(spacing: 10) {
                    Button("홈으로") {
                        ads.interstitialIfDue { dismiss() }
                    }
                        .buttonStyle(GoldButtonStyle())
                        .accessibilityIdentifier("home")
                    if case .daily = model.mode {
                        EmptyView()
                    } else if !(model.mode.isTrial && outcome == .solved) {
                        Button(nextLabel(outcome)) {
                            ads.interstitialIfDue { model.next() }
                        }
                            .buttonStyle(GoldButtonStyle(filled: true))
                            .accessibilityIdentifier("next")
                    }
                }
                .padding(.top, 10)
            }
            .padding(22)
            .frame(maxWidth: 360)
            .background(
                RoundedRectangle(cornerRadius: 18)
                    .fill(Theme.slate)
                    .shadow(color: .black.opacity(0.4), radius: 18, y: 6)
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private func resultTitle(_ outcome: Outcome) -> LocalizedStringKey {
        if outcome == .timeUp { return "시간 초과" }
        return model.mode.isTrial ? "시험 통과" : "마방진 완성"
    }

    private func resultDetail(_ outcome: Outcome) -> LocalizedStringKey {
        if outcome == .timeUp { return "한 시간이 모두 흘렀습니다. 판은 사라집니다" }
        return "걸린 시간 \(clock(model.elapsed))"
    }

    private func nextLabel(_ outcome: Outcome) -> LocalizedStringKey {
        if outcome == .timeUp { return "다시 도전" }
        if case .stage = model.mode { return "다음 퍼즐" }
        return "새 판"
    }
}
