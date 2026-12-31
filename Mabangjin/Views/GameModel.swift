import Foundation
import SwiftUI

/// 어떤 판을 하는가
enum GameMode: Hashable, Sendable {
    /// 답이 하나뿐인 퍼즐. `index`는 그 크기·난이도의 몇 번째 퍼즐인지(1부터)
    case stage(n: Int, difficulty: Difficulty, index: Int)
    /// 오늘의 퍼즐. `day`는 20261209 같은 날짜 수
    case daily(day: Int)
    /// 자유 작성: 1만 놓인 빈 판
    case free(n: Int)
    /// 최종 시험: 7×7 자유 작성, 1시간, 합계는 맞음·틀림만
    case trial
    /// 스테이지 지도의 `level`번. 제한 시간이 있고, 실패하면 하트가 준다
    case level(Int)
    /// 1:1 대전. 두 기기가 같은 seed로 같은 퍼즐을 만든다
    case versus(seed: UInt64, n: Int, difficulty: Difficulty)
    /// 주간 챌린지. `week`는 202652 같은 주 번호, `index`는 0~4
    case weekly(week: Int, index: Int)

    static let dailySize = 6
    static let dailyDifficulty = Difficulty.normal
    static let trialSeconds = 60 * 60

    var saveKey: String {
        switch self {
        case let .stage(n, difficulty, index): "save.stage.\(n).\(difficulty.rawValue).\(index)"
        case let .daily(day): "save.daily.\(day)"
        case let .free(n): "save.free.\(n)"
        case .trial: "save.trial"
        case let .level(level): "save.level.\(level)"
        case .versus: "save.versus"
        case let .weekly(week, index): "save.weekly.\(week).\(index)"
        }
    }

    var isTrial: Bool { self == .trial }

    var isWeekly: Bool {
        if case .weekly = self { return true }
        return false
    }

    var isVersus: Bool {
        if case .versus = self { return true }
        return false
    }

    var level: Int? {
        if case let .level(level) = self { return level }
        return nil
    }

    /// 화면에 머문 시간으로 재는 제한 시간(초). 최종 시험은 실제 시각으로 따로 잰다.
    var timeLimit: Int? {
        if case let .level(level) = self { return Levels.spec(level).timeLimit }
        return nil
    }
}

/// 저장해 두는 진행 상황
private struct SavedGame: Codable {
    var game: GameState
    var elapsed: Int
    var deadline: Date?
    /// 스테이지에서 광고로 늘린 시간(초)
    var bonus: Int?
}

enum Selection: Equatable {
    case tile(Int)
    case cell(Int)
}

enum Outcome: Equatable {
    case solved
    case timeUp
    /// 스테이지: 다 채웠지만 합이 맞지 않음
    case wrongBoard
    /// 대전 승패
    case won
    case lost
}

/// 화면 아래 한 줄 안내에 잠깐 띄우는 알림
enum Notice: Equatable {
    case hintRemoved(Int)
    case hintFilled
    case notMagic
}

final class GameModel: ObservableObject {
    @Published private(set) var mode: GameMode
    /// nil이면 퍼즐을 만드는 중
    @Published private(set) var game: GameState?
    @Published private(set) var selection: Selection?
    @Published private(set) var outcome: Outcome?
    @Published private(set) var elapsed = 0
    @Published private(set) var notice: Notice?
    /// 트레이에 타일을 늘어놓는 순서
    @Published private(set) var trayOrder: [Int] = []
    /// 힌트로 방금 채운 칸
    @Published private(set) var flashedCell: Int?

    /// 스테이지 시간 초과 뒤 "30초 더"로 늘린 시간
    @Published private(set) var bonusSeconds = 0
    /// 이번 판에서 이미 시간을 늘렸는가 (한 판에 한 번)
    var extended: Bool { bonusSeconds > 0 }
    static let extraSeconds = 30

    private var deadline: Date?

    /// 스테이지 제한 시간 (늘린 시간 포함)
    private var limit: Int? { mode.timeLimit.map { $0 + bonusSeconds } }

    init(mode: GameMode) {
        self.mode = mode
        load()
    }

    // MARK: - 불러오기·저장

    private func load() {
        selection = nil
        outcome = nil
        notice = nil
        flashedCell = nil
        bonusSeconds = 0
        if !mode.isVersus, let data = UserDefaults.standard.data(forKey: mode.saveKey),
           let saved = try? JSONDecoder().decode(SavedGame.self, from: data) {
            bonusSeconds = saved.bonus ?? 0
            begin(saved.game, elapsed: saved.elapsed, deadline: saved.deadline)
            return
        }
        game = nil
        let mode = self.mode
        Task { @MainActor in
            let puzzle = await Task.detached(priority: .userInitiated) { GameModel.makePuzzle(mode) }.value
            guard mode == self.mode, self.game == nil else { return }
            let deadline = mode.isTrial ? Date().addingTimeInterval(TimeInterval(GameMode.trialSeconds)) : nil
            self.begin(GameState(puzzle: puzzle), elapsed: 0, deadline: deadline)
            self.save()
        }
    }

    private static func makePuzzle(_ mode: GameMode) -> Puzzle {
        switch mode {
        case let .stage(n, difficulty, index):
            return Generator.puzzle(n: n, difficulty: difficulty, seed: SeededRandom.seed(1, n, difficulty.rawValue, index))
        case let .daily(day):
            return Generator.puzzle(n: GameMode.dailySize, difficulty: GameMode.dailyDifficulty,
                                    seed: SeededRandom.seed(2, day))
        case let .free(n):
            return Generator.free(n: n, seed: UInt64.random(in: 0...UInt64.max))
        case .trial:
            return Generator.free(n: 7, seed: UInt64.random(in: 0...UInt64.max))
        case let .level(level):
            let spec = Levels.spec(level)
            return Generator.puzzle(n: spec.n, difficulty: spec.difficulty, seed: SeededRandom.seed(3, level))
        case let .versus(seed, n, difficulty):
            return Generator.puzzle(n: n, difficulty: difficulty, seed: seed)
        case let .weekly(week, index):
            let spec = Weekly.spec(index)
            return Generator.puzzle(n: spec.n, difficulty: spec.difficulty, seed: SeededRandom.seed(4, week, index))
        }
    }

    private func begin(_ state: GameState, elapsed: Int, deadline: Date?) {
        self.deadline = deadline
        self.elapsed = elapsed
        trayOrder = state.tiles
        game = state
        tick()
    }

    private func save() {
        guard let game, outcome == nil, !mode.isVersus else { return }
        let saved = SavedGame(game: game, elapsed: elapsed, deadline: deadline, bonus: bonusSeconds)
        if let data = try? JSONEncoder().encode(saved) {
            UserDefaults.standard.set(data, forKey: mode.saveKey)
        }
    }

    private func clearSave() {
        UserDefaults.standard.removeObject(forKey: mode.saveKey)
    }

    /// 화면을 떠날 때
    func pause() { save() }

    // MARK: - 시간

    /// 최종 시험에서 남은 시간(초). 다른 모드에서는 nil
    var remaining: Int? {
        if deadline != nil { return max(0, GameMode.trialSeconds - elapsed) }
        if let limit { return max(0, limit - elapsed) }
        return nil
    }

    /// 1초마다 화면이 부른다
    func tick() {
        guard game != nil, outcome == nil else { return }
        if let deadline {
            let left = Int(deadline.timeIntervalSinceNow.rounded(.up))
            elapsed = min(GameMode.trialSeconds, max(0, GameMode.trialSeconds - left))
            if left <= 0 {
                outcome = .timeUp
                selection = nil
                clearSave()
                Haptics.failure()
            }
        } else {
            elapsed += 1
            if let limit, elapsed >= limit {
                fail(.timeUp)
                return
            }
            if elapsed % 10 == 0 { save() }
        }
    }

    // MARK: - 조작

    var isPlaying: Bool { game != nil && outcome == nil }

    /// 트레이의 타일을 눌렀다
    func tapTile(_ value: Int) {
        guard isPlaying, let state = game, !state.isPlaced(value) else { return }
        if case let .cell(cell) = selection {
            game?.place(value, at: cell)
            selection = nil
            Haptics.place()
            afterMove()
        } else {
            selection = selection == .tile(value) ? nil : .tile(value)
            Haptics.tap()
        }
    }

    /// 판의 칸을 눌렀다
    func tapCell(_ cell: Int) {
        guard isPlaying, let state = game, !state.isGiven(cell) else { return }
        switch selection {
        case let .tile(value):
            game?.place(value, at: cell)
            selection = nil
            Haptics.place()
            afterMove()
        case let .cell(other) where other == cell:
            // 같은 칸을 한 번 더: 타일을 빼거나 선택을 푼다
            selection = nil
            if state.cells[cell] != 0 {
                game?.clear(cell)
                Haptics.tap()
                afterMove()
            }
        case let .cell(other) where state.cells[other] != 0 || state.cells[cell] != 0:
            game?.swap(other, cell)
            selection = nil
            Haptics.place()
            afterMove()
        default:
            selection = .cell(cell)
            Haptics.tap()
        }
    }

    func undo() {
        guard isPlaying else { return }
        game?.undo()
        selection = nil
        afterMove()
    }

    func redo() {
        guard isPlaying else { return }
        game?.redo()
        selection = nil
        afterMove()
    }

    func reset() {
        guard isPlaying else { return }
        game?.reset()
        selection = nil
        afterMove()
    }

    var canHint: Bool { isPlaying && !mode.isVersus && (game?.puzzle.unique ?? false) }

    /// 정답 자리에 놓인 빈칸 수 (대전에서 상대에게 알려 주는 진행 정도)
    var correctCount: Int {
        guard let game else { return 0 }
        return game.cells.indices.filter { !game.isGiven($0) && game.cells[$0] == game.puzzle.solution[$0] }.count
    }

    var blankCount: Int { game?.puzzle.blanks ?? 0 }

    func hint() {
        guard canHint, let result = game?.useHint() else { return }
        selection = nil
        Haptics.tap()
        afterMove()
        switch result {
        case let .removed(cells):
            notice = .hintRemoved(cells.count)
        case let .filled(cell):
            notice = .hintFilled
            flashedCell = cell
        }
    }

    private func afterMove() {
        notice = nil
        flashedCell = nil
        guard let game else { return }
        if game.isSolved {
            finish(game)
        } else {
            if game.isFull {
                // 스테이지는 다 채웠는데 틀리면 실패
                if mode.level != nil {
                    fail(.wrongBoard)
                    return
                }
                notice = .notMagic
            }
            save()
        }
    }

    private func fail(_ result: Outcome) {
        outcome = result
        selection = nil
        clearSave()
        Haptics.failure()
    }

    /// 스테이지 시간 초과 뒤 한 번, 시간을 늘려 이어 푼다
    func extendTime() {
        guard outcome == .timeUp, mode.level != nil, !extended, game != nil else { return }
        bonusSeconds = GameModel.extraSeconds
        outcome = nil
        save()
    }

    /// 대전에서 상대가 먼저 끝냈거나 나갔을 때
    func endVersus(won: Bool) {
        guard mode.isVersus, outcome == nil || outcome == .won else { return }
        outcome = won ? .won : .lost
        selection = nil
        if !won { Haptics.failure() }
    }

    private func finish(_ game: GameState) {
        outcome = mode.isVersus ? .won : .solved
        selection = nil
        clearSave()
        Haptics.success()
        switch mode {
        case let .stage(n, difficulty, index):
            // 힌트를 쓴 판은 최고 기록에서 뺀다
            Stats.recordStage(n: n, difficulty: difficulty, index: index, seconds: game.hints == 0 ? elapsed : 0)
        case let .daily(day):
            Stats.recordDaily(day: day)
        case .free:
            break
        case .trial:
            Stats.recordTrial(seconds: elapsed)
        case .level, .versus:
            // 별과 하트, 승패는 화면 쪽에서 기록한다
            break
        case let .weekly(week, index):
            // 힌트 한 번에 30초를 더한다
            Stats.recordWeekly(week: week, index: index, seconds: elapsed + game.hints * Weekly.hintPenalty)
        }
    }

    // MARK: - 다음 판

    /// 다음 퍼즐(퍼즐 풀기) 또는 새 판(자유 작성·최종 시험)
    func next() {
        if case let .stage(n, difficulty, index) = mode {
            mode = .stage(n: n, difficulty: difficulty, index: index + 1)
        }
        // 스테이지는 깼으면 다음 번호, 실패했으면 같은 번호를 다시
        if case let .level(level) = mode, outcome == .solved {
            mode = .level(min(Levels.count, level + 1))
        }
        // 주간 챌린지는 아직 안 푼 다음 퍼즐로
        if case let .weekly(week, _) = mode, outcome == .solved, let index = Weekly.nextIndex(week: week) {
            mode = .weekly(week: week, index: index)
        }
        clearSave()
        load()
    }
}
