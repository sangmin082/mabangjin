import Foundation

/// 진행 중인 한 판: 놓은 타일, 되돌리기 기록, 힌트 횟수. 저장했다가 이어서 할 수 있다.
public struct GameState: Codable, Equatable, Sendable {
    public let puzzle: Puzzle
    public private(set) var cells: [Int]
    public private(set) var hints = 0
    private var undoStack: [[Int]] = []
    private var redoStack: [[Int]] = []

    public init(puzzle: Puzzle) {
        self.puzzle = puzzle
        cells = puzzle.givens
    }

    public var n: Int { puzzle.n }

    public func isGiven(_ cell: Int) -> Bool { puzzle.givens[cell] != 0 }

    /// 플레이어가 놓아야 하는 타일 전부 (처음부터 놓인 수는 빠진다)
    public var tiles: [Int] {
        let given = Set(puzzle.givens)
        return (1...(n * n)).filter { !given.contains($0) }
    }

    public func isPlaced(_ value: Int) -> Bool { cells.contains(value) }

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }
    public var isFull: Bool { !cells.contains(0) }
    public var isSolved: Bool { Magic.isMagic(cells, n: n) }

    private mutating func commit(_ next: [Int]) {
        guard next != cells else { return }
        undoStack.append(cells)
        redoStack.removeAll()
        cells = next
    }

    /// 타일을 칸에 놓는다. 그 타일이 다른 칸에 있었으면 옮기고, 칸에 있던 타일은 트레이로 돌아간다.
    public mutating func place(_ value: Int, at cell: Int) {
        guard !isGiven(cell), value >= 1, value <= n * n, !puzzle.givens.contains(value) else { return }
        var next = cells
        if let old = next.firstIndex(of: value) { next[old] = 0 }
        next[cell] = value
        commit(next)
    }

    /// 칸의 타일을 트레이로 돌려놓는다
    public mutating func clear(_ cell: Int) {
        guard !isGiven(cell) else { return }
        var next = cells
        next[cell] = 0
        commit(next)
    }

    /// 두 칸의 내용을 맞바꾼다 (한쪽이 비었으면 옮기기)
    public mutating func swap(_ a: Int, _ b: Int) {
        guard !isGiven(a), !isGiven(b) else { return }
        var next = cells
        next.swapAt(a, b)
        commit(next)
    }

    public mutating func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(cells)
        cells = previous
    }

    public mutating func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(cells)
        cells = next
    }

    /// 놓은 타일을 모두 치운다
    public mutating func reset() { commit(puzzle.givens) }

    // MARK: - 줄의 상태

    public struct LineStatus: Equatable, Sendable {
        public let sum: Int
        public let empties: Int
        public let target: Int
        /// 목표까지 남은 값 (넘쳤으면 음수)
        public var remaining: Int { target - sum }
        public var isComplete: Bool { empties == 0 }
        public var isCorrect: Bool { empties == 0 && sum == target }
    }

    /// `Magic.lines`와 같은 순서: 행, 열, 대각선 ↘, 대각선 ↙
    public var lineStatuses: [LineStatus] {
        let target = Magic.constant(n)
        return Magic.lines(n).map { line in
            let values = line.map { cells[$0] }
            return LineStatus(sum: values.reduce(0, +), empties: values.filter { $0 == 0 }.count, target: target)
        }
    }

    // MARK: - 힌트

    public enum Hint: Equatable, Sendable {
        /// 틀린 자리에 놓인 타일들을 트레이로 돌려보냈다
        case removed([Int])
        /// 한 칸을 채웠다
        case filled(cell: Int)
    }

    /// 해가 하나뿐인 퍼즐에서만 쓴다. 틀린 타일이 있으면 그것부터 치우고, 없으면 한 칸을 채운다.
    /// 채울 칸은 빈칸이 가장 적은 줄에서 고른다(사람도 거기부터 본다).
    @discardableResult
    public mutating func useHint() -> Hint? {
        guard puzzle.unique, !isSolved else { return nil }
        let wrong = cells.indices.filter { cells[$0] != 0 && cells[$0] != puzzle.solution[$0] }
        if !wrong.isEmpty {
            var next = cells
            for cell in wrong { next[cell] = 0 }
            commit(next)
            hints += 1
            return .removed(wrong)
        }
        let statuses = lineStatuses
        let lines = Magic.lines(n)
        guard let line = lines.indices.filter({ statuses[$0].empties > 0 })
            .min(by: { statuses[$0].empties < statuses[$1].empties }),
            let cell = lines[line].first(where: { cells[$0] == 0 }) else { return nil }
        var next = cells
        next[cell] = puzzle.solution[cell]
        commit(next)
        hints += 1
        return .filled(cell: cell)
    }
}
