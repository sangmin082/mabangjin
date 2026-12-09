import Foundation

/// 완성된 마방진을 만든다. 크기마다 알려진 작성법을 쓰고, 마방진 성질을 지키는 변형으로 다양하게 만든다.
public enum Constructor {

    /// 홀수 차 — 샴 방식: 맨 윗줄 가운데에서 시작해 오른쪽 위로 가고, 막히면 한 칸 아래로.
    public static func siamese(_ n: Int) -> [Int] {
        precondition(n % 2 == 1)
        var cells = [Int](repeating: 0, count: n * n)
        var r = 0, c = n / 2
        for v in 1...(n * n) {
            cells[r * n + c] = v
            let nr = (r + n - 1) % n, nc = (c + 1) % n
            if cells[nr * n + nc] != 0 {
                r = (r + 1) % n
            } else {
                r = nr
                c = nc
            }
        }
        return cells
    }

    /// 5차·7차 — 건너뛰기 방식: 1을 아무 칸에나 놓고 '오른쪽 두 칸, 아래 한 칸'으로 건너뛰며 채운다.
    /// 판을 벗어나면 반대편으로 넘어가고, 갈 칸이 막혀 있으면 왼쪽으로 한 칸. 1이 어디에 있든 통한다.
    public static func knight(_ n: Int, startRow: Int, startCol: Int) -> [Int] {
        precondition(n == 5 || n == 7)
        var cells = [Int](repeating: 0, count: n * n)
        var r = startRow, c = startCol
        for v in 1...(n * n) {
            cells[r * n + c] = v
            let nr = (r + 1) % n, nc = (c + 2) % n
            if cells[nr * n + nc] != 0 {
                c = (c + n - 1) % n
            } else {
                r = nr
                c = nc
            }
        }
        return cells
    }

    /// 4로 나눠 2가 남는 차수(6) — LUX 방식: 절반 크기 홀수 마방진의 칸마다 2×2 블록을 L·U·X 모양으로 채운다.
    public static func lux(_ n: Int) -> [Int] {
        precondition(n % 4 == 2)
        let half = n / 2, m = (n - 2) / 4
        let base = siamese(half)
        // 위에서부터 L이 m+1줄, U가 1줄, X가 m-1줄. 그런 다음 가운데 U와 그 위의 L을 바꾼다.
        var letters = [[Character]](repeating: [Character](repeating: "L", count: half), count: half)
        for r in 0..<half {
            let letter: Character = r <= m ? "L" : (r == m + 1 ? "U" : "X")
            letters[r] = [Character](repeating: letter, count: half)
        }
        letters[m][half / 2] = "U"
        letters[m + 1][half / 2] = "L"
        // 블록 안에서 1·2·3·4번째 수가 놓이는 자리 (행, 열)
        let patterns: [Character: [(Int, Int)]] = [
            "L": [(0, 1), (1, 0), (1, 1), (0, 0)],
            "U": [(0, 0), (1, 0), (1, 1), (0, 1)],
            "X": [(0, 0), (1, 1), (1, 0), (0, 1)],
        ]
        var cells = [Int](repeating: 0, count: n * n)
        for r in 0..<half {
            for c in 0..<half {
                let start = (base[r * half + c] - 1) * 4
                for (k, offset) in patterns[letters[r][c]]!.enumerated() {
                    cells[(2 * r + offset.0) * n + (2 * c + offset.1)] = start + k + 1
                }
            }
        }
        return cells
    }

    /// 소수 차(5, 7) — 범대각 마방진. 서로 직교하는 두 라틴 방진을 겹친다.
    /// 꺾인 대각선까지 모두 합이 같아서, 판을 밀어 옮겨도 마방진이다(1이 어느 칸에나 올 수 있다).
    public static func pandiagonal<R: RandomNumberGenerator>(_ n: Int, using rng: inout R) -> [Int] {
        precondition(n == 5 || n == 7)
        func ok(_ x: Int, _ y: Int) -> Bool { (x + y) % n != 0 && (x - y + n) % n != 0 }
        var a = 1, b = 2, c = 2, d = 1
        repeat {
            a = Int.random(in: 1..<n, using: &rng)
            b = Int.random(in: 1..<n, using: &rng)
            c = Int.random(in: 1..<n, using: &rng)
            d = Int.random(in: 1..<n, using: &rng)
        } while !ok(a, b) || !ok(c, d) || (a * d - b * c) % n == 0
        let high = Array(0..<n).shuffled(using: &rng)
        let low = Array(0..<n).shuffled(using: &rng)
        var cells = [Int](repeating: 0, count: n * n)
        for i in 0..<n {
            for j in 0..<n {
                cells[i * n + j] = n * high[(a * i + b * j) % n] + low[(c * i + d * j) % n] + 1
            }
        }
        return cells
    }

    /// 무작위 마방진 하나
    public static func random<R: RandomNumberGenerator>(_ n: Int, using rng: inout R) -> [Int] {
        precondition(Magic.sizes.contains(n))
        var cells: [Int]
        switch n {
        case 3:
            cells = siamese(3)
        case 4:
            // 880가지(×8)가 모두 나올 수 있도록 무작위 탐색으로 채운다
            cells = Solver.randomSolution(n: 4, givens: [Int](repeating: 0, count: 16), using: &rng)!
        case 6:
            cells = lux(6)
            if Bool.random(using: &rng) { cells = cells.map { n * n + 1 - $0 } }
        default:
            cells = Bool.random(using: &rng) ? siamese(n) : pandiagonal(n, using: &rng)
        }
        if n != 4 { cells = pairShuffled(cells, n: n, using: &rng) }
        return transformed(cells, n: n, symmetry: Int.random(in: 0..<8, using: &rng))
    }

    /// 정사각형의 여덟 가지 대칭(회전·뒤집기) 중 하나
    public static func transformed(_ cells: [Int], n: Int, symmetry: Int) -> [Int] {
        var out = [Int](repeating: 0, count: n * n)
        for r in 0..<n {
            for c in 0..<n {
                var (sr, sc) = (r, c)
                if symmetry & 1 != 0 { sc = n - 1 - sc }
                if symmetry & 2 != 0 { sr = n - 1 - sr }
                if symmetry & 4 != 0 { (sr, sc) = (sc, sr) }
                out[r * n + c] = cells[sr * n + sc]
            }
        }
        return out
    }

    /// 가운데를 기준으로 짝을 이루는 행·열(i와 n-1-i)을 짝째로 섞는다.
    /// 행과 열에 같은 순열을 쓰면 행·열·두 대각선의 구성원이 그대로라 마방진이 유지된다.
    static func pairShuffled<R: RandomNumberGenerator>(_ cells: [Int], n: Int, using rng: inout R) -> [Int] {
        let pairs = n / 2
        var sigma = Array(0..<n)
        let order = Array(0..<pairs).shuffled(using: &rng)
        for i in 0..<pairs {
            let flip = Bool.random(using: &rng)
            let from = order[i]
            sigma[i] = flip ? n - 1 - from : from
            sigma[n - 1 - i] = flip ? from : n - 1 - from
        }
        var out = [Int](repeating: 0, count: n * n)
        for r in 0..<n {
            for c in 0..<n {
                out[r * n + c] = cells[sigma[r] * n + sigma[c]]
            }
        }
        return out
    }
}
