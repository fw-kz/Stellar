import XCTest

final class ProbeTests: XCTestCase {
    private func run(_ mode: String) {
        let app = XCUIApplication(bundleIdentifier: "lab.stellar.Lab")
        app.launchArguments = ["mode=\(mode)"]
        app.launch(); sleep(2)
        func at(_ y: CGFloat) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)) }
        func shot(_ name: String) {
            let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            a.name = "\(mode)-\(name)"; a.lifetime = .keepAlways; add(a)
        }
        shot("0-start")
        at(0.7).press(forDuration: 0.05, thenDragTo: at(0.35), withVelocity: 900, thenHoldForDuration: 0); sleep(1); shot("1-down")
        at(0.4).press(forDuration: 0.05, thenDragTo: at(0.62), withVelocity: 500, thenHoldForDuration: 0.1); sleep(1); shot("2-up")
        at(0.7).press(forDuration: 0.05, thenDragTo: at(0.35), withVelocity: 900, thenHoldForDuration: 0); sleep(1); shot("3-down-again")
        at(0.4).press(forDuration: 0.05, thenDragTo: at(0.62), withVelocity: 1500, thenHoldForDuration: 0); sleep(1); shot("4-up-again")
        app.terminate()
    }
    func test1Native() { run("expand-native") }
    func test2Now() { run("expand-now") }
    func test3Spring() { run("expand-spring") }
    func test4Quick() { run("expand-springquick") }
    func test5Late() { run("expand-late") }
    func test6Top() { run("expand-top") }
}
