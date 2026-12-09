import SwiftUI

@main
struct MabangjinApp: App {
    init() {
        // UI 테스트는 매번 기록이 없는 상태에서 시작한다
        if ProcessInfo.processInfo.arguments.contains("-uiTestReset"), let id = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: id)
        }
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .preferredColorScheme(.dark)
        }
    }
}
