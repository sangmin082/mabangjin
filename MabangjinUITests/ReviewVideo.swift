import XCTest

/// 심사용 화면 녹화에 쓰는 둘러보기. review-video 워크플로가 시뮬레이터 화면을 녹화하는 동안 이것만 실행한다.
/// 사람이 따라 볼 수 있게 걸음마다 잠깐씩 쉰다. -uiTestAds라서 광고 SDK는 시작하지 않는다(광고 자리는 비어 있다).
final class ReviewVideo: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR", "-uiTestReset", "-uiTestAds"]
    }

    private func pause(_ seconds: Double = 1.2) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func tap(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        if app.reveal(id) { return }
        let target = app.buttons[id]
        XCTAssertTrue(target.waitForExistence(timeout: 30), "버튼 없음: \(id)", file: file, line: line)
        target.tap()
        pause(0.7)
    }

    private func board(_ n: Int) -> [Int] {
        XCTAssertTrue(app.buttons["cell-0"].waitForExistence(timeout: 30))
        return (0..<(n * n)).map { Int(app.buttons["cell-\($0)"].label) ?? -1 }
    }

    /// 힌트를 누른다. 다 썼으면 광고 확인 창에서 "광고 보기"를 고른다.
    private func hint() {
        tap("hint")
        let watch = app.buttons["광고 보기"]
        if watch.waitForExistence(timeout: 1) {
            pause(1.5)
            watch.tap()
            pause(1)
        }
    }

    func testWalkthrough() {
        app.launch()
        // 스테이지 탭: 지도와 하트
        XCTAssertTrue(app.buttons["play-current"].waitForExistence(timeout: 10))
        pause(3)
        // 1단계: 힌트로 끝까지 풀어 별을 받는다
        tap("play-current")
        _ = board(3)
        pause(1.5)
        for _ in 0..<12 where !app.staticTexts["result"].exists { hint() }
        XCTAssertTrue(app.staticTexts["result"].waitForExistence(timeout: 5))
        pause(3)
        // 다음 단계로 넘어간 뒤 지도로 돌아온다
        tap("next")
        _ = board(3)
        pause(1)
        tap("back")
        XCTAssertTrue(app.buttons["play-current"].waitForExistence(timeout: 10))
        pause(2)

        // 대전 탭: Game Center 매칭 화면
        app.reveal("menu-versus")
        pause(3)

        // 퍼즐 탭
        app.reveal("menu-stage")
        XCTAssertTrue(app.buttons["menu-stage"].waitForExistence(timeout: 10))
        pause(2)

        // 퍼즐 풀기 4×4 쉬움: 타일 놓기, 되돌리기, 힌트(다 쓰면 광고 확인), 완성
        tap("size-4")
        tap("difficulty-0")
        tap("menu-stage")
        let cells = board(4)
        pause(2)
        if let blank = cells.firstIndex(of: 0), let tile = (1...16).first(where: { !cells.contains($0) }) {
            tap("tile-\(tile)")
            tap("cell-\(blank)")
            pause()
            tap("undo")
            pause()
        }
        for _ in 0..<20 where !app.staticTexts["result"].exists { hint() }
        XCTAssertTrue(app.staticTexts["result"].waitForExistence(timeout: 5))
        pause(3)
        tap("home")
        pause(1.5)

        // 자유 작성 5×5: 건너뛰기 방식으로 몇 수
        tap("size-5")
        tap("menu-free")
        let n = 5
        let free = board(n)
        pause(1.5)
        var r = free.firstIndex(of: 1)! / n, c = free.firstIndex(of: 1)! % n
        for value in 2...7 {
            if (value - 1) % n == 0 {
                c = (c + n - 1) % n
            } else {
                r = (r + 1) % n
                c = (c + 2) % n
            }
            tap("tile-\(value)")
            tap("cell-\(r * n + c)")
        }
        pause(2)
        tap("back")
        pause(1.5)

        // 최종 시험: 7×7, 한 시간
        tap("menu-trial")
        _ = board(7)
        pause(3)
        tap("back")
        pause(1.5)

        // 더보기 탭: 기록, 규칙과 작성법
        tap("menu-rules")
        pause(2.5)
        app.swipeUp()
        pause(2.5)
        app.swipeUp()
        pause(2.5)
        let back = app.navigationBars.buttons.firstMatch
        if back.exists { back.tap() }
        // 광고 제거 구매와 구매 복원
        XCTAssertTrue(app.buttons["remove-ads"].waitForExistence(timeout: 10))
        app.swipeUp()
        pause(3)
    }
}
