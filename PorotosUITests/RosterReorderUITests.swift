import XCTest

/// Drives the New Match screen in a real (simulated) app: the seats must reorder by dragging.
/// Needs a DEBUG build, which has the `-seedDemoData` / `-demoScreen` launch arguments.
@MainActor
final class RosterReorderUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(screen: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-seedDemoData", "-demoScreen", screen]
        app.launch()
        return app
    }

    /// The seat rows ("Name, turno N"), in the order they are on screen.
    private func seatRows(in app: XCUIApplication) -> [XCUIElement] {
        let rows = app.descendants(matching: .any).matching(NSPredicate(format: "label MATCHES %@", ".+, turno [0-9]+"))
        return rows.allElementsBoundByIndex
            .filter { $0.frame.width > 100 }  // The drag handles carry the same label.
            .sorted { $0.frame.minY < $1.frame.minY }
    }

    /// A row of the "Cambiar el orden" sheet (its value says "Lugar N de M"; the Match behind has the same names).
    private func place(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label == %@ AND value BEGINSWITH 'Lugar'", name)).firstMatch
    }

    private func seatNames(in app: XCUIApplication) -> [String] {
        seatRows(in: app).map { $0.label.components(separatedBy: ",")[0] }
    }

    /// The New Match screen of Generala opens with the last Match's four Players seated.
    func testDraggingTheLastSeatToTheTopReordersTheTurns() throws {
        let app = launch(screen: "new-generala")
        XCTAssertTrue(app.navigationBars["Generala"].waitForExistence(timeout: 10))
        let before = seatNames(in: app)
        XCTAssertGreaterThanOrEqual(before.count, 3)

        // The system's drag handle is its own element, at the trailing edge of the row.
        let handles = app.descendants(matching: .any).matching(NSPredicate(format: "label MATCHES %@", ".+, turno [0-9]+"))
            .allElementsBoundByIndex.filter { $0.frame.width <= 100 }.sorted { $0.frame.minY < $1.frame.minY }
        XCTAssertEqual(handles.count, before.count)
        let handle = handles[handles.count - 1].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let top = handles[0].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
        handle.press(forDuration: 0.6, thenDragTo: top)

        let expected = [before[before.count - 1]] + before.dropLast()
        let moved = NSPredicate { _, _ in self.seatNames(in: app) == expected }
        wait(for: [expectation(for: moved, evaluatedWith: nil)], timeout: 5)
        XCTAssertEqual(seatNames(in: app), expected)
    }

    /// In Pairs, the "Pasar a ..." menu of a seat moves it to the other pair (as the accessibility action does).
    func testContextMenuMovesAPlayerToTheOtherPair() throws {
        let app = launch(screen: "new-burako")
        XCTAssertTrue(app.navigationBars["Burako"].waitForExistence(timeout: 10))
        let nico = app.descendants(matching: .any)["Nico, Pareja 1"]
        XCTAssertTrue(nico.waitForExistence(timeout: 5))
        // The menu button is hidden from VoiceOver (the row has the actions), so tap it by position.
        nico.coordinate(withNormalizedOffset: CGVector(dx: 0.64, dy: 0.5)).tap()
        let move = app.buttons["Pasar a Pareja 2"]
        XCTAssertTrue(move.waitForExistence(timeout: 5))
        move.tap()
        XCTAssertTrue(app.descendants(matching: .any)["Nico, Pareja 2"].waitForExistence(timeout: 5))
    }

    /// "Cambiar el orden" in a running Match: the sheet reorders by dragging too.
    func testReorderSheetOfARunningMatchReordersByDragging() throws {
        let app = launch(screen: "generala")
        let more = app.buttons["Más"]
        XCTAssertTrue(more.waitForExistence(timeout: 10))
        more.tap()
        app.buttons["Cambiar el orden"].tap()
        XCTAssertTrue(app.navigationBars["Cambiar el orden"].waitForExistence(timeout: 5))

        let first = place("Marcos", in: app)
        XCTAssertEqual(first.value as? String, "Lugar 1 de 4")
        // Drag Fede (3rd) by its handle above Marcos (1st).
        let handle = app.buttons["Reordenar Fede"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let top = app.buttons["Reordenar Marcos"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
        handle.press(forDuration: 0.6, thenDragTo: top)
        let moved = NSPredicate { _, _ in (self.place("Fede", in: app).value as? String) == "Lugar 1 de 4" }
        wait(for: [expectation(for: moved, evaluatedWith: nil)], timeout: 5)
        XCTAssertEqual(place("Marcos", in: app).value as? String, "Lugar 2 de 4")
    }
}
