import Foundation

public enum Difficulty: Int, CaseIterable, Codable, Sendable {
    /// 한 칸 남은 줄을 빼기만 하면 끝까지 풀린다
    case easy
    /// 두 줄을 엮거나 남은 수를 따져야 한다
    case normal
    /// 해는 하나지만 가정해 보고 모순을 찾아야 할 수 있다
    case hard
}

/// 퍼즐 하나. `givens`는 처음부터 놓인 수(0은 빈칸), `solution`은 완성된 판.
/// `unique`가 false면 자유 작성(1만 고정) — 합만 맞으면 어떤 배치든 정답이다.
public struct Puzzle: Codable, Equatable, Sendable {
    public let n: Int
    public let givens: [Int]
    public let solution: [Int]
    public let unique: Bool

    public init(n: Int, givens: [Int], solution: [Int], unique: Bool) {
        self.n = n
        self.givens = givens
        self.solution = solution
        self.unique = unique
    }

    public var blanks: Int { givens.filter { $0 == 0 }.count }
}

public enum Generator {

    /// 해가 하나뿐인 퍼즐. 완성된 마방진에서 칸을 하나씩 지우며, 난이도에 맞는 풀이법으로 여전히 풀리는지 확인한다.
    public static func puzzle(n: Int, difficulty: Difficulty, seed: UInt64) -> Puzzle {
        var rng = SeededRandom(seed: seed)
        var best: Puzzle?
        // 아래 단계 풀이법으로도 풀리는 판이 나오면 몇 번 다시 만든다 (작은 판은 어쩔 수 없이 쉬울 수 있다)
        for _ in 0..<(difficulty == .easy ? 1 : 4) {
            let solution = Constructor.random(n, using: &rng)
            var givens = solution
            func dig(_ stillSolvable: ([Int]) -> Bool) {
                for cell in Array(givens.indices).shuffled(using: &rng) where givens[cell] != 0 {
                    let value = givens[cell]
                    givens[cell] = 0
                    if !stillSolvable(givens) { givens[cell] = value }
                }
            }
            let puzzle: Puzzle
            switch difficulty {
            case .easy:
                dig { Logic.solves(n: n, givens: $0, level: .singles) }
                return Puzzle(n: n, givens: givens, solution: solution, unique: true)
            case .normal:
                dig { Logic.solves(n: n, givens: $0, level: .pairs) }
                puzzle = Puzzle(n: n, givens: givens, solution: solution, unique: true)
                if !Logic.solves(n: n, givens: givens, level: .singles) { return puzzle }
            case .hard:
                dig { Logic.solves(n: n, givens: $0, level: .pairs) }
                dig { Solver.countSolutions(n: n, givens: $0, limit: 2, maxNodes: 4_000) == 1 }
                puzzle = Puzzle(n: n, givens: givens, solution: solution, unique: true)
                if !Logic.solves(n: n, givens: givens, level: .pairs) { return puzzle }
            }
            if best == nil || puzzle.blanks > best!.blanks { best = puzzle }
        }
        return best!
    }

    /// 자유 작성: 1 하나만 놓인 빈 판. 3×3은 1이 변 가운데에만 올 수 있고,
    /// 5×5·7×7은 범대각 마방진 덕분에 어느 칸에나 올 수 있다.
    public static func free(n: Int, seed: UInt64) -> Puzzle {
        var rng = SeededRandom(seed: seed)
        let solution: [Int]
        if n == 5 || n == 7 {
            let square = Constructor.pandiagonal(n, using: &rng)
            solution = Constructor.transformed(square, n: n, symmetry: Int.random(in: 0..<8, using: &rng))
        } else {
            solution = Constructor.random(n, using: &rng)
        }
        let givens = solution.map { $0 == 1 ? 1 : 0 }
        return Puzzle(n: n, givens: givens, solution: solution, unique: false)
    }
}
