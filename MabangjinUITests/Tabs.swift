import XCTest

/// 홈은 맨 아래 탭 네 개로 나뉜다: 0 스테이지, 1 퍼즐, 2 대전, 3 더보기.
/// 탭 이름은 언어마다 다르므로 순서로 고른다.
extension XCUIApplication {
    func selectTab(_ index: Int) {
        let button = tabBars.buttons.element(boundBy: index)
        if button.waitForExistence(timeout: 10) { button.tap() }
    }

    /// 버튼이 다른 탭에 있으면 그 탭으로 옮긴다.
    /// 예전 홈 메뉴였던 스테이지와 대전은 탭 자체이므로 탭만 고르고 true를 돌려준다.
    @discardableResult
    func reveal(_ id: String) -> Bool {
        switch id {
        case "menu-levels": selectTab(0); return true
        case "menu-versus": selectTab(2); return true
        default: break
        }
        let tab: Int
        if ["menu-daily", "menu-stage", "menu-free", "menu-trial", "record"].contains(id)
            || id.hasPrefix("size-") || id.hasPrefix("difficulty-") {
            tab = 1
        } else if ["menu-rules", "remove-ads", "restore"].contains(id) {
            tab = 3
        } else {
            return false
        }
        // 탭을 누른 순간 스크롤이 아직 멈추지 않았으면 탭이 안 바뀔 때가 있어 한 번 더 누른다
        for _ in 0..<2 {
            if buttons[id].exists || descendants(matching: .any)[id].exists { break }
            selectTab(tab)
            if buttons[id].waitForExistence(timeout: 3) || descendants(matching: .any)[id].exists { break }
        }
        return false
    }
}
