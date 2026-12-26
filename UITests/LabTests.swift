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

    private func tree(_ name: String) {
        let t = XCTAttachment(string: app.debugDescription)
        t.name = name; t.lifetime = .keepAlways; add(t)
    }

    func testAccent() {
        continueAfterFailure = true
        app.launch()
        sleep(6)
        if tap("Agree and continue", wait: 15) {
            sleep(2); tap("Get started"); sleep(1); tap("Skip"); sleep(8)
        }
        at(0.91, 0.702).tap(); sleep(2); shot("added")
        tap("Watching", wait: 3); sleep(2); shot("added-choice")
        // Held down so the stretch shows in the recording.
        at(0.5, 0.3).press(forDuration: 0.05, thenDragTo: at(0.5, 0.8), withVelocity: .slow, thenHoldForDuration: 1.5)
        sleep(1)
        at(0.38, 0.944).tap(); sleep(2); shot("library")
        at(0.62, 0.944).tap(); sleep(2)
        tap("Appearance"); sleep(2); tree("tree-1")
        tap("Custom"); sleep(6); shot("picker"); tree("tree-2")
        at(0.5, 0.05).tap(); sleep(1)
        at(0.5, 0.45).press(forDuration: 0.1, thenDragTo: at(0.5, 0.98)); sleep(2); shot("picker-closed")
        at(0.785, 0.565).tap(); sleep(6); shot("picker-again")
        app.terminate(); app.launch(); sleep(8)
        at(0.62, 0.944).tap(); sleep(2)
        tap("Appearance"); sleep(2)
        at(0.84, 0.774).tap(); sleep(3); shot("no-names"); tree("tree-3")
        at(0.38, 0.944).tap(); sleep(2); shot("no-names-library")
        at(0.13, 0.944).tap(); sleep(3)
        at(0.5, 0.35).tap(); sleep(6)
        at(0.5, 0.3).press(forDuration: 0.05, thenDragTo: at(0.5, 0.8), withVelocity: .slow, thenHoldForDuration: 1.5)
        tap("Play", wait: 3); sleep(2); shot("play-without-source")
    }
}
