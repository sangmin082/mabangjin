import Foundation

/// 풀이 중인 판: 칸 값과 함께 줄마다의 합·빈칸 수를 들고 다닌다.
struct Grid {
    let n: Int
    let count: Int
    let target: Int
    let lines: [[Int]]
    /// 칸마다 그 칸이 속한 줄 번호
    let cellLines: [[Int]]
    var cells: [Int]
    /// 이미 쓴 수의 비트 집합 (비트 v = 수 v)
    var used: UInt64 = 0
    var lineSum: [Int]
    var lineEmpty: [Int]
    var empties: Int

    /// 같은 수가 두 번 있거나 범위를 벗어나면 nil
    init?(n: Int, cells given: [Int]) {
        self.n = n
        count = n * n
        target = Magic.constant(n)
        lines = Magic.lines(n)
        var membership = [[Int]](repeating: [], count: n * n)
        for (l, line) in lines.enumerated() {
            for cell in line { membership[cell].append(l) }
        }
        cellLines = membership
        cells = [Int](repeating: 0, count: n * n)
        lineSum = [Int](repeating: 0, count: lines.count)
        lineEmpty = [Int](repeating: n, count: lines.count)
        empties = n * n
        for (i, v) in given.enumerated() where v != 0 {
            guard v >= 1, v <= count, !isUsed(v) else { return nil }
            place(v, at: i)
        }
    }

    func isUsed(_ v: Int) -> Bool { used & (1 << UInt64(v)) != 0 }

    mutating func place(_ v: Int, at i: Int) {
        cells[i] = v
        used |= 1 << UInt64(v)
        empties -= 1
        for l in cellLines[i] {
            lineSum[l] += v
            lineEmpty[l] -= 1
        }
    }

    /// 아직 안 쓴 수 (오름차순)
    var unused: [Int] { (1...count).filter { !isUsed($0) } }

    func emptyCells(in line: Int) -> [Int] { lines[line].filter { cells[$0] == 0 } }
}

/// 탐색 풀이기: 해의 개수를 세거나(유일해 확인) 무작위 해 하나를 찾는다.
public enum Solver {

    /// 해의 개수를 `limit`까지 센다. 탐색이 `maxNodes`를 넘으면 nil(알 수 없음).
    public static func countSolutions(n: Int, givens: [Int], limit: Int = 2, maxNodes: Int = 200_000) -> Int? {
        guard let grid = Grid(n: n, cells: givens) else { return 0 }
        var search = Search<SystemRandomNumberGenerator>(limit: limit, maxNodes: maxNodes, rng: nil)
        search.run(grid)
        return search.nodes > maxNodes ? nil : search.found
    }

    /// 주어진 칸을 지키는 해 하나. 값 순서를 섞어서 매번 다른 해가 나온다.
    public static func randomSolution<R: RandomNumberGenerator>(n: Int, givens: [Int], using rng: inout R) -> [Int]? {
        guard let grid = Grid(n: n, cells: givens) else { return nil }
        var search = Search<R>(limit: 1, maxNodes: .max, rng: rng)
        search.run(grid)
        rng = search.rng!
        return search.solution
    }

    private struct Search<R: RandomNumberGenerator> {
        let limit: Int
        let maxNodes: Int
        var rng: R?
        var found = 0
        var nodes = 0
        var solution: [Int]?

        mutating func run(_ start: Grid) {
            var grid = start
            nodes += 1
            guard nodes <= maxNodes, propagate(&grid) else { return }
            if grid.empties == 0 {
                found += 1
                solution = grid.cells
                return
            }
            // 빈칸이 가장 적은 줄에서 가지를 친다
            var best = -1
            for l in grid.lines.indices where grid.lineEmpty[l] >= 2 {
                if best < 0 || grid.lineEmpty[l] < grid.lineEmpty[best] { best = l }
            }
            let cell = grid.emptyCells(in: best)[0]
            let rest = grid.target - grid.lineSum[best]
            let others = grid.lineEmpty[best] - 1
            let free = grid.unused
            let low = free.prefix(others).reduce(0, +), high = free.suffix(others).reduce(0, +)
            var candidates = free.filter { v in
                let remain = rest - v
                if others == 1 { return remain != v && remain >= 1 && remain <= grid.count && !grid.isUsed(remain) }
                return remain >= low && remain <= high
            }
            if rng != nil { candidates.shuffle(using: &rng!) }
            for v in candidates {
                var next = grid
                next.place(v, at: cell)
                run(next)
                if found >= limit || nodes > maxNodes { return }
            }
        }

        /// 한 칸 남은 줄을 채우고, 합이 불가능한 줄이 있으면 false
        private func propagate(_ grid: inout Grid) -> Bool {
            var changed = true
            while changed {
                changed = false
                let free = grid.unused
                var lowSums = [0], highSums = [0]
                for k in 0..<free.count {
                    lowSums.append(lowSums[k] + free[k])
                    highSums.append(highSums[k] + free[free.count - 1 - k])
                }
                for l in grid.lines.indices {
                    let e = grid.lineEmpty[l], rest = grid.target - grid.lineSum[l]
                    if e == 0 {
                        if rest != 0 { return false }
                    } else if e == 1 {
                        guard rest >= 1, rest <= grid.count, !grid.isUsed(rest) else { return false }
                        grid.place(rest, at: grid.emptyCells(in: l)[0])
                        changed = true
                    } else if e > free.count || rest < lowSums[e] || rest > highSums[e] {
                        // 위에서 칸을 채운 뒤에는 free가 조금 낡지만, 범위가 느슨해질 뿐 틀리지는 않는다
                        return false
                    }
                }
            }
            return true
        }
    }
}

/// 사람이 쓰는 추론만으로 푸는 풀이기 — 퍼즐 난이도를 매기는 데 쓴다.
/// 추론은 모두 '반드시 그래야 하는 것'만 따르므로, 끝까지 풀리면 해가 하나뿐이라는 뜻이기도 하다.
public enum Logic {
    public enum Level: Int, Sendable {
        /// 한 칸 남은 줄을 빼서 채우기만
        case singles
        /// 두 칸 남은 줄의 짝, 남은 수의 범위, 들어갈 칸이 하나뿐인 수까지
        case pairs
    }

    public static func solves(n: Int, givens: [Int], level: Level) -> Bool {
        guard var grid = Grid(n: n, cells: givens) else { return false }
        let all = grid.cells.indices.reduce(UInt64(0)) { $0 | (1 << UInt64($1 + 1)) }
        // 빈칸마다 들어갈 수 있는 수의 비트 집합
        var candidates = [UInt64](repeating: 0, count: grid.count)
        for i in grid.cells.indices where grid.cells[i] == 0 { candidates[i] = all & ~grid.used }

        func place(_ v: Int, at i: Int) {
            grid.place(v, at: i)
            candidates[i] = 0
            let mask = ~(UInt64(1) << UInt64(v))
            for j in candidates.indices { candidates[j] &= mask }
        }

        var progress = true
        while progress && grid.empties > 0 {
            progress = false
            for l in grid.lines.indices where grid.lineEmpty[l] == 1 {
                let rest = grid.target - grid.lineSum[l]
                let cell = grid.emptyCells(in: l)[0]
                guard rest >= 1, rest <= grid.count, candidates[cell] & (1 << UInt64(rest)) != 0 else { return false }
                place(rest, at: cell)
                progress = true
            }
            if progress || level == .singles { continue }

            let free = grid.unused
            for l in grid.lines.indices where grid.lineEmpty[l] >= 2 {
                let rest = grid.target - grid.lineSum[l]
                let cells = grid.emptyCells(in: l)
                let others = cells.count - 1
                let low = free.prefix(others).reduce(0, +), high = free.suffix(others).reduce(0, +)
                for (k, cell) in cells.enumerated() {
                    var keep: UInt64 = 0
                    for v in free where candidates[cell] & (1 << UInt64(v)) != 0 {
                        let remain = rest - v
                        let fits: Bool
                        if others == 1 {
                            let partner = cells[1 - k]
                            fits = remain != v && remain >= 1 && remain <= grid.count
                                && candidates[partner] & (1 << UInt64(remain)) != 0
                        } else {
                            fits = remain >= low && remain <= high
                        }
                        if fits { keep |= 1 << UInt64(v) }
                    }
                    if keep != candidates[cell] {
                        candidates[cell] = keep
                        progress = true
                    }
                }
            }
            for i in candidates.indices where grid.cells[i] == 0 {
                let set = candidates[i]
                if set == 0 { return false }
                if set & (set - 1) == 0 {
                    place(set.trailingZeroBitCount, at: i)
                    progress = true
                }
            }
            // 들어갈 칸이 하나뿐인 수
            for v in grid.unused {
                let bit = UInt64(1) << UInt64(v)
                let homes = candidates.indices.filter { candidates[$0] & bit != 0 }
                if homes.isEmpty { return false }
                if homes.count == 1 {
                    place(v, at: homes[0])
                    progress = true
                }
            }
        }
        return grid.empties == 0 && Magic.isMagic(grid.cells, n: n)
    }
}
