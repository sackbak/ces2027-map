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
    func skipFlow() {
        continueAfterFailure = false
        app.launchArguments = ["-who", "yoon", "-readonly", "1", "-tab", "sum", "-AppleLanguages", "(ko)"]
        app.launch()
        func start(_ p: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", p)).firstMatch }
        func back() { app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.45)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.45))); sleep(4) }
        XCTAssertTrue(app.buttons["home.s"].waitForExistence(timeout: 120), "메인 없음")
        sleep(10); app.buttons["home.s"].tap(); sleep(3); shot("a1-list")
        start("상 ").tap(); sleep(2); let top = start("상 ").label
        app.buttons["all.add"].firstMatch.tap(); sleep(2); shot("a2-day")
        app.buttons["1/7 (목)"].firstMatch.tap(); sleep(3); shot("a3-added")
        XCTAssertFalse(app.buttons["all.add"].firstMatch.isEnabled, "상 전체가 안 담김")
        app.buttons["선택"].firstMatch.tap(); sleep(2); app.buttons["selectall"].firstMatch.tap(); sleep(2); shot("a4-select")
        app.buttons["bulk.remove"].firstMatch.tap(); sleep(3)
        XCTAssertFalse(app.buttons["all.remove"].firstMatch.isEnabled, "안 빠짐")
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'grade.'")).firstMatch.tap(); sleep(2); shot("a5-grade")
        app.buttons["하"].firstMatch.tap(); sleep(3); shot("a6-graded")
        XCTAssertNotEqual(top, start("상 ").label, "등급이 안 바뀜")
        app.staticTexts["Amazon.com Services LLC"].firstMatch.tap(); sleep(3); shot("b1-detail")
        app.buttons["tomap"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["card.name"].waitForExistence(timeout: 20), "지도 카드 없음"); sleep(3); shot("b2-map")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.35)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.35))); sleep(3)
        XCTAssertTrue(app.staticTexts["card.name"].exists, "지도를 밀었는데 뒤로 가버림")
        back(); shot("b3-back")
        XCTAssertTrue(app.navigationBars["Amazon.com Services LLC"].exists, "스와이프로 상세에 안 돌아옴")
        back(); shot("b4-list")
        XCTAssertTrue(app.navigationBars["전략 리스트"].exists, "스와이프로 목록에 안 돌아옴")
        app.tabBars.buttons["일정"].tap(); sleep(3); shot("c1-cal"); app.buttons["팀"].firstMatch.tap(); sleep(3)
        app.buttons["team.map.kang"].firstMatch.tap(); sleep(5); shot("c2-team")
        back(); shot("c3-teamback")
        XCTAssertTrue(app.buttons["team.map.kang"].firstMatch.exists, "팀 보기로 안 돌아옴")
        app.tabBars.buttons["지도"].tap(); sleep(4); shot("c4-map")
    }
    /// 목록 붙여넣기 → 오전·오후 → 지도에서 출발점 바꾸기 → 필터 2단
    /// 동선이 든 채로 일정 탭과 팀 보기를 여러 번 여닫기
    func skipACal() {
        continueAfterFailure = false
        app.launchArguments = ["-who", "kang", "-readonly", "1", "-tab", "sum", "-AppleLanguages", "(ko)"]
        app.launch()
        XCTAssertTrue(app.buttons["home.s"].waitForExistence(timeout: 120), "메인 없음"); sleep(10)
        for k in 1...4 {
            var t = Date(); app.tabBars.buttons["일정"].tap()
            XCTAssertTrue(app.navigationBars["일정"].waitForExistence(timeout: 60), "일정 안 열림 \(k)")
            print("NEIGHBOR 일정 \(k) \(Int(Date().timeIntervalSince(t)))초"); if k == 1 { shot("q1-cal") }
            t = Date(); app.buttons["팀"].firstMatch.tap()
            XCTAssertTrue(app.buttons["team.map.kang"].firstMatch.waitForExistence(timeout: 60), "팀 안 열림 \(k)")
            print("NEIGHBOR 팀 \(k) \(Int(Date().timeIntervalSince(t)))초")
            app.buttons["내 일정"].firstMatch.tap(); app.tabBars.buttons["지도"].tap(); sleep(3); if k == 1 { shot("q2-map") }
        }
    }
    func skipARoute() {
        continueAfterFailure = false
        app.launchArguments = ["-who", "test4", "-acct", "test4", "-readonly", "1", "-tab", "find", "-AppleLanguages", "(ko)"]
        app.launch()
        XCTAssertTrue(app.buttons["paste"].waitForExistence(timeout: 120), "붙여넣기 버튼 없음"); sleep(10)
        /// 몇 번 만에 열리는지 기록. 느린 서버 탓인지 버그인지 가리려고
        func open(_ g: String, _ o: String) {
            for k in 1...3 {
                let t = Date(); app.buttons["group." + g].tap()
                if app.buttons["opt." + o].waitForExistence(timeout: 15) { print("NEIGHBOR 필터 \(g) \(k)번째 \(Int(Date().timeIntervalSince(t)))초"); app.buttons["opt." + o].tap(); sleep(2); return }
                shot("r0-\(g)\(k)")
            }
            XCTFail("필터 안 열림 " + g)
        }
        open("장소", "베네시안"); open("국가", "한국"); open("규모", "스타트업"); shot("r1-filter")
        XCTAssertTrue(app.buttons["filter.clear"].exists, "필터 지우기 없음"); app.buttons["filter.clear"].tap(); sleep(2)
        app.buttons["paste"].tap(); sleep(2)
        put(app.textViews["paste.text"], "Caterpillar, John Deere, Oshkosh Corporation, Zoox, Bosch, LG Electronics, Siemens, Panasonic Holdings Corporation, zzqqxx")
        app.buttons["paste.find"].tap(); sleep(3); shot("r2-paste")
        XCTAssertTrue(app.staticTexts["zzqqxx"].exists, "못 찾은 이름이 안 뜸")
        app.buttons["paste.d6"].tap(); sleep(3)
        app.tabBars.buttons["일정"].tap(); sleep(3); shot("r3-cal")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '오후'")).firstMatch.exists, "오후 구분 없음")
        app.tabBars.buttons["지도"].tap(); sleep(5); shot("r4-map")
        let nums = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'seen.'")), was = nums.element(boundBy: 0).identifier, second = nums.element(boundBy: 1)
        second.coordinate(withNormalizedOffset: CGVector(dx: -3, dy: 0.5)).tap(); sleep(3); shot("r5-card")
        XCTAssertTrue(app.buttons["card.start"].exists, "출발 버튼 없음"); app.buttons["card.start"].tap(); sleep(4); shot("r6-start")
        print("NEIGHBOR 처음 \(was) 지금 \(nums.element(boundBy: 0).identifier)")
        XCTAssertNotEqual(was, nums.element(boundBy: 0).identifier, "출발점이 안 바뀜")
        XCTAssertFalse(app.buttons["오전 0"].exists, "전부 오후로 몰림")
        app.buttons["undo"].firstMatch.tap(); sleep(3)
        XCTAssertEqual(was, nums.element(boundBy: 0).identifier, "안 되돌아감")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '오후 '")).firstMatch.tap(); sleep(3); shot("r7-pm")
    }
    /// 하루에 100곳 넘게 담은 채로 지도와 일정을 여러 번 여닫기
    func skipMapOpen() {
        continueAfterFailure = false
        let me = "m\(Int(Date().timeIntervalSince1970) % 1_000_000)"
        app.launchArguments = ["-who", me, "-acct", me, "-readonly", "1", "-demo", "1", "-tab", "cal", "-AppleLanguages", "(ko)"]
        app.launch()
        XCTAssertTrue(app.buttons["start"].firstMatch.waitForExistence(timeout: 120), "일정 안 열림"); sleep(8)
        for k in 1...4 {
            var t = Date(); app.tabBars.buttons["지도"].tap()
            XCTAssertTrue(app.textFields["mapsearch"].waitForExistence(timeout: 90), "지도 안 열림 \(k)")
            print("NEIGHBOR 지도 \(k) \(Int(Date().timeIntervalSince(t)))초"); if k == 1 { sleep(3); shot("m1-map") }
            t = Date(); app.tabBars.buttons["일정"].tap()
            XCTAssertTrue(app.navigationBars["일정"].waitForExistence(timeout: 90), "일정 안 열림 \(k)")
            print("NEIGHBOR 일정 \(k) \(Int(Date().timeIntervalSince(t)))초")
        }
    }
    /// 지도에서 내 리스트 만들기 → 담기 → 날짜로 보내기 → 빼도 동선은 그대로 → 껐다 켜도 남는지
    func skipList() {
        continueAfterFailure = false
        let me = "l\(Int(Date().timeIntervalSince1970) % 1_000_000)"
        app.launchArguments = ["-who", me, "-acct", me, "-readonly", "1", "-tab", "map", "-AppleLanguages", "(ko)"]
        app.launch()
        let mtg = app.buttons["chip.mtg"], mine = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'chip.L:'")).firstMatch, d7 = app.buttons["chip.d7"]
        XCTAssertTrue(mtg.waitForExistence(timeout: 120), "미팅 버튼 없음"); sleep(12)
        mtg.tap(); sleep(3); shot("s0-meet")
        app.buttons["list.new"].tap()
        let box = app.alerts.textFields.firstMatch
        XCTAssertTrue(box.waitForExistence(timeout: 20), "이름 창 없음"); sleep(1); box.typeText("Venetian"); shot("s1-name")
        app.alerts.buttons["저장"].tap(); sleep(3)
        XCTAssertTrue(mine.waitForExistence(timeout: 10), "리스트 안 생김"); XCTAssertEqual(mine.label, "Venetian 0"); shot("s2-empty")
        put(app.textFields["mapsearch"], "Algorized"); sleep(3)
        app.buttons["add.algorized"].tap(); sleep(2); shot("s3-search")
        app.descendants(matching: .any)["hit.algorized"].firstMatch.staticTexts["Algorized"].firstMatch.tap(); sleep(4)
        XCTAssertEqual(mine.label, "Venetian 1", "검색에서 안 담김")
        put(app.textFields["mapsearch"], "Airpinpoint"); sleep(3)
        app.descendants(matching: .any)["hit.airpinpoint"].firstMatch.staticTexts["Airpinpoint"].firstMatch.tap(); sleep(4)
        XCTAssertTrue(app.buttons["card.flip"].exists, "카드에 담기 없음"); shot("s4-card"); app.buttons["card.flip"].tap(); sleep(3)
        XCTAssertEqual(mine.label, "Venetian 2", "카드에서 안 담김"); shot("s5-two")
        XCTAssertTrue(app.buttons["seen.algorized"].isHittable && app.buttons["seen.airpinpoint"].isHittable, "담은 두 곳이 다 안 보임")
        app.buttons["list.menu"].tap(); sleep(2); shot("s6-menu"); app.buttons["1/7 (목)"].firstMatch.tap(); sleep(3)
        XCTAssertEqual(d7.label, "1/7 2", "날짜로 안 보내짐"); XCTAssertEqual(mine.label, "Venetian 2")
        app.buttons["card.flip"].tap(); sleep(3)
        XCTAssertEqual(mine.label, "Venetian 1", "안 빠짐"); XCTAssertEqual(d7.label, "1/7 2", "리스트에서 뺐는데 동선이 바뀜"); shot("s7-drop")
        XCTAssertTrue(app.buttons["seen.algorized"].isHittable, "빼고 나니 목록이 비어 보임")
        d7.tap(); sleep(4); shot("s8-day")
        app.terminate(); app.launch()
        XCTAssertTrue(mine.waitForExistence(timeout: 120), "껐다 켜니 사라짐"); XCTAssertEqual(mine.label, "Venetian 1")
    }
    /// 리스트 골라 담기, 하나 빼기, 추천 순서, 출발점 바꾸기
    func skipPick() {
        continueAfterFailure = false
        let me = "t\(Int(Date().timeIntervalSince1970) % 1_000_000)"
        app.launchArguments = ["-who", me, "-acct", me, "-readonly", "1", "-tab", "sum", "-AppleLanguages", "(ko)"]
        app.launch()
        let open = app.buttons["home.pick"]
        XCTAssertTrue(open.waitForExistence(timeout: 120), "담기 카드 없음"); sleep(10)
        if !open.isHittable { app.swipeUp(); sleep(2) }
        shot("p0-home"); open.tap(); sleep(3)
        app.buttons["pick.both"].tap(); sleep(2); shot("p1-both")
        app.buttons["pick.biz.t"].tap(); sleep(2); shot("p2-tes")
        app.buttons["pick.biz.s"].tap(); sleep(2)
        let add = app.buttons["pick.add"], before = add.label
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'pick.row.'")).firstMatch.tap(); sleep(2)
        XCTAssertNotEqual(before, add.label, "체크를 풀어도 수가 그대로"); shot("p3-off")
        add.tap(); sleep(4); app.tabBars.buttons["일정"].tap(); sleep(5); shot("p4-cal")
        let start = app.buttons["start"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 30), "출발 메뉴 없음"); let was = start.label
        start.tap(); sleep(2); shot("p5-menu"); app.buttons["LVCC 웨스트홀"].firstMatch.tap(); sleep(2); app.buttons["이 전시장부터"].firstMatch.tap(); sleep(4); shot("p6-west")
        print("NEIGHBOR 출발 \(was) → \(start.label)")
        XCTAssertNotEqual(was, start.label, "출발점이 안 바뀜")
        app.tabBars.buttons["지도"].tap(); sleep(6); shot("p7-map")
        XCTAssertTrue(app.buttons["start"].firstMatch.exists, "지도에 출발 메뉴 없음")
        XCTAssertFalse(app.buttons["오전 0"].exists, "전부 오후로 몰림")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.714, dy: 0.302)).tap(); sleep(4); shot("p8-pin")
        let name = app.staticTexts["card.name"]
        XCTAssertTrue(name.exists, "부스 카드 없음")
        let id = "seen." + String(name.label.lowercased().unicodeScalars.filter { ("a"..."z").contains($0) || ("0"..."9").contains($0) }.map(Character.init))
        print("NEIGHBOR 누른 곳 \(name.label)")
        XCTAssertTrue(app.buttons[id].isHittable, "목록이 누른 곳으로 안 감")
        let am = app.buttons["card.half.a"], pm = app.buttons["card.half.p"], first = am.isSelected
        let lead = app.buttons["start"].firstMatch.label
        (first ? pm : am).tap(); sleep(4); shot("p9-half")
        XCTAssertEqual(lead, app.buttons["start"].firstMatch.label, "한 곳만 옮겼는데 출발이 바뀜")
        XCTAssertNotEqual(first, am.isSelected, "오전·오후가 안 바뀜")
        XCTAssertTrue(app.buttons[id].isHittable, "바꾼 뒤 목록에서 안 보임")
    }
    /// 눌러서 키보드가 붙은 뒤 입력. 여러 번 눌러야 했으면 기록에 남김
    func put(_ e: XCUIElement, _ t: String) {
        for k in 1...4 {
            e.tap()
            for _ in 0..<5 { if (e.value(forKey: "hasKeyboardFocus") as? Bool) == true { if k > 1 { print("NEIGHBOR 재시도 \(k) \(e.identifier)") }; e.typeText(t); return }; sleep(1) }
        }
        shot("x-focus"); XCTFail("키보드가 안 붙음")
    }
    /// 새로 가입한 사람이 팀 보기를 여러 번 여닫아도 멈추지 않는지
    func skipATeam() {
        continueAfterFailure = false
        app.launchArguments = ["-who", "test3", "-acct", "test3", "-readonly", "1", "-tab", "cal", "-AppleLanguages", "(ko)"]
        app.launch()
        let t = app.buttons["팀"].firstMatch, mine = app.buttons["내 일정"].firstMatch
        XCTAssertTrue(t.waitForExistence(timeout: 120), "일정 화면 없음"); sleep(12)
        for k in 1...3 {
            let a = Date(); t.tap()
            XCTAssertTrue(app.staticTexts["test3"].firstMatch.waitForExistence(timeout: 20), "팀 보기가 안 열림 \(k)")
            print("NEIGHBOR 팀 열기 \(k): \(Int(Date().timeIntervalSince(a)))초"); if k == 1 { shot("t1-team") }
            XCTAssertTrue(app.staticTexts["kang"].firstMatch.exists, "팀에 kang 없음")
            mine.tap(); sleep(2)
        }
    }
    /// 일정 묶음 → 지도 → 카드에서 메모, 순서, 오전·오후 → 앱을 껐다 켜도 메모가 남는지
    func testNotes() {
        continueAfterFailure = false
        let me = "n\(Int(Date().timeIntervalSince1970) % 1_000_000)", words = "Robot demo 0106"
        app.launchArguments = ["-who", me, "-acct", me, "-readonly", "1", "-demo", "1", "-tab", "cal", "-AppleLanguages", "(ko)"]
        app.launch()
        let part = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'part.p.'")).firstMatch
        XCTAssertTrue(part.waitForExistence(timeout: 120), "일정 묶음 없음"); sleep(12); shot("n1-day")
        part.tap(); sleep(6); shot("n2-map")
        let one = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'seen.'")).allElementsBoundByIndex.first { $0.isHittable }
        guard let one else { XCTFail("지도 목록 없음"); return }
        one.coordinate(withNormalizedOffset: CGVector(dx: -3, dy: 0.5)).tap(); sleep(4)
        let name = app.staticTexts["card.name"].firstMatch, day = app.buttons["card.day"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 20), "카드 없음"); let who = name.label; shot("n3-card")
        XCTAssertTrue(day.label.contains("오후"), "오후 묶음인데 \(day.label)")
        app.buttons["card.note"].firstMatch.tap(); sleep(4)
        let box = app.descendants(matching: .any).matching(identifier: "note.text").firstMatch
        XCTAssertTrue(box.waitForExistence(timeout: 20), "메모 칸 없음"); put(box, words); shot("n4-note")
        app.buttons["note.done"].firstMatch.tap(); sleep(4); shot("n5-marked")
        XCTAssertEqual(app.buttons["card.note"].firstMatch.value as? String, "있음", "메모 표시 없음")
        app.buttons["card.more"].firstMatch.tap(); sleep(3); shot("n6-more"); app.buttons["순서 바꾸기"].firstMatch.tap(); sleep(3); shot("n6-order")
        let up = app.buttons["위로"].firstMatch; (up.exists ? up : app.buttons["아래로"].firstMatch).tap(); sleep(4)
        XCTAssertTrue(app.buttons["undo"].exists, "순서가 안 바뀜"); app.buttons["undo"].tap(); sleep(3)
        day.tap(); sleep(3); shot("n7-daymenu"); app.buttons.matching(NSPredicate(format: "label == '오전'")).allElementsBoundByIndex.last?.tap(); sleep(4); shot("n8-am")
        XCTAssertTrue(day.label.contains("오전"), "오전으로 안 바뀜: \(day.label)")
        app.terminate(); app.launchArguments[9] = "sum"; app.launch()
        let home = app.buttons["home.notes"].firstMatch
        XCTAssertTrue(home.waitForExistence(timeout: 120), "껐다 켜니 메모가 없음"); sleep(8); shot("n9-home")
        home.tap(); sleep(4); shot("n10-notes")
        XCTAssertTrue(app.staticTexts[words].firstMatch.exists, "메모 내용 다름"); XCTAssertTrue(app.staticTexts[who].firstMatch.exists, "기업 이름 다름")
        app.buttons["notes.copy"].firstMatch.tap(); sleep(1); shot("n11-copy")
        app.staticTexts[words].firstMatch.tap(); sleep(4); shot("n12-detail")
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "note.text").firstMatch.value as? String, words, "기업 화면 메모 다름")
    }
    /// 캘린더로 보내기 → 다시 보내도 안 겹침 → 지우기
    func skipCalendar() {
        continueAfterFailure = false
        let me = "c\(Int(Date().timeIntervalSince1970) % 1_000_000)"
        app.launchArguments = ["-who", me, "-acct", me, "-readonly", "1", "-demo", "1", "-tab", "cal", "-AppleLanguages", "(ko)"]
        app.launch()
        let more = app.buttons["cal.more"].firstMatch, send = app.buttons["cal.send"], clear = app.buttons["cal.clear"]
        XCTAssertTrue(more.waitForExistence(timeout: 120), "일정 안 열림"); sleep(12)
        more.tap(); sleep(3); app.buttons["캘린더로 보내기"].firstMatch.tap(); sleep(5)
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let ok = sb.alerts.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Allow' OR label BEGINSWITH '전체' OR label BEGINSWITH '허용'")).firstMatch
        if ok.waitForExistence(timeout: 30) { ok.tap(); sleep(5) }
        XCTAssertTrue(send.waitForExistence(timeout: 30), "보내기 화면 안 뜸"); shot("k1-ready")
        XCTAssertTrue(send.isEnabled, "보낼 수 없음"); send.tap(); sleep(5); shot("k2-sent")
        XCTAssertTrue(clear.exists, "캘린더에 안 들어감")
        let said = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '개를 보냈습니다'")).firstMatch.label
        let n = String(said.prefix { $0.isNumber }); print("NEIGHBOR 보낸 수 \(n)")
        send.tap(); sleep(5); app.buttons["완료"].firstMatch.tap(); sleep(3)
        more.tap(); sleep(3); app.buttons["캘린더로 보내기"].firstMatch.tap(); sleep(6); shot("k3-again")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "캘린더에 " + n + "개가")).firstMatch.exists, "두 번 보내니 겹침")
        clear.tap(); sleep(5); XCTAssertFalse(clear.exists, "안 지워짐")
    }
    /// 비밀번호를 잊었을 때 쓰던 폰에서 혼자 다시 정하기
    func skipForgot() {
        continueAfterFailure = false
        let me = "f\(Int(Date().timeIntervalSince1970) % 1_000_000)"
        app.launchArguments = ["-who", "", "-readonly", "1", "-tab", "sum", "-AppleLanguages", "(ko)"]
        app.launch()
        let name = app.textFields["login.name"], pin = app.secureTextFields["login.pin"], again = app.secureTextFields["login.again"], go = app.buttons["login.go"], forgot = app.buttons["login.forgot"]
        func out() {
            app.navigationBars.buttons.firstMatch.tap(); sleep(3); app.buttons["계정 전환"].tap()
            XCTAssertTrue(name.waitForExistence(timeout: 30), "로그인 화면으로 안 감"); sleep(3)
        }
        XCTAssertTrue(name.waitForExistence(timeout: 120), "로그인 화면 없음"); sleep(12)
        put(name, "kang"); sleep(1); XCTAssertFalse(forgot.exists, "이 폰에서 안 쓴 계정인데 재설정이 뜸")
        out2(name); put(name, me); put(pin, "1357"); sleep(1); go.tap(); sleep(6)
        XCTAssertTrue(again.exists, "새 이름 확인이 안 뜸"); put(again, "1357"); sleep(1); go.tap(); sleep(6)
        XCTAssertFalse(name.exists, "가입 안 됨")
        out(); put(name, me); put(pin, "0000"); sleep(1); go.tap(); sleep(6)
        XCTAssertTrue(name.exists, "틀린 비밀번호로 들어감"); shot("f1-wrong")
        XCTAssertTrue(forgot.exists, "재설정 버튼 없음"); forgot.tap(); sleep(3)
        put(pin, "2468"); put(again, "2468"); sleep(1); shot("f2-new"); go.tap(); sleep(6)
        XCTAssertFalse(name.exists, "새 비밀번호로 안 들어가짐"); shot("f3-in")
        out(); put(name, me); put(pin, "1357"); sleep(1); go.tap(); sleep(6)
        XCTAssertTrue(name.exists, "옛 비밀번호가 아직 됨")
        put(pin, "2468"); sleep(1); go.tap(); sleep(6)
        XCTAssertFalse(name.exists, "새 비밀번호가 저장 안 됨")
    }
    /// 입력한 글자 지우기
    func out2(_ e: XCUIElement) { let n = (e.value as? String ?? "").count; e.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: n)) }
    func skipName() {
        continueAfterFailure = false
        app.launchArguments = ["-who", "", "-readonly", "1", "-tab", "sum", "-AppleLanguages", "(ko)"]
        app.launch()
        let name = app.textFields["login.name"], pin = app.secureTextFields["login.pin"], go = app.buttons["login.go"]
        XCTAssertTrue(name.waitForExistence(timeout: 120), "로그인 화면 없음"); sleep(12); shot("n1-login")
        put(name, "kang"); put(pin, "0000"); sleep(1); go.tap(); sleep(6); shot("n2-taken")
        XCTAssertTrue(name.exists, "틀린 비밀번호로 들어감")
        put(name, "test2"); put(pin, "1357"); sleep(1); go.tap(); sleep(6)
        let again = app.secureTextFields["login.again"]
        XCTAssertTrue(again.exists, "새 이름 확인이 안 뜸"); put(again, "1357"); sleep(1); shot("n3-new")
        go.tap(); sleep(6); shot("n4-home")
        XCTAssertFalse(name.exists, "가입 안 됨"); XCTAssertTrue(app.staticTexts["kangtest2"].firstMatch.exists, "이름이 안 보임")
        app.navigationBars.buttons.firstMatch.tap(); sleep(3); shot("n5-settings")
        app.buttons["이름 변경"].tap(); sleep(2); let f = app.alerts.textFields.firstMatch; f.tap(); f.typeText("A"); app.alerts.buttons["변경"].tap(); sleep(3); shot("n6-renamed")
        XCTAssertTrue(app.staticTexts["kangtest2A"].firstMatch.exists, "이름이 안 바뀜")
        app.buttons["완료"].firstMatch.tap(); sleep(2)
        app.tabBars.buttons["일정"].tap(); sleep(3); app.buttons["팀"].firstMatch.tap(); sleep(3); shot("n7-team")
        XCTAssertTrue(app.buttons["team.map.kang"].firstMatch.exists, "팀에 kang 없음")
        XCTAssertFalse(app.staticTexts["yoon"].exists, "가입 안 한 계정이 보임")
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
