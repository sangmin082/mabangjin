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
            Theme.paper.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                if let game = model.game {
                    GeometryReader { geo in
                        play(game, in: geo.size)
                    }
                } else {
                    Spacer()
                    ProgressView()
                        .tint(Theme.inkSoft)
                    Text("퍼즐을 만드는 중…")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSoft)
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
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.25), value: model.outcome)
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
        ZStack {
            VStack(spacing: 2) {
                title
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.ink)
                if let game = model.game {
                    Text("한 줄의 합 \(Magic.constant(game.n))")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("title")

            HStack(spacing: 0) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(Text("나가기"))
                .accessibilityIdentifier("back")

                Spacer()

                timeLabel
                Button {
                    showRules = true
                } label: {
                    Image(systemName: "questionmark.circle")
                        .font(.system(size: 18, weight: .regular))
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(Text("규칙"))
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 6)
        .padding(.top, 2)
    }

    private var title: Text {
        switch model.mode {
        case let .stage(n, difficulty, index):
            Text(verbatim: "\(n)×\(n) · ") + Text(difficulty.label) + Text(verbatim: " · #\(index)")
        case .daily:
            Text("오늘의 퍼즐")
        case let .free(n):
            Text(verbatim: "\(n)×\(n) · ") + Text("자유 작성")
        case .trial:
            Text("최종 시험")
        }
    }

    private var timeLabel: some View {
        let remaining = model.remaining
        let urgent = (remaining ?? .max) <= 300
        return Text(verbatim: clock(remaining ?? model.elapsed))
            .font(Theme.numeral(15, weight: .medium))
            .foregroundStyle(urgent ? Theme.seal : Theme.inkSoft)
            .padding(.horizontal, 2)
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("time")
            .accessibilityLabel(Text(verbatim: clock(remaining ?? model.elapsed)))
    }

    // MARK: - 판과 트레이

    private func play(_ game: GameState, in size: CGSize) -> some View {
        let n = game.n
        let width = size.width - 32
        let unit = min(width / (CGFloat(n) + BoardView.badgeRatio), 68)
        let board = BoardView.size(n: n, unit: unit)
        let count = model.trayOrder.count
        let columns = count <= 9 ? max(count, 1) : (count <= 36 ? 9 : 10)
        let rows = max(1, Int((Double(count) / Double(columns)).rounded(.up)))
        // 판·안내·버튼을 빼고 남는 높이에 트레이를 맞춘다. 너무 작아지면 스크롤한다.
        let trayHeight = size.height - board.height - 140
        let byWidth = (width - TrayView.gap * CGFloat(columns - 1)) / CGFloat(columns)
        let byHeight = trayHeight / CGFloat(rows) - TrayView.gap
        let tile = max(30, min(byWidth, byHeight, 50))

        return VStack(spacing: 0) {
            BoardView(
                game: game,
                selection: model.selection,
                showSums: !model.mode.isTrial,
                flashedCell: model.flashedCell,
                unit: unit,
                onTap: { model.tapCell($0) }
            )
            // 합계 띠만큼 오른쪽으로 치우친 판을 화면 가운데로
            .offset(x: min(unit * BoardView.badgeRatio / 2, max(0, (size.width - board.width) / 2 - 6)))
            .padding(.top, 2)

            Text(status(game))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(model.notice == .notMagic ? Theme.seal : Theme.inkSoft)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 40)
                .padding(.horizontal, 24)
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
                .padding(.top, 6)
                .frame(maxWidth: .infinity)
            }
            .accessibilityIdentifier("tray")

            controls
        }
        .frame(maxWidth: .infinity)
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
        VStack(spacing: 0) {
            Rectangle().fill(Theme.rule).frame(height: 1)
            HStack(spacing: 0) {
                control("arrow.uturn.backward", "되돌리기", id: "undo", enabled: model.game?.canUndo ?? false) { model.undo() }
                control("arrow.uturn.forward", "다시 하기", id: "redo", enabled: model.game?.canRedo ?? false) { model.redo() }
                if model.game?.puzzle.unique ?? false {
                    control(hintIcon, hintLabel, id: "hint", enabled: model.canHint) { hintTapped() }
                }
                control("eraser", "모두 치우기", id: "reset", enabled: model.game?.canUndo ?? false) { confirmReset = true }
            }
            .padding(.horizontal, 8)
            .padding(.top, 4)
            .padding(.bottom, 2)
        }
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
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .regular))
                    .frame(height: 22)
                Text(label)
                    .font(.system(size: 11, weight: .medium))
            }
            .frame(maxWidth: .infinity, minHeight: 50)
        }
        .buttonStyle(PressableStyle())
        .foregroundStyle(Theme.ink)
        .opacity(enabled && model.isPlaying ? 1 : 0.28)
        .disabled(!enabled || !model.isPlaying)
        .accessibilityIdentifier(id)
    }

    // MARK: - 결과

    private func resultCard(_ outcome: Outcome) -> some View {
        let hints = model.game?.hints ?? 0
        let solved = outcome == .solved
        return ZStack {
            Theme.paper.opacity(0.72).ignoresSafeArea()
                .background(.ultraThinMaterial)
            VStack(spacing: 0) {
                // 도장
                Seal(size: 92, filled: false) {
                    Text(solved ? "완성" : "끝")
                        .font(.system(size: 28, weight: .black, design: .serif))
                        .foregroundStyle(Theme.seal)
                }
                .rotationEffect(.degrees(-8))
                .opacity(solved ? 1 : 0.55)
                .padding(.bottom, 22)
                .accessibilityHidden(true)

                Text(resultTitle(outcome))
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .accessibilityIdentifier("result")
                Text(resultDetail(outcome))
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
                if solved, hints > 0 {
                    Text("힌트 \(hints)번")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.inkFaint)
                        .padding(.top, 4)
                }
                VStack(spacing: 10) {
                    if case .daily = model.mode {
                        EmptyView()
                    } else if !(model.mode.isTrial && solved) {
                        Button(nextLabel(outcome)) {
                            ads.interstitialIfDue { model.next() }
                        }
                        .buttonStyle(InkButtonStyle())
                        .accessibilityIdentifier("next")
                    }
                    Button("홈으로") {
                        ads.interstitialIfDue { dismiss() }
                    }
                    .buttonStyle(OutlineButtonStyle())
                    .accessibilityIdentifier("home")
                }
                .padding(.top, 28)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 32)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.sheet)
                    .shadow(color: .black.opacity(0.12), radius: 24, y: 10)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Theme.rule, lineWidth: 1)
            )
            .padding(24)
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
