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

    private func bar(_ x: CGFloat) { at(x, 0.944).tap(); sleep(2) }

    /// Into a show and back, from the big card and from a poster, and the
    /// bar on the way down and up.
    func test1Moves() {
        open(); shot("discover")
        at(0.5, 0.35).tap(); sleep(3); shot("show"); tree("tree-show")
        at(0.005, 0.5).press(forDuration: 0.05, thenDragTo: at(0.9, 0.52)); sleep(2); shot("swiped-back")
        at(0.5, 0.35).tap(); sleep(3)
        at(0.09, 0.09).tap(); sleep(2); shot("button-back")
        drag(0.75, 0.35); sleep(2); shot("split")
        drag(0.4, 0.5); sleep(1); shot("whole")
        drag(0.75, 0.35); sleep(1); shot("split-again")
        at(0.5, 0.4).press(forDuration: 0.05, thenDragTo: at(0.5, 0.7), withVelocity: 1800, thenHoldForDuration: 0)
        sleep(1); shot("whole-again")
        drag(0.75, 0.35); sleep(1); at(0.12, 0.944).tap(); sleep(1); shot("tapped-circle")
        drag(0.75, 0.35); sleep(2); shot("posters")
        at(0.2, 0.66).tap(); sleep(3); shot("poster-show")
        at(0.09, 0.09).tap(); sleep(2); shot("poster-back")
        at(0.6, 0.66).tap(); sleep(3)
        at(0.005, 0.5).press(forDuration: 0.05, thenDragTo: at(0.7, 0.55)); sleep(2); shot("poster-swiped")
    }

    func test2Library() {
        n = 20; open()
        bar(0.38); shot("library-empty")
        bar(0.13)
        tap("Library: Not in library"); sleep(1); shot("plus-menu")
        tap("Watching", wait: 3, exact: true, last: true); sleep(2)
        at(0.8, 0.35).press(forDuration: 0.05, thenDragTo: at(0.2, 0.35)); sleep(2)
        tap("Library: Not in library"); sleep(1)
        tap("Plan to watch", wait: 3, exact: true, last: true); sleep(2); shot("added")
        bar(0.38); shot("library-grid"); tree("tree-library")
        tap("Watching,"); sleep(1); shot("library-watching")
        tap("Library options"); sleep(1); shot("library-menu")
        tap("Grid", wait: 3, exact: true, last: true); sleep(2); shot("library-as-grid")
        tap("Manage"); sleep(1); shot("grid-row-menu")
        at(0.5, 0.75).tap(); sleep(1); shot("menu-closed")
        tap("Library options"); sleep(1)
        tap("List", wait: 3, exact: true, last: true); sleep(2); shot("library-list")
        tap("Manage"); sleep(1); shot("row-menu")
        tap("Watched", wait: 3, exact: true, last: true); sleep(2); shot("moved")
        bar(0.13); bar(0.38); shot("kept")
        tap("All,"); sleep(1)
        tap("Library options"); sleep(1)
        tap("Title", wait: 3, exact: true, last: true); sleep(1); shot("by-title")
        tap("Search library"); sleep(2); shot("library-search")
        app.typeText("zzz"); sleep(1); shot("library-none")
        tap("Close search"); sleep(1); shot("library-closed")
    }

    func test3Settings() {
        n = 50; open(); settings(); shot("settings")
        drag(0.7, 0.3); sleep(1); shot("settings-end")
        tap("All settings"); sleep(2); shot("all-settings")
        tap("Interface"); sleep(2); shot("interface"); tree("tree-interface")
        at(0.09, 0.09).tap(); sleep(1); at(0.09, 0.09).tap(); sleep(2); shot("settings-back")
        tap("Playback"); sleep(2); tap("Upscaling", wait: 3); sleep(2); shot("upscaling")
        at(0.09, 0.12).tap(); sleep(2); shot("back-to-playback")
        at(0.005, 0.5).press(forDuration: 0.05, thenDragTo: at(0.7, 0.52)); sleep(2); shot("back-to-settings")
    }

    func test4Search() {
        n = 70; open()
        at(0.879, 0.944).tap(); sleep(2); shot("search")
        tap("Search titles"); sleep(2)
        app.typeText("frieren\n"); sleep(6); shot("search-results"); tree("tree-search")
        at(0.5, 0.35).tap(); sleep(3); shot("result-show")
        at(0.09, 0.09).tap(); sleep(2); shot("result-back")
    }

    /// The last look before a version goes out.
    func test5Last() {
        open(); shot("discover")
        at(0.5, 0.35).tap(); sleep(3); shot("show")
        at(0.005, 0.5).press(forDuration: 0.05, thenDragTo: at(0.35, 0.51), withVelocity: 160, thenHoldForDuration: 1)
        sleep(2); shot("after-slow-swipe")
        at(0.09, 0.09).tap(); sleep(2); shot("back")
        tap("Library: Not in library"); sleep(1)
        tap("Watching", wait: 3, exact: true, last: true); sleep(2)
        bar(0.38); shot("library")
        tap("Manage"); sleep(1); shot("row-menu")
        at(0.2, 0.7).tap(); sleep(1); shot("menu-closed")
        settings(); drag(0.7, 0.3); sleep(1)
        tap("All settings"); sleep(2); shot("all-settings")
        tap("Interface"); sleep(2); shot("interface")
        at(0.005, 0.5).press(forDuration: 0.05, thenDragTo: at(0.7, 0.52)); sleep(2); shot("all-settings-again")
        drag(0.35, 0.7); sleep(1); shot("bar-whole")
        at(0.09, 0.09).tap(); sleep(2); shot("settings")
    }
}
