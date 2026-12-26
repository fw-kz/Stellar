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

    /// 0.8: Search, and going back by pulling down.
    func test6Search() {
        n = 100; open(); shot("discover")
        at(0.879, 0.944).tap(); sleep(5); shot("search"); tree("tree-search")
        drag(0.8, 0.3); sleep(2); shot("search-genres")
        at(0.3, 0.5).tap(); sleep(4); shot("genre")
        at(0.09, 0.09).tap(); sleep(2)
        drag(0.3, 0.8); sleep(2); shot("search-top")
        tap("Shows and films"); sleep(2); shot("keyboard")
        app.typeText("frieren"); sleep(5); shot("typed"); tree("tree-typed")
        app.typeText("\n"); sleep(2); shot("results")
        tap("Sort by"); sleep(1); shot("sort")
        tap("Rating", wait: 3, exact: true, last: true); sleep(4); shot("by-rating")
        tap("Filters"); sleep(2); shot("filters")
        tap("Fantasy", last: true); sleep(1)
        tap("Season", last: true); sleep(1); shot("season")
        tap("Back", last: true); sleep(1)
        tap("Close", last: true); sleep(5); shot("filtered")
        at(0.2, 0.5).tap(); sleep(5); shot("title")
        at(0.5, 0.3).press(forDuration: 0.05, thenDragTo: at(0.54, 0.41), withVelocity: 120, thenHoldForDuration: 0.6)
        sleep(2); shot("title-stays")
        drag(0.75, 0.4); sleep(2); drag(0.4, 0.5); sleep(2); shot("title-scrolled")
        drag(0.3, 0.8); sleep(2); drag(0.3, 0.8); sleep(3); shot("search-again")
        at(0.5, 0.3).press(forDuration: 0.05, thenDragTo: at(0.5, 0.7)); sleep(3); shot("discover-again")
        at(0.5, 0.35).tap(); sleep(4); shot("big-card")
        at(0.5, 0.3).press(forDuration: 0.05, thenDragTo: at(0.45, 0.6), withVelocity: 500, thenHoldForDuration: 0.3)
        sleep(2); shot("into-the-card")
    }

    /// The new player, with a video from the little site beside the tests.
    func test7Player() {
        n = 200; open()
        at(0.5, 0.35).tap(); sleep(5)
        tap("Play"); sleep(5); shot("sources")
        tap("Play Lab Show"); sleep(3); shot("loading")
        for _ in 0..<8 where !named("Options").exists { sleep(4); wake() }
        shot("upright"); tree("tree-upright")
        control("Options"); shot("upright-options")
        tap("Upscaling", last: true); sleep(2); shot("upright-upscaling")
        tap("Close", exact: true, last: true); sleep(2)
        for _ in 0..<3 where !wide { wake(); tap("Full screen", wait: 2, exact: true); sleep(4) }
        shot("turned"); wake(); shot("wide"); tree("tree-wide")
        // The same picture for every look.
        wake(); tap("Pause", wait: 2, exact: true); sleep(1); shot("paused")
        control("Upscaling"); shot("upscaling"); tree("tree-upscaling")
        for look in ["Natural", "Vivid", "Cinema", "Cool", "Retro"] { tap(look, wait: 2); sleep(1); shot("look-\(look)") }
        tap("Sharpen", wait: 3); sleep(3); shot("sharpen")
        beside(); shot("pane-closed")
        control("Speed"); shot("speed"); tree("tree-speed")
        tap("1.5", wait: 3); sleep(2); shot("speed-15")
        beside(); wake(); shot("speed-in-bar")
        tap("Play", wait: 2, exact: true); sleep(3)
        control("Episodes"); shot("episodes")
        tap("Show as a grid", wait: 3); sleep(1); shot("episodes-grid")
        beside(); control("Options"); shot("options"); tree("tree-options")
        beside(); sleep(4); shot("bare")
        at(0.8, 0.7).press(forDuration: 0.05, thenDragTo: at(0.8, 0.45), withVelocity: 200, thenHoldForDuration: 1); shot("volume")
        at(0.2, 0.7).press(forDuration: 0.05, thenDragTo: at(0.2, 0.5), withVelocity: 200, thenHoldForDuration: 1); shot("brightness")
        at(0.4, 0.45).press(forDuration: 0.05, thenDragTo: at(0.6, 0.45), withVelocity: 200, thenHoldForDuration: 1); shot("seek")
        sleep(2)
        for _ in 0..<3 where !named("Unlock controls").exists { wake(); tap("Lock controls", wait: 2, exact: true); sleep(1) }
        shot("locked")
        sleep(6); at(0.4, 0.3).tap(); sleep(1); shot("locked-again")
        tap("Unlock controls", wait: 3); sleep(1); shot("unlocked")
        for _ in 0..<3 where wide { wake(); tap("Back", wait: 2, exact: true); sleep(4) }
        shot("upright-again")
        wake(); tap("Back", exact: true); sleep(4); shot("title-again")
    }

    private var wide: Bool { app.frame.width > app.frame.height }

    private func named(_ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    /// Opens a pane with its button, which may go away before it is hit.
    private func control(_ label: String) {
        for _ in 0..<3 {
            wake(); tap(label, wait: 2)
            if named("Close").waitForExistence(timeout: 3) { break }
        }
        sleep(1)
    }

    /// Closes a pane with a tap next to it.
    private func beside() { at(0.2, 0.3).tap(); sleep(2) }

    /// Brings the controls back if they have gone.
    private func wake() {
        if !named("Options").exists { at(0.3, wide ? 0.3 : 0.12).tap(); usleep(700_000) }
    }
}
