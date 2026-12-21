import SwiftUI

@main
struct MabangjinApp: App {
    init() {
        // UI 테스트는 매번 기록이 없는 상태에서 시작한다
        if ProcessInfo.processInfo.arguments.contains("-uiTestReset"), let id = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: id)
        }
        // 스크린샷용: -uiTestLevels N 이면 N단계까지 깬 것으로 채운다
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-uiTestLevels"), i + 1 < args.count, let cleared = Int(args[i + 1]) {
            for level in 1...max(1, cleared) {
                UserDefaults.standard.set([3, 3, 2, 3, 1, 3, 2][level % 7], forKey: "levels.stars.\(level)")
            }
            UserDefaults.standard.set(cleared, forKey: "levels.cleared")
        }
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .preferredColorScheme(.dark)
        }
    }
}
