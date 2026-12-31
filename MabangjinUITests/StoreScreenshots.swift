import XCTest

/// App Store 제출용 스크린샷. 퍼즐은 시드로 정해져 있어 매번 같은 화면이 나온다.
/// store-screenshots 워크플로가 6.9" 시뮬레이터에서 이 클래스만 실행한다.
/// 언어는 TEST_RUNNER_STORE_LANG(ko/en)으로 고른다.
final class StoreScreenshots: XCTestCase {

    private var app: XCUIApplication!
    /// ko, en, ja, zh-Hant, es, de
    private let storeLanguage = ProcessInfo.processInfo.environment["STORE_LANG"] ?? "ko"
    private static let locales = ["ko": "ko_KR", "en": "en_US", "ja": "ja_JP", "zh-Hant": "zh_TW", "es": "es_ES", "de": "de_DE"]

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        let language = ["-AppleLanguages", "(\(storeLanguage))", "-AppleLocale", Self.locales[storeLanguage] ?? "ko_KR"]
        // 지도는 13단계까지 깬 모습으로 찍는다
        app.launchArguments = language + ["-uiTestReset"] + (name.contains("test1_Map") ? ["-uiTestLevels", "13"] : []) + (name.contains("test7_Versus") ? ["-uiTestVersus"] : [])
        app.launch()
    }

    private func shot(_ name: String) {
        sleep(1) // 화면 전환이 끝난 뒤 찍는다
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tap(_ id: String, times: Int = 1) {
        if app.reveal(id) { return }
        let target = app.buttons[id]
        XCTAssertTrue(target.waitForExistence(timeout: 30), "버튼 없음: \(id)")
        for _ in 0..<times { target.tap() }
    }

    private func start(size: Int, difficulty: Int? = nil, menu: String) {
        tap("size-\(size)")
        if let difficulty { tap("difficulty-\(difficulty)") }
        tap(menu)
        XCTAssertTrue(app.buttons["cell-0"].waitForExistence(timeout: 30))
    }

    private func board(_ n: Int) -> [Int] {
        (0..<(n * n)).map { Int(app.buttons["cell-\($0)"].label) ?? -1 }
    }

    func test1_Map() {
        XCTAssertTrue(app.buttons["play-current"].waitForExistence(timeout: 10))
        sleep(3) // 지도가 지금 단계로 옮겨 간 뒤 찍는다
        shot("1 지도")
    }

    func test2_Puzzle() {
        start(size: 5, difficulty: 1, menu: "menu-stage")
        tap("hint", times: 4)
        // 타일 하나를 골라 둔 모습
        let cells = board(5)
        let tile = (1...25).first { !cells.contains($0) }!
        tap("tile-\(tile)")
        shot("2 퍼즐")
    }

    func test3_Hard() {
        start(size: 7, difficulty: 2, menu: "menu-stage")
        tap("hint", times: 3)
        shot("3 7x7 어려움")
    }

    func test4_Solved() {
        start(size: 4, difficulty: 0, menu: "menu-stage")
        for _ in 0..<16 where !app.staticTexts["result"].exists { tap("hint") }
        XCTAssertTrue(app.staticTexts["result"].waitForExistence(timeout: 5))
        shot("4 완성")
    }

    func test5_Puzzles() {
        app.reveal("menu-stage")
        XCTAssertTrue(app.buttons["menu-stage"].waitForExistence(timeout: 5))
        tap("size-5")
        tap("difficulty-1")
        shot("5 퍼즐 메뉴")
    }

    func test6_Trial() {
        tap("menu-trial")
        XCTAssertTrue(app.buttons["cell-0"].waitForExistence(timeout: 30))
        // 건너뛰기 방식으로 앞의 몇 수를 놓은 모습
        let n = 7
        let cells = board(n)
        var r = cells.firstIndex(of: 1)! / n, c = cells.firstIndex(of: 1)! % n
        for value in 2...10 {
            if (value - 1) % n == 0 {
                c = (c + n - 1) % n
            } else {
                r = (r + 1) % n
                c = (c + 2) % n
            }
            tap("tile-\(value)")
            tap("cell-\(r * n + c)")
        }
        shot("6 최종 시험")
    }

    func test7_Versus() {
        app.selectTab(2)
        XCTAssertTrue(app.descendants(matching: .any)["versus-tier"].firstMatch.waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["versus-find"].waitForExistence(timeout: 10))
        sleep(2)
        shot("7 대전")
    }
}
