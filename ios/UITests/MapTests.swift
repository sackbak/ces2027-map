import XCTest

final class MapTests: XCTestCase {
    let app = XCUIApplication()
    func shot(_ n: String) {
        let d = ProcessInfo.processInfo.environment["OUT"] ?? "/tmp"
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: d + "/" + n + ".png"))
    }
    func skipVisit() {
        continueAfterFailure = true
        app.launchArguments = ["-who", "kang", "-readonly", "1", "-demo", "1", "-tab", "map", "-AppleLanguages", "(ko)"]
        app.launch()
        let one = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'seen.'")).firstMatch
        XCTAssertTrue(one.waitForExistence(timeout: 120), "리스트 없음")
        sleep(12)
        shot("v0-map"); one.tap(); shot("v1-check")
        XCTAssertTrue(app.buttons["undo"].waitForExistence(timeout: 30), "되돌리기 없음")
        XCTAssertEqual(one.value as? String, "체크됨")
        if app.buttons["undo"].exists { app.buttons["undo"].tap(); sleep(2); XCTAssertEqual(one.value as? String, "안 됨", "안 되돌아감") }
        app.buttons["선택"].tap(); sleep(2); app.buttons["전체 선택"].tap(); sleep(2); shot("v2-select")
        app.buttons["bulk.seen"].tap(); sleep(3); shot("v3-bulk")
        XCTAssertEqual(one.value as? String, "체크됨", "일괄 체크 안 됨")
        app.buttons["선택"].tap(); sleep(2); app.buttons["전체 선택"].tap(); sleep(1); app.buttons["bulk.unseen"].tap(); sleep(3)
        XCTAssertEqual(one.value as? String, "안 됨", "일괄 해제 안 됨")
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Alibaba'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["card.seen"].waitForExistence(timeout: 10), "카드에 체크 없음")
        app.buttons["card.seen"].tap(); sleep(8); shot("v4-card")
        app.buttons["hotels"].tap(); sleep(3); app.buttons.matching(NSPredicate(format: "label BEGINSWITH '윈·앙코르'")).firstMatch.tap(); sleep(4); shot("v5-wynn")
        app.tabBars.buttons["일정"].tap(); sleep(4); shot("v6-cal")
    }
    func testBulk() {
        continueAfterFailure = false
        app.launchArguments = ["-who", "yoon", "-readonly", "1", "-tab", "sum", "-AppleLanguages", "(ko)"]
        app.launch()
        XCTAssertTrue(app.buttons["home.s"].waitForExistence(timeout: 120), "메인 없음")
        sleep(10); app.buttons["home.s"].tap(); sleep(3); shot("z1-list")
        app.buttons["상"].firstMatch.tap(); sleep(2); app.buttons["all.add"].firstMatch.tap(); sleep(2); shot("z2-day")
        app.buttons["1/7 (목)"].firstMatch.tap(); sleep(3); shot("z3-added")
        app.buttons["선택"].firstMatch.tap(); sleep(2); app.buttons["selectall"].firstMatch.tap(); sleep(2); shot("z4-select")
        app.buttons["빼기"].firstMatch.tap(); sleep(3); shot("z5-removed")
        XCTAssertFalse(app.buttons["all.remove"].firstMatch.isEnabled, "안 빠짐")
        app.tabBars.buttons["일정"].tap(); sleep(3); app.buttons["팀"].firstMatch.tap(); sleep(3)
        app.buttons["team.map.kang"].firstMatch.tap(); sleep(5); shot("z6-teammap")
        app.buttons["mapback"].tap(); sleep(4); shot("z7-back")
        XCTAssertTrue(app.buttons["team.map.kang"].firstMatch.exists, "팀 보기로 안 돌아옴")
    }
    func skipBack() {
        continueAfterFailure = false
        app.launchArguments = ["-who", "yoon", "-readonly", "1", "-tab", "sum", "-AppleLanguages", "(ko)"]
        app.launch()
        XCTAssertTrue(app.buttons["home.s"].waitForExistence(timeout: 120), "메인 없음")
        sleep(12); app.buttons["home.s"].tap(); sleep(4)
        app.staticTexts["Amazon.com Services LLC"].firstMatch.tap(); sleep(4); shot("y1-detail")
        app.buttons["지도에서 보기"].firstMatch.tap()
        XCTAssertTrue(app.buttons["mapback"].waitForExistence(timeout: 20), "뒤로 없음"); sleep(5); shot("y2-map")
        app.buttons["mapback"].tap(); sleep(6); shot("y3-back")
        XCTAssertTrue(app.navigationBars["Amazon.com Services LLC"].exists, "상세로 안 돌아옴")
        app.navigationBars["Amazon.com Services LLC"].buttons["완료"].tap(); sleep(4); shot("y4-list")
        XCTAssertTrue(app.navigationBars["전략 리스트"].exists, "목록이 사라짐")
        app.tabBars.buttons["지도"].tap(); sleep(4)
        XCTAssertFalse(app.buttons["mapback"].exists, "그냥 지도로 가도 뒤로가 남음")
        app.tabBars.buttons["일정"].tap(); sleep(3); app.buttons["팀"].firstMatch.tap(); sleep(3); app.buttons["team.map.kang"].firstMatch.tap(); sleep(6); shot("y5-team")
        app.buttons["mapback"].tap(); sleep(4); shot("y6-teamback")
        XCTAssertTrue(app.buttons["team.map.kang"].firstMatch.exists, "팀 보기로 안 돌아옴")
    }
    func skipFill() {
        continueAfterFailure = false
        app.launchArguments = ["-who", "yoon", "-readonly", "1", "-tab", "sum", "-AppleLanguages", "(ko)"]
        app.launch()
        XCTAssertTrue(app.buttons["home.s"].waitForExistence(timeout: 120), "메인 없음")
        sleep(12); shot("x1-home"); app.buttons["home.s"].tap(); sleep(4); shot("x2-list")
        app.buttons["fill"].firstMatch.tap(); sleep(3); shot("x3-menu")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '상·중'")).firstMatch.tap(); sleep(5); shot("x4-added")
        app.tabBars.buttons["일정"].tap(); sleep(4); shot("x5-cal")
        app.tabBars.buttons["지도"].tap(); sleep(5); shot("x6-map")
        app.tabBars.buttons["요약"].tap(); sleep(4); shot("x7-home")
    }
    func skipTeam() {
        continueAfterFailure = false
        app.launchArguments = ["-who", "kang", "-readonly", "1", "-demo", "1", "-tab", "map", "-AppleLanguages", "(ko)"]
        app.launch()
        XCTAssertTrue(app.buttons["bld.웨스트"].waitForExistence(timeout: 120), "지도 없음")
        sleep(15); app.tabBars.buttons["일정"].tap(); sleep(5); shot("w0-cal")
        app.buttons["팀"].firstMatch.tap(); sleep(4); shot("w1-team")
        app.swipeUp(); sleep(2)
        if !app.buttons["team.map.cha"].exists { app.swipeDown() }
        app.buttons["team.map.cha"].tap(); sleep(6); shot("w2-cha")
        XCTAssertTrue(app.staticTexts["viewing"].exists, "남의 동선 안 열림")
        XCTAssertFalse(app.buttons["선택"].exists, "남의 동선이 수정됨")
        app.tabBars.buttons["요약"].tap(); sleep(4); shot("w3-home")
        app.tabBars.buttons["지도"].tap(); sleep(4)
        XCTAssertFalse(app.staticTexts["viewing"].exists, "내 동선으로 안 돌아옴")
        app.terminate()
        app.launchArguments = ["-who", "", "-readonly", "1", "-tab", "sum", "-AppleLanguages", "(ko)"]
        app.launch()
        XCTAssertTrue(app.buttons["acct.yoon"].waitForExistence(timeout: 120), "계정 화면 없음")
        sleep(12); app.buttons["acct.yoon"].tap(); sleep(4); shot("w4-login")
        app.typeText("1357"); sleep(3); shot("w5-again")
        app.typeText("1357"); sleep(6); shot("w6-in")
        XCTAssertFalse(app.buttons["acct.yoon"].exists, "로그인 안 됨")
    }
    func skipAHome() {
        continueAfterFailure = false
        app.launchArguments = ["-who", "테스트", "-readonly", "1", "-demo", "1", "-tab", "sum", "-AppleLanguages", "(ko)"]
        app.launch()
        XCTAssertTrue(app.buttons["home.hero"].waitForExistence(timeout: 120), "메인 없음")
        sleep(15); shot("h1-home")
        app.swipeUp(); sleep(3); shot("h2-home-down")
        app.swipeDown(); app.swipeDown(); sleep(3)
        app.buttons["home.s"].tap(); sleep(4); shot("h3-list")
        XCTAssertTrue(app.navigationBars["전략 리스트"].exists, "전략 리스트 안 열림")
        app.navigationBars.buttons.firstMatch.tap(); sleep(3)
        app.buttons["home.next"].tap()
        XCTAssertTrue(app.staticTexts["card.name"].waitForExistence(timeout: 30), "지도 카드 안 뜸")
        sleep(5); shot("h4-next")
    }
    func skipTapAddSearch() {
        continueAfterFailure = false
        app.launchArguments = ["-who", "테스트", "-readonly", "1", "-demo", "1", "-tab", "map", "-focus", "jatenrobotautomationinc", "-AppleLanguages", "(ko)"]
        app.launch()
        let name = app.staticTexts["card.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 120), "카드 없음")
        sleep(12)
        let first = name.label
        shot("1-focus")
        // 바로 옆 부스 누르기
        let o = app.coordinate(withNormalizedOffset: .zero), w = app.frame.width
        var other = first
        search: for y in stride(from: 330.0, through: 210.0, by: -20.0) {
            for dx in [0.0, 60.0, 110.0, -60.0] {
                o.withOffset(CGVector(dx: w / 2 + dx, dy: y)).tap()
                sleep(2)
                if name.exists, name.label != first { other = name.label; break search }
            }
        }
        shot("2-neighbor")
        XCTAssertNotEqual(first, other, "옆 부스가 안 눌림")
        print("NEIGHBOR", first, "->", other)
        let d7 = app.buttons["card.d7"]
        if d7.value as? String == "담김" { d7.tap(); sleep(3) }
        XCTAssertNotEqual(d7.value as? String, "담김")
        d7.tap(); sleep(4)
        XCTAssertEqual(d7.value as? String, "담김", "안 담김")
        shot("3-added")
        let f = app.textFields["mapsearch"]
        for k in 1...4 {
            f.tap()
            if app.keyboards.firstMatch.waitForExistence(timeout: 15) { print("NEIGHBOR keyboard", k); break }
            shot("4-nokeyboard\(k)")
        }
        f.typeText("samsung semi"); sleep(4)
        shot("4-search")
        let hit = app.staticTexts["Samsung Semiconductor, Inc"].firstMatch
        XCTAssertTrue(hit.waitForExistence(timeout: 20), "검색 결과 없음")
        hit.tap(); sleep(6)
        shot("5-found")
        XCTAssertEqual(name.label, "Samsung Semiconductor, Inc")
        XCTAssertEqual(f.value as? String, "기업, 부스 번호 검색", "검색창이 안 닫힘")
        // 전시장, 층 바꾸기
        app.buttons["LVCC"].tap(); sleep(3)
        for (n, b) in [("6-west", "웨스트"), ("7-north", "노스"), ("8-central", "센트럴"), ("8-south", "사우스")] {
            app.buttons["bld." + b].tap(); sleep(4); shot(n)
        }
        app.buttons["hall.C"].tap(); sleep(4); shot("9-south3")
        // 확대
        let map = app.otherElements["map"]
        func z() -> Int { Int(map.value as? String ?? "") ?? -1 }
        XCTAssertEqual(z(), 100)
        let c = app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.36))
        c.doubleTap(); sleep(4)
        let z1 = z(); XCTAssertGreaterThan(z1, 180, "두 번 눌러 확대 안 됨"); shot("a-doubletap")
        map.pinch(withScale: 2, velocity: 2); sleep(4)
        let z2 = z(); XCTAssertGreaterThan(z2, z1, "두 손가락 확대 안 됨"); shot("b-pinch")
        print("NEIGHBOR zoom", z1, z2)
        app.buttons["베네시안"].tap(); sleep(5); shot("c-venetian")
        app.buttons["hotels"].tap(); sleep(3); app.buttons.matching(NSPredicate(format: "label BEGINSWITH '윈·앙코르'")).firstMatch.tap(); sleep(4)
        shot("d-wynn")
    }
}
