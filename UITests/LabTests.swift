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

    private func settings() { at(0.62, 0.944).tap(); sleep(2) }

    func testFixes() {
        continueAfterFailure = true
        app.launch()
        sleep(6)
        shot("welcome")
        if tap("Agree and continue", wait: 15) {
            sleep(2); tap("Get started"); sleep(2); shot("skip-box"); tap("Skip"); sleep(9)
        }
        shot("discover")
        at(0.852, 0.702).tap(); sleep(2); shot("plus"); tree("tree-plus")
        tap("Watching", wait: 3); sleep(2); shot("plus-done")
        at(0.38, 0.944).tap(); sleep(2); shot("library")

        settings()
        tap("Appearance"); sleep(2); shot("appearance"); tree("tree-appearance")
        at(0.84, 0.774).tap(); sleep(3); shot("names-off")
        at(0.84, 0.774).tap(); sleep(3); shot("names-on")
        tap("Custom"); sleep(3); shot("picker"); tree("tree-picker")
        at(0.3, 0.6).press(forDuration: 0.1, thenDragTo: at(0.8, 0.56)); sleep(1); shot("picker-dragged")
        at(0.5, 0.905).tap(); sleep(3); shot("picker-typing")
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8) + "30D5C8")
        sleep(1); shot("picker-typed")
        tap("Use colour"); sleep(3); shot("picked")
        tap("Theme", wait: 3); sleep(1); shot("theme-menu"); tap("Light", wait: 3); sleep(3); shot("light")
        at(0.13, 0.944).tap(); sleep(4); shot("light-discover")
        settings()
        tap("Appearance"); sleep(2)
        tap("Theme", wait: 3); sleep(1); tap("Dark", wait: 3); sleep(2)
        tap("Clear", wait: 3); sleep(2); shot("dark-clear")
        at(0.08, 0.1).tap(); sleep(2)

        // Typing on a page inside Settings.
        tap("Sync and backup"); sleep(2)
        tap("WebDAV", wait: 3); sleep(2); shot("webdav")
        tap("Connect your cloud storage"); sleep(2)
        tap("Server address"); sleep(2); shot("keyboard")
        app.typeText("https://example.com/dav"); sleep(1); shot("typed")
        settings()
        settings(); shot("settings-again")

        // Starting on another tab.
        at(0.92, 0.1).tap(); sleep(2); shot("all-settings")
        tap("Interface"); sleep(2); tap("Start screen"); sleep(1); shot("start-menu")
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Library")).allElementsBoundByIndex.last?.tap()
        sleep(1); shot("start-chosen")
        app.terminate(); app.launch(); sleep(8); shot("starts-on-library")
        at(0.13, 0.944).tap(); sleep(4); shot("then-discover")
        at(0.38, 0.944).tap(); sleep(2); shot("then-library")
        at(0.13, 0.944).tap(); sleep(2)
        at(0.5, 0.35).tap(); sleep(6); shot("title")
        tap("Play", wait: 3); sleep(2); shot("play-message")
    }
}
