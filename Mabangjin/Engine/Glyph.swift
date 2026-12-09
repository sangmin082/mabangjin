import Foundation

/// 고대 문자: 기호 일곱 개(1~7)로 1~49를 적는다.
/// 일의 자리는 1~7, 그 앞자리는 7이 몇 번 들었는지(없으면 생략). 예) 7 = [7], 8 = [1, 1], 49 = [6, 7]
public enum Glyph {
    public static let base = 7

    /// 높은 자리부터의 기호 번호(각각 1...7)
    public static func digits(_ value: Int) -> [Int] {
        precondition(value >= 1 && value <= base * base)
        let low = (value - 1) % base + 1
        let high = (value - 1) / base
        return high == 0 ? [low] : [high, low]
    }

    public static func value(_ digits: [Int]) -> Int {
        digits.reduce(0) { $0 * base + $1 }
    }
}
