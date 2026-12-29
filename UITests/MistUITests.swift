import XCTest

@MainActor
final class MistUITests:XCTestCase {
    private func launch(large:Bool = false) -> XCUIApplication {
        let app=XCUIApplication()
        app.launchArguments=["-mist-demo", "-AppleLanguages", "(zh-Hant)", "-AppleLocale", "zh_TW"]
        if large {app.launchArguments += ["-UIPreferredContentSizeCategoryName","UICTContentSizeCategoryAccessibilityL"]}
        app.launch()
        XCTAssertTrue(app.buttons["問答"].waitForExistence(timeout:15))
        return app
    }

    private func image(_ name:String) {
        let picture=XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        picture.name="MistReview-"+name
        picture.lifetime = .keepAlways
        add(picture)
    }

    private func choose(_ scene:String,app:XCUIApplication) {
        app.buttons["設定"].tap()
        let b=app.buttons.matching(NSPredicate(format:"label CONTAINS %@",scene)).firstMatch
        XCTAssertTrue(b.waitForExistence(timeout:5))
        if !b.isHittable {app.swipeUp()}
        b.tap()
        XCTAssertTrue(app.buttons["彰化市"].waitForExistence(timeout:6))
    }

    func testForecastAndQuestion() {
        let app=launch()
        image("home")
        app.buttons["問答"].tap()
        app.buttons.matching(NSPredicate(format:"label CONTAINS '放學要帶傘'")).firstMatch.tap()
        let answer=app.staticTexts.matching(NSPredicate(format:"label CONTAINS '17:00' AND label CONTAINS '80%'")).firstMatch
        XCTAssertTrue(answer.waitForExistence(timeout:5))
        image("question")
        choose("夜間",app:app)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label CONTAINS '23:30'")).firstMatch.waitForExistence(timeout:4))
        image("night")
    }

    func testOfflineScenes() {
        let app=launch()
        for (scene,name) in [("晴熱","sun"),("持續降雨","rain"),("無網路","offline"),("缺測","missing")] {
            choose(scene,app:app)
            image(name)
        }
    }

    func testSharedTime() {
        let app=launch()
        let hour=app.buttons["hour-17"]
        XCTAssertTrue(hour.waitForExistence(timeout:5))
        if !hour.isHittable {app.swipeUp()}
        hour.tap()
        image("selected")
        let day=app.buttons["open-day"]
        if !day.isHittable {app.swipeUp()}
        day.tap()
        for id in [3,4,5] {
            let button=app.buttons["metric-\(id)"]
            XCTAssertTrue(button.waitForExistence(timeout:5))
            button.tap()
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label CONTAINS '6/15' AND label CONTAINS '17:00'")).firstMatch.waitForExistence(timeout:5))
        }
        image("detail")
        app.buttons["現在"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label CONTAINS '6/15' AND label CONTAINS '14:00'")).firstMatch.waitForExistence(timeout:5))
    }

    func testLargeType() {
        let app=launch(large:true)
        image("large")
        XCTAssertTrue(app.buttons["設定"].isHittable)
    }
}
