import XCTest

/// 광고가 켜진 상태의 흐름: 광고 제거 버튼, 힌트 개수 제한.
/// -uiTestAds는 광고 SDK를 시작하지 않으므로 보상형 광고는 "준비 안 됨"으로 지나간다.
final class AdGateTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR", "-uiTestReset", "-uiTestAds"]
        app.launch()
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tap(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        if app.reveal(id) { return }
        let target = app.buttons[id]
        XCTAssertTrue(target.waitForExistence(timeout: 10), "버튼 없음: \(id)", file: file, line: line)
        target.tap()
    }

    func testHintsRunOutThenAd() {
        app.reveal("remove-ads")
        XCTAssertTrue(app.buttons["remove-ads"].waitForExistence(timeout: 5), "광고 제거 버튼 없음")
        XCTAssertTrue(app.buttons["restore"].exists, "구매 복원 버튼 없음")
        app.swipeUp()
        XCTAssertTrue(app.buttons["buy-hints"].waitForExistence(timeout: 5), "힌트 묶음 버튼 없음")
        shot("20-home-remove-ads")

        tap("size-6")
        tap("difficulty-2")
        tap("menu-stage")
        XCTAssertTrue(app.buttons["cell-0"].waitForExistence(timeout: 30), "판이 뜨지 않음")
        let hint = app.buttons["hint"]
        XCTAssertTrue(hint.label.contains("힌트 3"), hint.label)
        for _ in 0..<3 { hint.tap() }
        XCTAssertTrue(hint.label.contains("힌트 +3"), hint.label)
        shot("21-hints-used-up")

        // 다 쓴 뒤에는 광고를 볼지 묻는다
        hint.tap()
        let watch = app.buttons["광고 보기"]
        XCTAssertTrue(watch.waitForExistence(timeout: 5), "광고 확인 창이 뜨지 않음")
        shot("22-hint-ad-prompt")
        watch.tap()
        // 광고가 준비되지 않았으면 막지 않고 힌트를 준다: 3개를 받고 바로 1개를 쓴다
        let refilled = NSPredicate(format: "label CONTAINS %@", "힌트 2")
        expectation(for: refilled, evaluatedWith: hint)
        waitForExpectations(timeout: 5)
        shot("23-hints-refilled")
    }
}
