import Foundation

/// 스테이지: 1번부터 차례로 깨는 한 줄 지도. 3×3 쉬움에서 시작해 크기와 난이도가 점점 올라간다.
enum Levels {
    static let count = 300

    /// 구간별 크기와 난이도. `upTo`번 스테이지까지 이 설정을 쓴다.
    private static let segments: [(upTo: Int, n: Int, difficulty: Difficulty)] = [
        (10, 3, .easy),
        (25, 4, .easy),
        (40, 4, .normal),
        (60, 5, .easy),
        (80, 5, .normal),
        (95, 4, .hard),
        (120, 6, .easy),
        (145, 5, .hard),
        (175, 6, .normal),
        (200, 7, .easy),
        (230, 6, .hard),
        (260, 7, .normal),
        (300, 7, .hard),
    ]

    struct Spec: Equatable {
        let level: Int
        let n: Int
        let difficulty: Difficulty
        /// 제한 시간(초). 넘기면 실패
        let timeLimit: Int
        /// 이 시간 안에 풀면 별 하나 더
        var parSeconds: Int { timeLimit / 3 }
    }

    static func spec(_ level: Int) -> Spec {
        let clamped = min(max(level, 1), count)
        let segment = segments.first { clamped <= $0.upTo } ?? segments[segments.count - 1]
        let base = [3: 120, 4: 240, 5: 420, 6: 600, 7: 900][segment.n] ?? 600
        let factor: Double = switch segment.difficulty {
        case .easy: 1
        case .normal: 1.25
        case .hard: 1.5
        }
        return Spec(level: clamped, n: segment.n, difficulty: segment.difficulty,
                    timeLimit: Int((Double(base) * factor).rounded()))
    }

    /// 몇 번째 구간(지역)인가 (0부터)
    static func segment(_ level: Int) -> Int {
        let clamped = min(max(level, 1), count)
        return segments.firstIndex { clamped <= $0.upTo } ?? segments.count - 1
    }

    /// 구간의 첫 단계와 마지막 단계
    static func range(ofSegment index: Int) -> ClosedRange<Int> {
        let first = index == 0 ? 1 : segments[index - 1].upTo + 1
        return first...segments[index].upTo
    }

    static var segmentCount: Int { segments.count }

    /// 새 크기·난이도가 시작되는 스테이지인가 (지도에 구간 이름을 붙인다)
    static func startsSegment(_ level: Int) -> Bool {
        level == 1 || segments.contains { $0.upTo + 1 == level }
    }

    // MARK: 진행

    private static var defaults: UserDefaults { .standard }

    /// 지금 도전할 수 있는 가장 높은 스테이지
    static var unlocked: Int {
        min(count, max(1, defaults.integer(forKey: "levels.cleared") + 1))
    }

    static var cleared: Int { defaults.integer(forKey: "levels.cleared") }

    static func stars(_ level: Int) -> Int {
        defaults.integer(forKey: "levels.stars.\(level)")
    }

    static var totalStars: Int {
        (1...max(1, cleared)).reduce(0) { $0 + stars($1) }
    }

    /// 깬 결과를 남기고 받은 별 수를 돌려준다. 별은 더 많이 받았을 때만 고친다.
    @discardableResult
    static func record(level: Int, seconds: Int, hints: Int) -> Int {
        let spec = spec(level)
        let earned = 1 + (hints == 0 ? 1 : 0) + (seconds <= spec.parSeconds ? 1 : 0)
        if earned > stars(level) {
            defaults.set(earned, forKey: "levels.stars.\(level)")
        }
        if level > cleared {
            defaults.set(level, forKey: "levels.cleared")
        }
        return earned
    }
}
