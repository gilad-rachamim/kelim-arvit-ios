import XCTest

final class ArvitUITests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    // UITEST_RESET נקרא באפליקציה רק בתוך #if DEBUG
    private func launch(reset: Bool = true, skipGuide: Bool = true) {
        app.launchEnvironment = reset ? ["UITEST_RESET": "1"] : [:]
        app.launchArguments = skipGuide ? ["-seenGuide", "YES"] : []
        app.launch()
    }

    private func relaunch(skipGuide: Bool = true) {
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.terminate()
        launch(reset: false, skipGuide: skipGuide)
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func audit(_ name: String) {
        shot(name)
        do {
            try app.performAccessibilityAudit { issue in
                print("AUDIT \(name): \(issue.compactDescription) | \(issue.element?.label ?? "-")")
                return true // מדווחים, לא מפילים
            }
        } catch { print("AUDIT \(name): failed to run \(error)") }
    }

    private func el(_ parts: String...) -> XCUIElement {
        let all = parts.map { NSPredicate(format: "label CONTAINS %@", $0) }
        return app.descendants(matching: .any).matching(NSCompoundPredicate(andPredicateWithSubpredicates: all)).firstMatch
    }

    private func drag(up: Bool) {
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.7 : 0.45))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.45 : 0.7))
        from.press(forDuration: 0.05, thenDragTo: to)
    }

    /// גולל עד שהרכיב על המסך (בטקסט ענק כמעט הכול מתחת לקו)
    @discardableResult
    private func reveal(_ e: XCUIElement, _ name: String = "", file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        _ = e.waitForExistence(timeout: 3)
        for i in 0..<30 {
            if e.exists && e.isHittable { return e }
            // למעלה מהמסך – חוזרים; לא נמצא אחרי הרבה גלילות – מנסים גם חזרה
            let back = e.exists ? e.frame.midY < app.frame.height * 0.4 : i >= 18
            drag(up: !back)
        }
        XCTFail("not on screen: \(name)", file: file, line: line)
        return e
    }

    private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        reveal(app.buttons[label].firstMatch, label, file: file, line: line).tap()
    }

    private func tapContaining(_ part: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
        reveal(button.waitForExistence(timeout: 3) ? button : el(part), part, file: file, line: line).tap()
    }

    private func flip(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let row = reveal(app.switches[label].firstMatch, label, file: file, line: line)
        let inner = row.switches.firstMatch
        if inner.exists { inner.tap() } else { row.tap() }
    }

    private func see(_ part: String, _ wait: TimeInterval = 10) -> Bool { el(part).waitForExistence(timeout: wait) }

    private func gone(_ e: XCUIElement) -> Bool {
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: e)
        return XCTWaiter().wait(for: [done], timeout: 8) == .completed
    }

    private func allowAlert() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons["Allow"]
        if allow.waitForExistence(timeout: 8) { allow.tap() } // אושר כבר בבדיקה קודמת – אין חלון
    }

    private struct Item: Decodable { let ar, he, translit: String }
    private struct Group: Decodable { let id: String; let items: [Item] }

    /// קובץ הנתונים מהמאגר – הסימולטור רואה את הדיסק של המחשב
    private func data() throws -> [Group] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources/data.json")
        return try JSONDecoder().decode([Group].self, from: Data(contentsOf: url))
    }

    private func tab(_ name: String) { app.tabBars.buttons[name].tap() }

    private func search(_ text: String) {
        let box = app.searchFields.firstMatch
        if !box.waitForExistence(timeout: 5) { app.swipeDown() }
        XCTAssertTrue(box.waitForExistence(timeout: 8), "no search field")
        box.tap()
        // בעברית הסמן נוחת בתחילת הטקסט, ולכן מוחקים בכפתור הניקוי ולא ב-delete
        let clear = box.buttons.firstMatch
        if clear.exists { clear.tap() }
        box.typeText(text)
    }

    private func closeKeyboard() { app.searchFields.firstMatch.typeText("\n") }

    func testGuideOnceOnly() {
        launch(skipGuide: false)
        audit("0-guide")
        tap("הבא")
        tap("הבא")
        tap("להתחיל")
        XCTAssertTrue(see("המשפט של היום"))
        relaunch(skipGuide: false)
        XCTAssertTrue(see("המשפט של היום"))
        XCTAssertFalse(app.buttons["דלג"].exists, "guide shown again")
    }

    func testSearchHebrewTranslitArabic() {
        launch()
        audit("1-home")
        search("תודה רבה")
        XCTAssertTrue(app.staticTexts["שכראן כתיר"].waitForExistence(timeout: 8), "Hebrew search")
        audit("2-search")
        search("מרחבא")
        XCTAssertTrue(app.staticTexts["שלום"].waitForExistence(timeout: 8), "transliteration search")
        search("مرحبا")
        XCTAssertTrue(app.staticTexts["מרחבא"].waitForExistence(timeout: 8), "Arabic search")
        search("זזזזז")
        XCTAssertTrue(see("לא נמצא"))
    }

    func testOneLetterDoesNotSayNotFound() {
        launch()
        search("ש")
        XCTAssertFalse(el("לא נמצא").waitForExistence(timeout: 3))
    }

    func testFavoriteSurvivesRelaunchThenRemoved() {
        launch()
        tab("שלי")
        XCTAssertTrue(see("לוחצים על הכוכב"))
        tab("ללמוד")
        search("תודה רבה")
        closeKeyboard()
        tap("לשמור למועדפים")
        XCTAssertTrue(app.buttons["להסיר מהמועדפים"].firstMatch.waitForExistence(timeout: 8))
        relaunch()
        tab("שלי")
        reveal(app.staticTexts["שכראן כתיר"], "saved phrase")
        audit("3-saved")
        tap("להסיר מהמועדפים")
        XCTAssertTrue(see("לוחצים על הכוכב"))
        relaunch()
        tab("שלי")
        XCTAssertTrue(see("לוחצים על הכוכב"), "removed favorite came back")
    }

    func testOpenTopicPlayAndProgressKept() throws {
        launch()
        let all = try data().flatMap(\.items)
        let total = Set(all.map { $0.ar + "|" + $0.translit + "|" + $0.he }).count
        tab("שלי")
        XCTAssertTrue(see("שמעתם 0 מתוך"))
        tab("ללמוד")
        tapContaining("שלום וברכות")
        XCTAssertTrue(app.staticTexts["מרחבא"].waitForExistence(timeout: 8), "first phrase of the topic")
        audit("4-topic")
        tap("להשמיע")
        XCTAssertEqual(app.state, .runningForeground)
        tab("שלי")
        XCTAssertTrue(el("שמעתם 1 מתוך").waitForExistence(timeout: 8))
        XCTAssertTrue(see("מתוך \(total.formatted()) "), "total should be the number of different phrases")
        relaunch()
        tab("שלי")
        XCTAssertTrue(see("שמעתם 1 מתוך"), "progress lost")
    }

    func testEarGameScoresTheAnswer() throws {
        launch()
        let greet = try XCTUnwrap(data().first { $0.id == "greet" }).items
        tab("לתרגל")
        XCTAssertTrue(see("0 נכונות מתוך 0"))
        audit("5-quiz")
        let known = Set(greet.map(\.he))
        let options = app.buttons.allElementsBoundByIndex.map(\.label).filter { known.contains($0) }
        XCTAssertEqual(options.count, 4)
        XCTAssertEqual(Set(options).count, 4, "repeated answer")
        tap(options[0])
        // SwiftUI עוטף ערכים משורשרים בתווי בידוד כיווניות
        let labels = app.staticTexts.allElementsBoundByIndex.map { $0.label.filter { !("\u{2066}"..."\u{2069}").contains($0) } }
        let asked = try XCTUnwrap(greet.first { labels.contains("\($0.ar)\n\($0.translit)") }, "no answer shown: \(labels)")
        XCTAssertTrue(options.contains(asked.he), "right answer not among the options")
        XCTAssertTrue(see("\(asked.he == options[0] ? 1 : 0) נכונות מתוך 1"))
        // לחיצה שנייה לא נספרת
        tap(options[1])
        XCTAssertTrue(see("מתוך 1"))
        tap("הבא")
        XCTAssertTrue(see("מתוך 1"))
        XCTAssertTrue(gone(app.buttons["הבא"]), "next question not started")
    }

    func testDailyPhraseToggleKept() {
        launch()
        tab("שלי")
        let name = "משפט חדש כל בוקר בתשע"
        flip(name)
        allowAlert()
        let on = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == '1'"), object: app.switches[name].firstMatch)
        XCTAssertEqual(XCTWaiter().wait(for: [on], timeout: 10), .completed)
        relaunch()
        tab("שלי")
        XCTAssertEqual(app.switches[name].firstMatch.value as? String, "1", "setting lost")
    }
}
