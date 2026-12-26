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
    /// Taps by position, so an element that goes away in between is only a
    /// missed tap, not the end of the test.
    @discardableResult
    private func tap(_ label: String, wait: Double = 6, exact: Bool = false, last: Bool = false) -> Bool {
        let all = app.descendants(matching: .any)
            .matching(NSPredicate(format: exact ? "label == %@" : "label BEGINSWITH %@", label))
        guard all.firstMatch.waitForExistence(timeout: wait) else {
            shot("missing-\(label)")
            return false
        }
        let e = last ? all.element(boundBy: max(0, all.count - 1)) : all.firstMatch
        guard let f = try? e.snapshot().frame else {
            shot("gone-\(label)")
            return false
        }
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: f.midX, dy: f.midY)).tap()
        return true
    }

    private func tree(_ name: String) {
        let t = XCTAttachment(string: app.debugDescription)
        t.name = name; t.lifetime = .keepAlways; add(t)
    }

    private func settings() { at(0.62, 0.944).tap(); sleep(2) }
    private func open() {
        continueAfterFailure = true
        app.launch(); sleep(7)
        if tap("Agree and continue", wait: 3) {
            sleep(2); tap("Get started"); sleep(2); tap("Skip", exact: true); sleep(9)
        }
    }

    func test1Start() {
        open(); settings()
        at(0.92, 0.1).tap(); sleep(2)
        tap("Interface"); sleep(2); tap("Start screen"); sleep(1); shot("start-menu")
        tap("Library", wait: 3, exact: true, last: true); sleep(1); shot("start-chosen"); tree("tree-interface")
        app.terminate(); app.launch(); sleep(8); shot("starts-on-library")
        at(0.13, 0.944).tap(); sleep(4); shot("then-discover")
        at(0.38, 0.944).tap(); sleep(2); shot("then-library")
        at(0.38, 0.944).tap(); sleep(2); shot("library-again")
    }

    func test2Light() {
        n = 10; open(); settings()
        tap("Appearance"); sleep(2)
        tap("Theme", wait: 3); sleep(1); tap("Light", wait: 3, exact: true); sleep(3); shot("light")
        tap("Theme", wait: 3); sleep(1); tap("Dark", wait: 3, exact: true); sleep(3); shot("dark")
    }

    func test3Typing() {
        n = 20; open(); settings()
        tap("Sync and backup"); sleep(2)
        tap("WebDAV", wait: 3); sleep(2); shot("webdav"); tree("tree-webdav")
        tap("Connect your cloud storage"); sleep(2); shot("server")
        tap("Server address"); sleep(3); shot("keyboard")
        app.typeText("https://example.com/dav"); sleep(1); shot("typed")
    }

    func test4Code() {
        n = 30; open(); settings()
        tap("Appearance"); sleep(2); tap("Custom"); sleep(3)
        tap("Colour code"); sleep(3); shot("picker-typing")
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8) + "30D5C8")
        sleep(1); shot("picker-typed")
        tap("Use colour"); sleep(3); shot("picked-by-code")
        at(0.879, 0.944).tap(); sleep(2); shot("search")
        app.typeText("frieren\n"); sleep(5); shot("search-results")
    }
}
