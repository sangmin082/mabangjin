import XCTest
@testable import MabangjinCore

final class EngineTests: XCTestCase {

    func testMagicConstant() {
        XCTAssertEqual(Magic.constant(3), 15)
        XCTAssertEqual(Magic.constant(4), 34)
        XCTAssertEqual(Magic.constant(7), 175)
    }

    func testIsMagic() {
        XCTAssertTrue(Magic.isMagic([2, 7, 6, 9, 5, 1, 4, 3, 8], n: 3))
        XCTAssertFalse(Magic.isMagic([2, 7, 6, 9, 5, 1, 4, 8, 3], n: 3))
        XCTAssertFalse(Magic.isMagic([5, 5, 5, 5, 5, 5, 5, 5, 5], n: 3))   // 합은 맞지만 같은 수
        XCTAssertFalse(Magic.isMagic([2, 7, 6, 9, 5, 1, 4, 3, 0], n: 3))
    }

    func testConstructionMethods() {
        for n in [3, 5, 7] { XCTAssertTrue(Magic.isMagic(Constructor.siamese(n), n: n), "샴 \(n)") }
        XCTAssertTrue(Magic.isMagic(Constructor.lux(6), n: 6))
        XCTAssertTrue(Magic.isMagic(Constructor.lux(10), n: 10))
        var rng = SeededRandom(seed: 1)
        for n in [5, 7] {
            for _ in 0..<50 {
                let square = Constructor.pandiagonal(n, using: &rng)
                XCTAssertTrue(Magic.isMagic(square, n: n))
                // 범대각: 판을 밀어 옮겨도 마방진
                let dr = Int.random(in: 0..<n, using: &rng), dc = Int.random(in: 0..<n, using: &rng)
                var shifted = square
                for r in 0..<n {
                    for c in 0..<n {
                        let from: Int = ((r + dr) % n) * n + (c + dc) % n
                        shifted[r * n + c] = square[from]
                    }
                }
                XCTAssertTrue(Magic.isMagic(shifted, n: n))
            }
        }
    }

    func testKnightMethodWorksFromAnyCell() {
        for n in [5, 7] {
            for r in 0..<n {
                for c in 0..<n {
                    let square = Constructor.knight(n, startRow: r, startCol: c)
                    XCTAssertEqual(square[r * n + c], 1)
                    XCTAssertTrue(Magic.isMagic(square, n: n), "\(n)차 (\(r), \(c))")
                }
            }
        }
    }

    func testRandomSquaresAreMagicAndVaried() {
        var rng = SeededRandom(seed: 7)
        for n in Magic.sizes {
            var seen = Set<[Int]>()
            for _ in 0..<60 {
                let square = Constructor.random(n, using: &rng)
                XCTAssertTrue(Magic.isMagic(square, n: n), "\(n)차")
                seen.insert(square)
            }
            XCTAssertGreaterThanOrEqual(seen.count, n == 3 ? 8 : 30, "\(n)차가 다양하지 않음")
        }
    }

    func testSolverCountsSolutions() {
        // 3×3 마방진은 여덟 가지
        XCTAssertEqual(Solver.countSolutions(n: 3, givens: [Int](repeating: 0, count: 9), limit: 100), 8)
        // 1이 구석에 있으면 해가 없다
        XCTAssertEqual(Solver.countSolutions(n: 3, givens: [1, 0, 0, 0, 0, 0, 0, 0, 0]), 0)
        // 1이 변 가운데면 좌우 대칭 두 가지
        XCTAssertEqual(Solver.countSolutions(n: 3, givens: [0, 1, 0, 0, 0, 0, 0, 0, 0], limit: 100), 2)
        XCTAssertEqual(Solver.countSolutions(n: 3, givens: [8, 1, 0, 0, 0, 0, 0, 0, 0]), 1)
        // 4×4는 880 × 8 = 7040가지
        XCTAssertEqual(Solver.countSolutions(n: 4, givens: [Int](repeating: 0, count: 16), limit: 10_000, maxNodes: .max), 7040)
        // 같은 수가 두 번 주어지면 0
        XCTAssertEqual(Solver.countSolutions(n: 3, givens: [2, 2, 0, 0, 0, 0, 0, 0, 0]), 0)
    }

    func testPuzzlesMatchTheirDifficulty() {
        for n in Magic.sizes {
            for difficulty in Difficulty.allCases {
                for index in 1...(n == 7 ? 4 : 8) {
                    let seed = SeededRandom.seed(n, difficulty.rawValue, index)
                    let puzzle = Generator.puzzle(n: n, difficulty: difficulty, seed: seed)
                    let name = "\(n)차 \(difficulty) #\(index)"
                    XCTAssertTrue(Magic.isMagic(puzzle.solution, n: n), name)
                    XCTAssertTrue(puzzle.unique)
                    for (given, answer) in zip(puzzle.givens, puzzle.solution) {
                        XCTAssertTrue(given == 0 || given == answer, name)
                    }
                    XCTAssertGreaterThan(puzzle.blanks, 0, name)
                    XCTAssertEqual(Solver.countSolutions(n: n, givens: puzzle.givens, maxNodes: 2_000_000), 1, name)
                    switch difficulty {
                    case .easy: XCTAssertTrue(Logic.solves(n: n, givens: puzzle.givens, level: .singles), name)
                    case .normal: XCTAssertTrue(Logic.solves(n: n, givens: puzzle.givens, level: .pairs), name)
                    case .hard: break
                    }
                    // 같은 시드는 같은 퍼즐
                    XCTAssertEqual(puzzle, Generator.puzzle(n: n, difficulty: difficulty, seed: seed), name)
                }
            }
        }
    }

    func testHarderMeansMoreBlanks() {
        for n in 4...7 {
            func average(_ difficulty: Difficulty) -> Double {
                let blanks = (1...6).map { Generator.puzzle(n: n, difficulty: difficulty, seed: SeededRandom.seed(n, $0)).blanks }
                return Double(blanks.reduce(0, +)) / Double(blanks.count)
            }
            let (easy, normal, hard) = (average(.easy), average(.normal), average(.hard))
            print("\(n)차 빈칸 평균 — 쉬움 \(easy), 보통 \(normal), 어려움 \(hard) / \(n * n)칸")
            XCTAssertLessThan(easy, normal)
            XCTAssertLessThanOrEqual(normal, hard)
        }
    }

    func testFreePuzzleHasOnlyOne() {
        var positions = Set<Int>()
        for seed in 0..<200 {
            for n in Magic.sizes {
                let puzzle = Generator.free(n: n, seed: UInt64(seed))
                XCTAssertEqual(puzzle.givens.filter { $0 != 0 }, [1])
                XCTAssertFalse(puzzle.unique)
                XCTAssertTrue(Magic.isMagic(puzzle.solution, n: n))
                XCTAssertEqual(puzzle.solution[puzzle.givens.firstIndex(of: 1)!], 1)
                if n == 7 { positions.insert(puzzle.givens.firstIndex(of: 1)!) }
            }
        }
        // 7×7에서는 1이 여러 자리에 나온다
        XCTAssertGreaterThan(positions.count, 40)
    }

    func testGameStatePlaceSwapUndo() {
        let puzzle = Puzzle(n: 3, givens: [2, 0, 0, 0, 5, 0, 0, 0, 0], solution: [2, 7, 6, 9, 5, 1, 4, 3, 8], unique: true)
        var game = GameState(puzzle: puzzle)
        XCTAssertEqual(game.tiles, [1, 3, 4, 6, 7, 8, 9])
        game.place(7, at: 0)                       // 주어진 칸에는 못 놓는다
        game.place(5, at: 1)                       // 주어진 수는 타일이 아니다
        XCTAssertEqual(game.cells, puzzle.givens)
        XCTAssertFalse(game.canUndo)

        game.place(7, at: 1)
        game.place(6, at: 2)
        XCTAssertEqual(game.lineStatuses[0], GameState.LineStatus(sum: 15, empties: 0, target: 15))
        XCTAssertTrue(game.lineStatuses[0].isCorrect)
        game.place(7, at: 3)                       // 이미 놓인 타일을 고르면 옮겨진다
        XCTAssertEqual(game.cells, [2, 0, 6, 7, 5, 0, 0, 0, 0])
        game.place(9, at: 3)                       // 있던 타일은 트레이로
        XCTAssertFalse(game.isPlaced(7))
        game.swap(3, 2)
        XCTAssertEqual(game.cells, [2, 0, 9, 6, 5, 0, 0, 0, 0])
        game.undo()
        game.undo()
        XCTAssertEqual(game.cells, [2, 0, 6, 7, 5, 0, 0, 0, 0])
        game.redo()
        XCTAssertEqual(game.cells, [2, 0, 6, 9, 5, 0, 0, 0, 0])
        game.clear(2)
        XCTAssertFalse(game.canRedo)
        game.reset()
        XCTAssertEqual(game.cells, puzzle.givens)
        game.undo()
        XCTAssertEqual(game.cells, [2, 0, 0, 9, 5, 0, 0, 0, 0])
    }

    func testHintsRemoveMistakesThenSolve() throws {
        let puzzle = Generator.puzzle(n: 5, difficulty: .normal, seed: 99)
        var game = GameState(puzzle: puzzle)
        let blank = puzzle.givens.firstIndex(of: 0)!
        let wrongTile = game.tiles.first { $0 != puzzle.solution[blank] }!
        game.place(wrongTile, at: blank)
        XCTAssertEqual(game.useHint(), .removed([blank]))
        XCTAssertEqual(game.cells, puzzle.givens)
        var steps = 0
        while !game.isSolved {
            guard case .filled = game.useHint() else { return XCTFail("힌트가 멈춤") }
            steps += 1
        }
        XCTAssertEqual(steps, puzzle.blanks)
        XCTAssertEqual(game.hints, steps + 1)
        XCTAssertNil(game.useHint())

        // 저장했다가 다시 읽어도 같다
        let restored = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(game))
        XCTAssertEqual(restored, game)

        // 자유 작성에는 힌트가 없다
        var free = GameState(puzzle: Generator.free(n: 7, seed: 1))
        XCTAssertNil(free.useHint())
        XCTAssertEqual(free.tiles.count, 48)
    }

    func testAnyMagicSquareSolvesFreePuzzle() {
        let puzzle = Generator.free(n: 3, seed: 5)
        var game = GameState(puzzle: puzzle)
        // 정답으로 기억해 둔 판을 좌우로 뒤집은 다른 마방진도, 1의 자리만 맞으면 통과한다
        let one = puzzle.givens.firstIndex(of: 1)!
        let other = (0..<8).map { Constructor.transformed(puzzle.solution, n: 3, symmetry: $0) }
            .first { $0 != puzzle.solution && $0[one] == 1 }!
        for (cell, value) in other.enumerated() where value != 1 { game.place(value, at: cell) }
        XCTAssertTrue(game.isSolved)
    }

    func testGlyphDigits() {
        XCTAssertEqual(Glyph.digits(1), [1])
        XCTAssertEqual(Glyph.digits(7), [7])
        XCTAssertEqual(Glyph.digits(8), [1, 1])
        XCTAssertEqual(Glyph.digits(14), [1, 7])
        XCTAssertEqual(Glyph.digits(49), [6, 7])
        XCTAssertEqual(Set((1...49).map { Glyph.digits($0) }).count, 49)
        for v in 1...49 { XCTAssertEqual(Glyph.value(Glyph.digits(v)), v) }
    }

    func testGenerationIsFastEnough() {
        let start = Date()
        _ = Generator.puzzle(n: 7, difficulty: .hard, seed: 12345)
        let elapsed = Date().timeIntervalSince(start)
        print("7차 어려움 생성: \(elapsed)초")
        XCTAssertLessThan(elapsed, 5)
    }
}
