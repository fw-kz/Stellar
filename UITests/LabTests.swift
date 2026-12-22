import XCTest

final class LabTests: XCTestCase {
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
    private func run(_ mode: String, _ extra: [String] = []) {
        let app = XCUIApplication()
        app.launchArguments = ["mode=\(mode)"] + extra
        app.launch()
        sleep(2)
        let tag = mode + extra.joined()
        shot("\(tag)-0-start")
        func at(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
        func drag(_ a: CGFloat, _ b: CGFloat) { at(0.5, a).press(forDuration: 0.05, thenDragTo: at(0.5, b)) }
        drag(0.7, 0.35)
        shot("\(tag)-1-moving")
        sleep(1)
        shot("\(tag)-2-down")
        drag(0.4, 0.7)
        sleep(1)
        shot("\(tag)-3-up")
        drag(0.7, 0.35)
        sleep(1)
        at(0.121, 0.944).tap()
        sleep(1)
        shot("\(tag)-4-left-tapped")
        drag(0.7, 0.35)
        sleep(1)
        at(0.879, 0.944).tap()
        sleep(1)
        shot("\(tag)-5-search-tapped")
        at(0.5, 0.4).tap()
        sleep(1)
        shot("\(tag)-6-content-tapped")
        at(0.38, 0.944).tap()
        sleep(1)
        shot("\(tag)-7-library")
    }
    func testPan() { run("pan") }
    func testProgram() { run("program") }
    func testPanNoLabels() { run("pan", ["nolabels"]) }
    func testStar() {
        let app = XCUIApplication()
        app.launchArguments = ["mode=star"]
        app.launch()
        sleep(2)
        shot("star")
    }
}
