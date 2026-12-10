import Foundation

/// 기록 — UserDefaults에 저장
enum Stats {
    private static var defaults: UserDefaults { .standard }

    // MARK: 퍼즐 풀기 (크기·난이도별)

    private static func key(_ n: Int, _ difficulty: Difficulty, _ kind: String) -> String {
        "stats.stage.\(n).\(difficulty.rawValue).\(kind)"
    }

    static func solved(n: Int, difficulty: Difficulty) -> Int {
        defaults.integer(forKey: key(n, difficulty, "solved"))
    }

    /// 가장 빨리 푼 시간(초). 기록이 없으면 nil
    static func best(n: Int, difficulty: Difficulty) -> Int? {
        let value = defaults.integer(forKey: key(n, difficulty, "best"))
        return value > 0 ? value : nil
    }

    /// `index`번 퍼즐을 풀었다. 이미 푼 번호를 다시 풀어도 개수는 늘지 않는다.
    static func recordStage(n: Int, difficulty: Difficulty, index: Int, seconds: Int) {
        if index > solved(n: n, difficulty: difficulty) {
            defaults.set(index, forKey: key(n, difficulty, "solved"))
        }
        if seconds > 0, seconds < (best(n: n, difficulty: difficulty) ?? .max) {
            defaults.set(seconds, forKey: key(n, difficulty, "best"))
        }
    }

    // MARK: 오늘의 퍼즐

    /// 날짜를 20261209 같은 수로
    static func dayNumber(_ date: Date = Date()) -> Int {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return (parts.year ?? 0) * 10_000 + (parts.month ?? 0) * 100 + (parts.day ?? 0)
    }

    static var lastDaily: Int { defaults.integer(forKey: "stats.daily.last") }

    /// 오늘이나 어제까지 이어진 연속 일수
    static var streak: Int {
        let yesterday = dayNumber(Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date())
        let last = lastDaily
        return (last == dayNumber() || last == yesterday) ? defaults.integer(forKey: "stats.daily.streak") : 0
    }

    static func recordDaily(day: Int) {
        guard day == dayNumber(), lastDaily != day else { return }
        defaults.set(streak + 1, forKey: "stats.daily.streak")
        defaults.set(day, forKey: "stats.daily.last")
    }

    // MARK: 최종 시험

    static var trialPasses: Int { defaults.integer(forKey: "stats.trial.pass") }
    static var trialBest: Int? {
        let value = defaults.integer(forKey: "stats.trial.best")
        return value > 0 ? value : nil
    }

    static func recordTrial(seconds: Int) {
        defaults.set(trialPasses + 1, forKey: "stats.trial.pass")
        if seconds > 0, seconds < (trialBest ?? .max) {
            defaults.set(seconds, forKey: "stats.trial.best")
        }
    }
}

/// 힌트 개수 — 광고가 켜져 있을 때만 센다. 다 쓰면 광고를 보고 채운다.
enum HintBank {
    /// 처음에, 그리고 광고 한 번에 받는 힌트 수
    static let reward = 3
    private static let key = "hints.credits"

    static var credits: Int {
        get {
            let defaults = UserDefaults.standard
            return defaults.object(forKey: key) == nil ? reward : defaults.integer(forKey: key)
        }
        set { UserDefaults.standard.set(max(0, newValue), forKey: key) }
    }
}
