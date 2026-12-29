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
    }
}
