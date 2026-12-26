import XCTest

final class ProbeTests: XCTestCase {
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways; add(a)
    }

    private func open(_ mode: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["mode=\(mode)"]
        app.launch()
        sleep(3)
        return app
    }

    private func watch(_ mode: String, _ press: (XCUIApplication) -> Void) {
        let app = open(mode)
        press(app)
        var waited = 0
        for wait in [3, 5, 10, 12] {
            sleep(UInt32(wait)); waited += wait
            shot("\(mode)-\(String(format: "%02d", waited))s")
        }
    }

    func testPlain() { watch("plain") { $0.buttons["Pick"].tap() } }
    func testTabs() { watch("tabs") { $0.buttons["Pick"].tap() } }
    func testWell() {
        watch("well") { $0.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 200, dy: 430)).tap() }
    }
    func testRelabel() { _ = open("relabel"); sleep(12); shot("relabel") }
}
