import Foundation

/// 마방진의 기본 성질: 마법상수, 줄(행·열·대각선), 완성 판정.
/// 판은 길이 n×n의 배열이고 칸 번호는 행 × n + 열이다. 0은 빈칸.
public enum Magic {
    /// 이 앱이 다루는 크기
    public static let sizes = 3...7

    /// 마법상수: 1...n²을 쓰는 n차 마방진에서 한 줄의 합
    public static func constant(_ n: Int) -> Int { n * (n * n + 1) / 2 }

    /// 모든 줄의 칸 번호. 순서는 행 0..<n, 열 n..<2n, 대각선 ↘ (2n), 대각선 ↙ (2n+1)
    public static func lines(_ n: Int) -> [[Int]] {
        var result: [[Int]] = []
        for r in 0..<n { result.append((0..<n).map { r * n + $0 }) }
        for c in 0..<n { result.append((0..<n).map { $0 * n + c }) }
        result.append((0..<n).map { $0 * n + $0 })
        result.append((0..<n).map { $0 * n + (n - 1 - $0) })
        return result
    }

    /// 1...n²을 한 번씩 쓰고 모든 줄의 합이 마법상수인가
    public static func isMagic(_ cells: [Int], n: Int) -> Bool {
        guard cells.count == n * n, cells.sorted() == Array(1...(n * n)) else { return false }
        let target = constant(n)
        return lines(n).allSatisfy { line in line.reduce(0) { $0 + cells[$1] } == target }
    }
}

/// 시드로 재현되는 난수(SplitMix64). 같은 시드는 어느 기기에서나 같은 퍼즐을 만든다.
public struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) { state = seed }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 여러 값을 섞어 시드 하나로 만든다
    public static func seed(_ parts: Int...) -> UInt64 {
        var rng = SeededRandom(seed: 0x6D61_6269_6E67)
        var acc: UInt64 = 0
        for part in parts {
            rng.state ^= UInt64(bitPattern: Int64(part))
            acc = rng.next()
        }
        return acc
    }
}
