import Foundation
import SwiftUI

/// 하트(목숨). 스테이지에 실패하면 하나 줄고, 30분마다 하나씩 다시 찬다.
/// 광고를 보면 하나 받고, 광고 제거를 산 사용자는 줄지 않는다.
@MainActor
final class Hearts: ObservableObject {
    static let shared = Hearts()

    static let maximum = 5
    static let refillSeconds: TimeInterval = 30 * 60

    private static let countKey = "hearts.count"
    private static let stampKey = "hearts.stamp"

    /// 지금 가진 하트
    @Published private(set) var count: Int
    /// 다음 하트가 차는 때. 가득 차 있으면 nil
    @Published private(set) var nextRefill: Date?

    private var store: Store { .shared }

    private init() {
        let defaults = UserDefaults.standard
        count = defaults.object(forKey: Self.countKey) == nil ? Self.maximum : defaults.integer(forKey: Self.countKey)
        refresh()
    }

    /// 광고 제거를 샀으면 하트가 줄지 않는다
    var unlimited: Bool { store.adsRemoved }

    var canPlay: Bool { unlimited || count > 0 }

    /// 흐른 시간만큼 하트를 채운다. 화면이 보일 때마다 부른다.
    func refresh(now: Date = Date()) {
        let defaults = UserDefaults.standard
        if count >= Self.maximum {
            nextRefill = nil
            return
        }
        var stamp = defaults.object(forKey: Self.stampKey) as? Date ?? now
        let gained = Int(now.timeIntervalSince(stamp) / Self.refillSeconds)
        if gained > 0 {
            count = min(Self.maximum, count + gained)
            stamp = stamp.addingTimeInterval(TimeInterval(gained) * Self.refillSeconds)
        }
        if count >= Self.maximum {
            nextRefill = nil
            defaults.removeObject(forKey: Self.stampKey)
        } else {
            defaults.set(stamp, forKey: Self.stampKey)
            nextRefill = stamp.addingTimeInterval(Self.refillSeconds)
        }
        defaults.set(count, forKey: Self.countKey)
    }

    /// 스테이지 실패
    func lose() {
        guard !unlimited else { return }
        refresh()
        if count >= Self.maximum {
            // 가득 찬 상태에서 줄면 지금부터 회복 시간을 잰다
            UserDefaults.standard.set(Date(), forKey: Self.stampKey)
        }
        count = max(0, count - 1)
        UserDefaults.standard.set(count, forKey: Self.countKey)
        refresh()
    }

    /// 광고 보상
    func gain(_ amount: Int = 1) {
        refresh()
        count = min(Self.maximum, count + amount)
        UserDefaults.standard.set(count, forKey: Self.countKey)
        refresh()
    }
}
