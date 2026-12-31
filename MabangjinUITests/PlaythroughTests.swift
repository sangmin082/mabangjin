import XCTest

/// 시뮬레이터에서 실제로 앱을 눌러 보며 주요 흐름을 확인하고 스크린샷을 남긴다.
/// 스크린샷은 xcresult 첨부로 저장되어 ui-tests 워크플로가 아티팩트로 올린다.
final class PlaythroughTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR", "-uiTestReset"]
        // 진행된 지도는 처음부터 진행을 넣고 띄운다 (다시 띄우면 화면 캡처가 멈춘 그림을 찍는다)
        if name.contains("testLevelMapProgress") { app.launchArguments += ["-uiTestLevels", "13"] }
        app.launch()
    }

    // MARK: - 도우미

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tap(_ id: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        if app.reveal(id) { return }
        let target = app.buttons[id]
        XCTAssertTrue(target.waitForExistence(timeout: timeout), "버튼 없음: \(id)", file: file, line: line)
        target.tap()
    }

    /// 판이 뜰 때까지 기다렸다가 칸의 값을 읽는다 (0은 빈칸)
    private func readBoard(_ n: Int, file: StaticString = #filePath, line: UInt = #line) -> [Int] {
        XCTAssertTrue(app.buttons["cell-0"].waitForExistence(timeout: 30), "판이 뜨지 않음", file: file, line: line)
        return (0..<(n * n)).map { Int(app.buttons["cell-\($0)"].label) ?? -1 }
    }

    private func place(_ value: Int, at cell: Int) {
        tap("tile-\(value)")
        tap("cell-\(cell)")
    }

    private func start(size: Int, difficulty: Int? = nil, menu: String) {
        tap("size-\(size)")
        if let difficulty { tap("difficulty-\(difficulty)") }
        tap(menu)
    }

    /// 3×3 마방진 여덟 가지
    private var threeByThree: [[Int]] {
        let base = [2, 7, 6, 9, 5, 1, 4, 3, 8]
        var all: [[Int]] = []
        for symmetry in 0..<8 {
            var square = [Int](repeating: 0, count: 9)
            for r in 0..<3 {
                for c in 0..<3 {
                    var (sr, sc) = (r, c)
                    if symmetry & 1 != 0 { sc = 2 - sc }
                    if symmetry & 2 != 0 { sr = 2 - sr }
                    if symmetry & 4 != 0 { (sr, sc) = (sc, sr) }
                    square[r * 3 + c] = base[sr * 3 + sc]
                }
            }
            all.append(square)
        }
        return all
    }

    // MARK: - 시나리오

    func testHomeAndRules() {
        XCTAssertTrue(app.buttons["play-current"].waitForExistence(timeout: 5), "스테이지 지도가 첫 화면이 아님")
        app.selectTab(1)
        XCTAssertTrue(app.staticTexts["마방진"].waitForExistence(timeout: 5))
        shot("01-home")
        app.selectTab(3)
        XCTAssertTrue(element("more-stats").waitForExistence(timeout: 5))
        shot("01b-more")
        tap("menu-rules")
        XCTAssertTrue(app.staticTexts["타일 놓기"].waitForExistence(timeout: 5))
        shot("02-rules")
        app.swipeUp()
        shot("03-methods")
    }

    /// 3×3 퍼즐을 직접 풀고 다음 퍼즐로 넘어간다
    func testSolveThreeByThree() {
        start(size: 3, difficulty: 0, menu: "menu-stage")
        let board = readBoard(3)
        XCTAssertTrue(element("title").label.contains("#1"), element("title").label)
        guard let answer = threeByThree.first(where: { square in
            zip(board, square).allSatisfy { $0 == 0 || $0 == $1 }
        }) else {
            return XCTFail("주어진 수가 3×3 마방진과 맞지 않음: \(board)")
        }
        let blanks = board.indices.filter { board[$0] == 0 }
        XCTAssertFalse(blanks.isEmpty)
        // 틀린 타일을 놓았다가 되돌린다
        let wrong = (1...9).first { !board.contains($0) && $0 != answer[blanks[0]] }!
        place(wrong, at: blanks[0])
        XCTAssertEqual(app.buttons["cell-\(blanks[0])"].label, "\(wrong)")
        shot("04-3x3-wrong-tile")
        tap("undo")
        XCTAssertEqual(app.buttons["cell-\(blanks[0])"].label, "0")
        // 칸을 먼저 누르고 타일을 눌러도 놓인다
        tap("cell-\(blanks[0])")
        tap("tile-\(answer[blanks[0]])")
        XCTAssertEqual(app.buttons["cell-\(blanks[0])"].label, "\(answer[blanks[0]])")
        for cell in blanks.dropFirst() { place(answer[cell], at: cell) }
        XCTAssertTrue(element("result").waitForExistence(timeout: 5), "완성되지 않음")
        shot("05-3x3-solved")
        tap("next")
        _ = readBoard(3)
        XCTAssertTrue(element("title").label.contains("#2"), element("title").label)
        tap("back")
        XCTAssertTrue(element("record").waitForExistence(timeout: 5))
        XCTAssertTrue(element("record").label.contains("1"), element("record").label)
    }

    /// 6×6 어려움: 힌트만 눌러서 끝까지 간다
    func testHintsFinishHardPuzzle() {
        start(size: 6, difficulty: 2, menu: "menu-stage")
        let board = readBoard(6)
        let blanks = board.filter { $0 == 0 }.count
        XCTAssertGreaterThan(blanks, 12, "어려움인데 빈칸이 \(blanks)개")
        shot("06-6x6-hard")
        // 아무 타일이나 놓으면 대개 틀린 자리 — 힌트가 먼저 그것을 치운다
        let firstBlank = board.firstIndex(of: 0)!
        let tile = (1...36).first { !board.contains($0) }!
        place(tile, at: firstBlank)
        for step in 0...(blanks + 1) {
            if element("result").exists { break }
            tap("hint")
            if step == 3 { shot("07-6x6-hints") }
        }
        XCTAssertTrue(element("result").waitForExistence(timeout: 5), "힌트로 끝나지 않음")
        shot("08-6x6-solved")
        tap("home")
        XCTAssertTrue(app.staticTexts["마방진"].waitForExistence(timeout: 5))
    }

    /// 5×5 자유 작성: 규칙 화면의 건너뛰기 방식으로 채우면, 앱이 기억한 판과 달라도 통과한다
    func testFreeBuildWithKnightMethod() {
        start(size: 5, menu: "menu-free")
        let n = 5
        let board = readBoard(n)
        XCTAssertEqual(board.filter { $0 != 0 }, [1])
        var cells = [Int](repeating: 0, count: n * n)
        var r = board.firstIndex(of: 1)! / n, c = board.firstIndex(of: 1)! % n
        for v in 1...(n * n) {
            cells[r * n + c] = v
            let nr = (r + 1) % n, nc = (c + 2) % n
            if cells[nr * n + nc] != 0 {
                c = (c + n - 1) % n
            } else {
                r = nr
                c = nc
            }
        }
        for (cell, value) in cells.enumerated() where value != 1 {
            place(value, at: cell)
            if value == 12 { shot("09-5x5-free") }
        }
        XCTAssertTrue(element("result").waitForExistence(timeout: 5), "자유 작성이 통과되지 않음")
        shot("10-5x5-free-solved")
    }

    /// 최종 시험: 줄어드는 시간, 나갔다 와도 이어진다
    func testTrialKeepsRunning() {
        tap("menu-trial")
        let board = readBoard(7)
        XCTAssertEqual(board.filter { $0 != 0 }, [1])
        XCTAssertTrue(element("time").label.hasPrefix("59:") || element("time").label == "60:00", element("time").label)
        let blanks = board.indices.filter { board[$0] == 0 }
        let blank = blanks[0]
        place(20, at: blank)
        place(49, at: blanks[1])
        XCTAssertEqual(app.buttons["cell-\(blank)"].label, "20")
        XCTAssertFalse(app.buttons["hint"].exists)
        shot("11-trial")
        tap("back")
        tap("menu-trial")
        let again = readBoard(7)
        XCTAssertEqual(again[blank], 20, "나갔다 오니 판이 바뀜")
        XCTAssertEqual(again.firstIndex(of: 1), board.firstIndex(of: 1))
        XCTAssertTrue(element("time").label.hasPrefix("59:"), element("time").label)
    }

    /// 7×7 퍼즐과 오늘의 퍼즐 화면
    func testLargeBoards() {
        start(size: 7, difficulty: 1, menu: "menu-stage")
        _ = readBoard(7)
        shot("12-7x7-normal")
        tap("back")
        tap("menu-daily")
        _ = readBoard(6)
        shot("13-daily")
    }

    /// 오늘의 퍼즐을 힌트로 끝내면 결과 공유 버튼이 나온다
    func testDailyShare() {
        tap("menu-daily")
        let board = readBoard(6)
        for _ in 0...(board.filter { $0 == 0 }.count + 1) {
            if element("result").exists { break }
            tap("hint")
        }
        XCTAssertTrue(element("result").waitForExistence(timeout: 5), "힌트로 끝나지 않음")
        XCTAssertTrue(element("share-result").waitForExistence(timeout: 5), "공유 버튼 없음")
        shot("26-daily-share")
        let share = app.buttons.matching(identifier: "share-result").firstMatch
        share.tap()
        // 공유 시트는 다른 프로세스라 앱 요소로 찾지 못할 수 있어, 화면만 남긴다
        sleep(3)
        shot("27-share-sheet")
    }

    /// 주간 챌린지: 첫 판(4×4)을 힌트로 끝내면 다음 판으로 넘어가고, 카드에 1/5가 남는다
    func testWeeklyChallenge() {
        tap("menu-weekly")
        let board = readBoard(4)
        XCTAssertTrue(element("title").label.contains("1/5"), element("title").label)
        let blanks = board.filter { $0 == 0 }.count
        for _ in 0...(blanks + 1) {
            if element("result").exists { break }
            tap("hint")
        }
        XCTAssertTrue(element("result").waitForExistence(timeout: 5), "힌트로 끝나지 않음")
        shot("24-weekly-solved")
        tap("next")
        _ = readBoard(5)
        XCTAssertTrue(element("title").label.contains("2/5"), element("title").label)
        tap("back")
        XCTAssertTrue(app.buttons["menu-weekly"].waitForExistence(timeout: 5))
        shot("25-weekly-card")
    }

    /// 스테이지: 1단계를 일부러 틀려 하트를 잃고, 다시 도전해 별을 받은 뒤 2단계로
    func testStagesHeartsAndStars() {
        tap("menu-levels")
        XCTAssertTrue(element("hearts").waitForExistence(timeout: 5))
        XCTAssertTrue(element("hearts").label.contains("5"), element("hearts").label)
        shot("14-level-map")
        tap("level-1")
        var board = readBoard(3)
        XCTAssertTrue(element("title").label.contains("1"), element("title").label)
        guard let answer = threeByThree.first(where: { square in
            zip(board, square).allSatisfy { $0 == 0 || $0 == $1 }
        }) else {
            return XCTFail("주어진 수가 3×3 마방진과 맞지 않음: \(board)")
        }
        let blanks = board.indices.filter { board[$0] == 0 }
        XCTAssertGreaterThan(blanks.count, 1)
        // 빈칸의 수를 한 칸씩 밀어 놓으면 다 채워도 틀린 판이 된다
        for (k, cell) in blanks.enumerated() {
            place(answer[blanks[(k + 1) % blanks.count]], at: cell)
        }
        XCTAssertTrue(element("result").waitForExistence(timeout: 5), "실패 카드가 뜨지 않음")
        XCTAssertEqual(element("result").label, "합이 맞지 않습니다")
        shot("15-level-failed")
        tap("next")
        board = readBoard(3)
        XCTAssertEqual(board.filter { $0 == 0 }.count, blanks.count, "다시 도전했는데 판이 그대로가 아님")
        for cell in blanks { place(answer[cell], at: cell) }
        XCTAssertTrue(element("result").waitForExistence(timeout: 5), "완성되지 않음")
        XCTAssertTrue(element("stars").exists)
        shot("16-level-clear")
        tap("next")
        _ = readBoard(Levels2.size)
        XCTAssertTrue(element("title").label.contains("2"), element("title").label)
        tap("back")
        XCTAssertTrue(element("hearts").waitForExistence(timeout: 5))
        XCTAssertTrue(element("hearts").label.contains("4"), element("hearts").label)
        XCTAssertTrue(app.buttons["level-2"].isEnabled)
    }

    /// 진행된 스테이지 지도 (스크린샷용)
    func testLevelMapProgress() {
        tap("menu-levels")
        XCTAssertTrue(app.buttons["play-current"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["play-current"].label.contains("14"), app.buttons["play-current"].label)
        sleep(3)
        shot("18-level-map-progress")
        app.swipeDown()
        shot("19-level-map-ahead")
    }

    /// 1:1 대전 대기 화면이 뜬다 (시뮬레이터에서는 실제 매칭을 하지 않는다)
    func testVersusLobby() {
        tap("menu-versus")
        XCTAssertTrue(element("versus-record").waitForExistence(timeout: 5))
        shot("17-versus")
    }
}

/// 스테이지 2는 1과 같은 3×3
private enum Levels2 {
    static let size = 3
}
