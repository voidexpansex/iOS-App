import XCTest

final class MistUITests:XCTestCase {
    @MainActor func testForecastAndQuestion() {
        let app=XCUIApplication()
        app.launchArguments=["-mist-demo"]
        app.launch()
        XCTAssertTrue(app.buttons["問答"].waitForExistence(timeout:10))
        app.buttons["問答"].tap()
        app.buttons.containing(NSPredicate(format:"label CONTAINS '放學要帶傘'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format:"label CONTAINS '17:00' AND label CONTAINS '80%'")).firstMatch.waitForExistence(timeout:5))
        app.buttons["設定"].tap()
        app.buttons.containing(NSPredicate(format:"label CONTAINS '夜間'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format:"label CONTAINS '23:30'")).firstMatch.waitForExistence(timeout:4))
    }
}
