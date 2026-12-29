import XCTest

final class MapTests: XCTestCase {
    let app = XCUIApplication()
    func shot(_ n: String) {
        let d = ProcessInfo.processInfo.environment["OUT"] ?? "/tmp"
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: d + "/" + n + ".png"))
    }
    func testTapAddSearch() {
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
        for (n, h) in [("6-west", "NN"), ("7-north", "A"), ("8-central", "B"), ("8-south1", "D"), ("9-south3", "C")] {
            app.buttons["hall." + h].tap(); sleep(4); shot(n)
        }
        XCTAssertEqual(app.staticTexts["hallname"].label, "사우스홀 3 (2층)")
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
