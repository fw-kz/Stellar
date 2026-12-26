import XCTest

final class LabTests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "app.nocturne.player")
    var n = 0

    private func shot(_ name: String) {
        n += 1
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = String(format: "%02d-%@", n, name)
        a.lifetime = .keepAlways
        add(a)
    }
    private func at(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
    }
    private func drag(_ a: CGFloat, _ b: CGFloat) {
        at(0.5, a).press(forDuration: 0.05, thenDragTo: at(0.5, b))
    }
    private func sdrag(_ a: CGFloat, _ b: CGFloat) {
        at(0.03, a).press(forDuration: 0.05, thenDragTo: at(0.03, b))
    }
    @discardableResult
    private func tap(_ label: String, wait: Double = 6) -> Bool {
        let e = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
        guard e.waitForExistence(timeout: wait) else {
            shot("missing-\(label)")
            return false
        }
        if e.isHittable { e.tap() } else {
            e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
        return true
    }

    func testTour() {
        continueAfterFailure = true
        app.launch()
        sleep(6)
        shot("start")
        if tap("Agree and continue", wait: 15) {
            sleep(2); shot("sources-step")
            tap("Get started"); sleep(1); tap("Skip"); sleep(8)
        }
        shot("discover")
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = "tree"; tree.lifetime = .keepAlways; add(tree)
        at(0.5, 0.35).press(forDuration: 0.05, thenDragTo: at(0.5, 0.75)); shot("discover-pulled")
        sleep(1)
        drag(0.75, 0.35); shot("discover-moving"); sleep(2); shot("discover-down")
        drag(0.75, 0.25); sleep(4); shot("discover-down2")
        drag(0.4, 0.6); sleep(1); shot("discover-up")
        drag(0.75, 0.35); sleep(1)
        at(0.12, 0.944).tap(); sleep(1); shot("circle-tapped")
        drag(0.75, 0.35); sleep(1)
        at(0.879, 0.944).tap(); sleep(2); shot("search")
        at(0.08, 0.1).tap(); sleep(1); shot("search-back")
        for _ in 0..<5 { drag(0.3, 0.85) }
        sleep(1)
        shot("discover-top")
        // Slowly, so the stretched page can be photographed.
        at(0.5, 0.35).tap(); sleep(6); shot("title")
        sdrag(0.7, 0.35); sleep(1); shot("title-down")
        sdrag(0.7, 0.25); sleep(1); shot("title-episodes")
        at(0.08, 0.1).tap(); sleep(2); shot("back")
        at(0.38, 0.944).tap(); sleep(2); shot("library")
        at(0.62, 0.944).tap(); sleep(2); shot("settings")
        sdrag(0.75, 0.35); sleep(1); shot("settings-down")
        sdrag(0.35, 0.75); sleep(1)
        tap("Appearance"); sleep(2); shot("appearance")
        tap("Purple"); sleep(1); shot("purple")
        sdrag(0.35, 0.75); sleep(1)
        tap("Show names"); sleep(2); shot("no-names")
        tap("Custom"); sleep(3); shot("picker")
        app.terminate(); app.launch(); sleep(8); shot("relaunched")
        tap("Films"); sleep(5); shot("films")
        tap("Episode news"); sleep(3); shot("bell")
        at(0.08, 0.1).tap(); sleep(2)
        tap("Top 10 right now"); sleep(4); shot("top10")
    }
}
