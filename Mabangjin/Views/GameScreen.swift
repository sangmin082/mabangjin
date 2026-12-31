import StoreKit
import SwiftUI

struct GameScreen: View {
    @StateObject private var model: GameModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview
    @State private var showRules = false
    @State private var confirmReset = false
    @State private var confirmHintAd = false
    @State private var hintCredits = HintBank.credits
    @ObservedObject private var ads = Ads.shared
    @ObservedObject private var store = Store.shared
    @ObservedObject private var hearts = Hearts.shared
    /// 스테이지를 깨고 받은 별
    @State private var earnedStars = 0
    @State private var confirmResign = false
    /// 1:1 대전이면 상대와 주고받는 세션
    private let versus: VersusSession?

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(mode: GameMode, versus: VersusSession? = nil) {
        _model = StateObject(wrappedValue: GameModel(mode: mode))
        self.versus = versus
    }

    var body: some View {
        ZStack {
            Theme.night.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                if let versus {
                    VersusBar(session: versus, model: model)
                }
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
                if !model.mode.isTrial, !model.mode.isVersus {
                    BannerSlot()
                }
            }
            if let outcome = model.outcome {
                resultCard(outcome)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: model.outcome)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $showRules) { RulesView() }
        .onReceive(timer) { _ in
            if scenePhase == .active { model.tick() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.tick() } else { model.pause() }
        }
        .onDisappear { model.pause() }
        .onChange(of: model.outcome) { _, outcome in
            guard let outcome else { return }
            ads.gameFinished()
            if let level = model.mode.level {
                switch outcome {
                case .solved:
                    earnedStars = Levels.record(level: level, seconds: model.elapsed, hints: model.game?.hints ?? 0)
                    if ReviewPrompt.shouldAsk(level: level, stars: earnedStars) {
                        Task {
                            // 결과 카드를 본 뒤에 묻는다
                            try? await Task.sleep(for: .seconds(1.5))
                            requestReview()
                        }
                    }
                case .timeUp, .wrongBoard:
                    hearts.lose()
                default:
                    break
                }
            }
            if outcome == .solved {
                GameCenter.sync()
                Reminders.askOnceAfterSuccess()
                if case let .weekly(week, _) = model.mode, let total = Weekly.total(week: week) {
                    GameCenter.submitWeekly(seconds: total)
                }
            }
        }
        .confirmationDialog("지금 나가면 이번 대전은 패배로 기록됩니다", isPresented: $confirmResign,
                            titleVisibility: .visible) {
            Button("나가기", role: .destructive) {
                versus?.resign()
                dismiss()
            }
            Button("취소", role: .cancel) {}
        }
        .confirmationDialog("힌트를 다 썼습니다", isPresented: $confirmHintAd, titleVisibility: .visible) {
            Button("광고 보기") { watchAdForHints() }
            Button {
                Task { await store.buyHints() }
            } label: {
                if let price = store.hintPack?.displayPrice {
                    Text("힌트 \(Store.hintPackAmount)개 구매") + Text(verbatim: " (\(price))")
                } else {
                    Text("힌트 \(Store.hintPackAmount)개 구매")
                }
            }
            .accessibilityIdentifier("buy-hints")
            Button("취소", role: .cancel) {}
        } message: {
            Text("광고를 보면 힌트 \(HintBank.reward)개, 힌트 묶음을 사면 \(Store.hintPackAmount)개를 받습니다")
        }
        .onReceive(store.$hintsAdded.dropFirst()) { _ in
            hintCredits = HintBank.credits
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
                if model.mode.isVersus, model.isPlaying {
                    confirmResign = true
                } else {
                    dismiss()
                }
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
        case let .level(level):
            Text("\(level)단계") + Text(verbatim: "  \(Levels.spec(level).n)×\(Levels.spec(level).n) ")
                + Text(Levels.spec(level).difficulty.label)
        case .versus:
            Text("1:1 대전")
        case let .weekly(_, index):
            Text("주간 챌린지") + Text(verbatim: "  \(index + 1)/\(Weekly.count)")
        }
    }

    private var timeLabel: some View {
        let remaining = model.remaining
        let urgent = (remaining ?? .max) <= (model.mode.isTrial ? 300 : 30)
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
            if (model.game?.puzzle.unique ?? false) && !model.mode.isVersus {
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
        let good = outcome == .solved || outcome == .won
        return ZStack(alignment: .bottom) {
            // 완성한 판이 보이도록 위쪽은 거의 가리지 않는다
            LinearGradient(colors: [.clear, Theme.night.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(true)
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: resultIcon(outcome))
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(good ? Theme.gold : Theme.vermilion)
                    Text(resultTitle(outcome))
                        .font(.system(size: 26, weight: .black, design: .serif))
                        .foregroundStyle(Theme.text)
                        .accessibilityIdentifier("result")
                }
                if model.mode.level != nil, outcome == .solved {
                    StarRow(stars: earnedStars, size: 22)
                        .padding(.vertical, 2)
                        .accessibilityIdentifier("stars")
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
                if outcome == .timeUp, model.mode.level != nil, !model.extended {
                    extendButton
                }
                if let card = shareCard(outcome) {
                    ShareResultButton(card: card)
                        .padding(.top, 6)
                }
                HStack(spacing: 10) {
                    Button(homeLabel) {
                        ads.interstitialIfDue { dismiss() }
                    }
                        .buttonStyle(GoldButtonStyle())
                        .accessibilityIdentifier("home")
                    nextButton(outcome)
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

    /// 스테이지 시간 초과: 광고를 보고(광고 제거면 그냥) 30초 더. 잃은 하트는 돌려준다
    private var extendButton: some View {
        Button {
            if ads.enabled {
                ads.showRewarded { earned in
                    guard earned else { return }
                    extendTime()
                }
            } else {
                extendTime()
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: ads.enabled ? "play.rectangle.fill" : "clock.arrow.circlepath")
                Text(ads.enabled ? "광고 보고 \(GameModel.extraSeconds)초 더" : "\(GameModel.extraSeconds)초 더 하기")
            }
        }
        .buttonStyle(GoldButtonStyle(filled: true))
        .padding(.top, 8)
        .accessibilityIdentifier("extend-time")
    }

    private func extendTime() {
        hearts.gain()
        model.extendTime()
    }

    /// 공유할 결과: 오늘의 퍼즐과 주간 챌린지를 끝냈을 때
    private func shareCard(_ outcome: Outcome) -> ShareCard? {
        guard outcome == .solved, let game = model.game else { return nil }
        switch model.mode {
        case let .daily(day):
            return ShareCard(kind: .daily(day: day), seconds: model.elapsed, hints: game.hints,
                             givens: game.puzzle.givens.map { $0 != 0 }, n: game.n, streak: Stats.streak)
        case let .weekly(week, _):
            guard let total = Weekly.total(week: week) else { return nil }
            return ShareCard(kind: .weekly(week: week), seconds: total, hints: nil,
                             givens: game.puzzle.givens.map { $0 != 0 }, n: game.n, streak: nil)
        default:
            return nil
        }
    }

    @ViewBuilder
    private func nextButton(_ outcome: Outcome) -> some View {
        switch model.mode {
        case .daily, .versus:
            EmptyView()
        case let .weekly(week, _) where outcome == .solved && Weekly.nextIndex(week: week) == nil:
            EmptyView()
        case .trial where outcome == .solved:
            EmptyView()
        case .level where outcome != .solved && !hearts.canPlay:
            // 하트가 없으면 광고를 보고 하나 받아 바로 다시 도전
            if ads.enabled {
                Button {
                    ads.showRewarded { earned in
                        guard earned else { return }
                        hearts.gain()
                        model.next()
                    }
                } label: {
                    Label("하트 받기", systemImage: "play.rectangle")
                }
                .buttonStyle(GoldButtonStyle(filled: true))
                .accessibilityIdentifier("refill")
            }
        default:
            Button(nextLabel(outcome)) {
                ads.interstitialIfDue { model.next() }
            }
                .buttonStyle(GoldButtonStyle(filled: true))
                .accessibilityIdentifier("next")
        }
    }

    private var homeLabel: LocalizedStringKey {
        switch model.mode {
        case .level: "지도로"
        case .versus: "나가기"
        default: "홈으로"
        }
    }

    private func resultIcon(_ outcome: Outcome) -> String {
        switch outcome {
        case .solved: "sparkles"
        case .won: "trophy.fill"
        case .lost: "flag.fill"
        case .timeUp: model.mode.level == nil ? "hourglass.bottomhalf.filled" : "heart.slash.fill"
        case .wrongBoard: "heart.slash.fill"
        }
    }

    private func resultTitle(_ outcome: Outcome) -> LocalizedStringKey {
        switch outcome {
        case .timeUp: return "시간 초과"
        case .wrongBoard: return "합이 맞지 않습니다"
        case .won: return "승리"
        case .lost: return "패배"
        case .solved:
            if let level = model.mode.level { return "\(level)단계 완료" }
            if case let .weekly(week, _) = model.mode, Weekly.total(week: week) != nil { return "주간 챌린지 완료" }
            return model.mode.isTrial ? "시험 통과" : "마방진 완성"
        }
    }

    private func resultDetail(_ outcome: Outcome) -> LocalizedStringKey {
        switch outcome {
        case .timeUp where model.mode.level == nil:
            return "한 시간이 모두 흘렀습니다. 판은 사라집니다"
        case .timeUp, .wrongBoard:
            if hearts.unlimited { return "하트 무제한" }
            return "하트 \(hearts.count)개 남음"
        case .lost:
            return versus?.opponentLeft == true ? "상대가 나갔습니다" : "상대가 먼저 완성했습니다"
        case .won where versus?.opponentLeft == true:
            return "상대가 나갔습니다"
        case .solved where model.mode.isWeekly:
            if case let .weekly(week, _) = model.mode, let total = Weekly.total(week: week) {
                return "다섯 판 합계 \(clock(total))"
            }
            return "걸린 시간 \(clock(model.elapsed))"
        case .solved, .won:
            return "걸린 시간 \(clock(model.elapsed))"
        }
    }

    private func nextLabel(_ outcome: Outcome) -> LocalizedStringKey {
        if case .level = model.mode { return outcome == .solved ? "다음 단계" : "다시 도전" }
        if outcome == .timeUp { return "다시 도전" }
        if case .stage = model.mode { return "다음 퍼즐" }
        if model.mode.isWeekly { return "다음 퍼즐" }
        return "새 판"
    }
}

/// 별 세 개 중 받은 만큼 금빛으로
struct StarRow: View {
    let stars: Int
    var size: CGFloat = 12

    var body: some View {
        HStack(spacing: size * 0.2) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: "star.fill")
                    .font(.system(size: size, weight: .bold))
                    .foregroundStyle(i < stars ? Theme.gold : Theme.hairline)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(stars)"))
    }
}
