import Foundation
import UserNotifications

/// 기기 안에서만 울리는 알림: 하트가 가득 찼을 때, 오늘의 퍼즐, 한동안 안 왔을 때.
/// 서버가 없고, 앱이 뒤로 갈 때마다 지금 상태에 맞춰 다시 잡는다.
@MainActor
enum Reminders {
    private static let enabledKey = "reminders.enabled"
    private static let askedKey = "reminders.asked"

    /// 사용자가 앱 안에서 알림을 끄지 않았는가 (iOS 권한과는 따로)
    static var enabled: Bool {
        get { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: enabledKey)
            if newValue { requestPermission() } else { cancelAll() }
        }
    }

    private static var isUITest: Bool { ProcessInfo.processInfo.arguments.contains("-uiTestReset") }

    /// 처음 무언가를 해낸 뒤에 한 번만 권한을 묻는다 (앱을 켜자마자 묻지 않는다)
    static func askOnceAfterSuccess() {
        guard !isUITest, enabled, !UserDefaults.standard.bool(forKey: askedKey) else { return }
        UserDefaults.standard.set(true, forKey: askedKey)
        requestPermission()
    }

    static func requestPermission() {
        guard !isUITest else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            if granted { Task { @MainActor in reschedule() } }
        }
    }

    private static func cancelAll() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    /// 지금 상태로 알림을 다시 잡는다. 앱이 뒤로 갈 때 부른다.
    static func reschedule() {
        guard !isUITest else { return }
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard enabled else { return }

        let hearts = Hearts.shared
        hearts.refresh()
        let now = Date()
        var requests: [UNNotificationRequest] = []

        // 1) 하트가 가득 차는 때
        if !hearts.unlimited, hearts.count < Hearts.maximum, let next = hearts.nextRefill {
            let full = next.addingTimeInterval(TimeInterval(Hearts.maximum - hearts.count - 1) * Hearts.refillSeconds)
            requests.append(request("hearts", at: full,
                                    title: String(localized: "하트가 가득 찼어요"),
                                    body: String(localized: "\(Levels.unlocked)단계가 기다리고 있어요")))
        }

        // 2) 오늘의 퍼즐: 저녁 7시. 오늘 이미 풀었으면 내일부터
        let calendar = Calendar.current
        let solvedToday = Stats.lastDaily == Stats.dayNumber(now)
        for offset in 0..<3 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: now),
                  let evening = calendar.date(bySettingHour: 19, minute: 0, second: 0, of: day),
                  evening > now, !(offset == 0 && solvedToday) else { continue }
            let streak = Stats.streak
            let body = streak > 0 && offset <= 1
                ? String(localized: "연속 \(streak)일 기록을 이어 가세요")
                : String(localized: "새로운 6×6 퍼즐이 열렸어요")
            requests.append(request("daily.\(offset)", at: evening,
                                    title: String(localized: "오늘의 퍼즐"), body: body))
        }

        // 3) 사흘 동안 안 왔을 때
        if let later = calendar.date(byAdding: .day, value: 3, to: now),
           let noon = calendar.date(bySettingHour: 12, minute: 30, second: 0, of: later) {
            requests.append(request("comeback", at: noon,
                                    title: String(localized: "마방진"),
                                    body: String(localized: "지도의 다음 길이 열려 있어요. \(Levels.unlocked)단계에 도전해 보세요")))
        }

        for item in requests { center.add(item) }
    }

    private static func request(_ id: String, at date: Date, title: String, body: String) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        return UNNotificationRequest(identifier: "mabangjin.\(id)", content: content, trigger: trigger)
    }
}

/// 별점 요청: 잘 풀리고 있을 때 몇 번만 묻는다. iOS가 실제로 띄울지는 스스로 정한다(1년에 3번까지).
@MainActor
enum ReviewPrompt {
    private static let askedKey = "review.askedLevels"
    /// 이 단계를 깼을 때 묻는다
    private static let milestones = [12, 40, 100]

    private static var isUITest: Bool { ProcessInfo.processInfo.arguments.contains("-uiTestReset") }

    /// 방금 깬 단계가 정한 자리이고, 별을 2개 이상 받았으면 true
    static func shouldAsk(level: Int, stars: Int) -> Bool {
        guard !isUITest, stars >= 2, milestones.contains(level) else { return false }
        var asked = UserDefaults.standard.array(forKey: askedKey) as? [Int] ?? []
        guard !asked.contains(level) else { return false }
        asked.append(level)
        UserDefaults.standard.set(asked, forKey: askedKey)
        return true
    }

    /// App Store의 리뷰 쓰기 화면
    static let writeReviewURL = URL(string: "https://apps.apple.com/app/id6845352781?action=write-review")!
}
