import Foundation

/// 주간 챌린지: 매주 모두가 같은 퍼즐 5개를 풀고, 다섯 판의 합계 시간으로 순위를 겨룬다.
/// 주는 월요일에 바뀐다 (ISO 주). 힌트 한 번마다 30초를 더한다.
enum Weekly {
    static let count = 5
    static let hintPenalty = 30

    struct Spec {
        let n: Int
        let difficulty: Difficulty
    }

    /// 다섯 판: 점점 커지고 어려워진다
    static func spec(_ index: Int) -> Spec {
        [Spec(n: 4, difficulty: .normal), Spec(n: 5, difficulty: .normal), Spec(n: 5, difficulty: .hard),
         Spec(n: 6, difficulty: .normal), Spec(n: 6, difficulty: .hard)][min(max(index, 0), count - 1)]
    }

    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        return calendar
    }

    /// 이번 주를 202652 같은 수로
    static func week(_ date: Date = Date()) -> Int {
        let parts = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return (parts.yearForWeekOfYear ?? 0) * 100 + (parts.weekOfYear ?? 0)
    }

    /// 이번 주가 끝나는 때 (다음 월요일 0시)
    static func weekEnd(_ date: Date = Date()) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.end ?? date
    }

    private static var defaults: UserDefaults { .standard }
    private static func key(_ week: Int, _ index: Int) -> String { "weekly.\(week).\(index)" }

    /// 그 판의 기록(초, 힌트 벌점 포함). 안 풀었으면 nil
    static func seconds(week: Int, index: Int) -> Int? {
        let value = defaults.integer(forKey: key(week, index))
        return value > 0 ? value : nil
    }

    static func solvedCount(week: Int) -> Int {
        (0..<count).filter { seconds(week: week, index: $0) != nil }.count
    }

    /// 아직 안 푼 첫 판
    static func nextIndex(week: Int) -> Int? {
        (0..<count).first { seconds(week: week, index: $0) == nil }
    }

    /// 다섯 판을 모두 풀었으면 합계 시간
    static func total(week: Int) -> Int? {
        let all = (0..<count).compactMap { seconds(week: week, index: $0) }
        return all.count == count ? all.reduce(0, +) : nil
    }

    /// 다섯 판을 모두 끝낸 주의 수 (업적)
    static var completedWeeks: Int { defaults.integer(forKey: "weekly.completed") }

    static func record(week: Int, index: Int, seconds: Int) {
        // 처음 푼 기록만 남긴다 (다시 풀어 기록을 바꾸지 못하게)
        guard self.seconds(week: week, index: index) == nil else { return }
        defaults.set(max(1, seconds), forKey: key(week, index))
        if total(week: week) != nil {
            defaults.set(completedWeeks + 1, forKey: "weekly.completed")
        }
    }
}

extension Stats {
    static func recordWeekly(week: Int, index: Int, seconds: Int) {
        Weekly.record(week: week, index: index, seconds: seconds)
    }
}
