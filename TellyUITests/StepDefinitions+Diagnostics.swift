import XCTest
import CoreGraphics

/// Diagnostics steps: the wizard's typed load-failure line, the per-playlist
/// "Test playlist" sheet in Settings, and the live player's stream-info card —
/// reached from the quick-bar, which a long press (touch) or a long Select
/// (remote) opens, after which the slot is tapped / walked onto by the focus
/// engine. Anchored on accessibility identifiers and on the typed failure's own
/// wording, never on anything the network decides.
extension StepDefinitions {
    static func registerDiagnostics(_ r: StepRegistry) {
        r.define("I choose the M3U playlist type") { w in w.activate(w.app.buttons["M3U playlist"]) }
        r.define("I enter the playlist URL \"([^\"]+)\"") { w in
            let field = w.app.textFields.firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: medium), "URL field missing")
            #if !os(tvOS)
            w.activate(field)       // Apple TV's field already holds keyboard focus
            #endif
            field.typeText(w.capture())
            w.activate(w.app.buttons["Next"])
        }
        r.define("I should see the load failure \"([^\"]+)\"") { w in
            let line = w.app.staticTexts["wizard.loadFailure"]
            XCTAssertTrue(line.waitForExistence(timeout: 40), "The URL step should name the failure")
            XCTAssertTrue(line.label.contains(w.capture()), "Unexpected failure line: \(line.label)")
        }
        r.define("I open the playlist \"([^\"]+)\"") { w in
            let name = w.capture()
            let row = w.formRow(id: "playlists.row.\(name)", label: name)
            XCTAssertTrue(row.waitForExistence(timeout: medium), "Playlist row “\(name)” missing")
            w.activate(row)
            XCTAssertTrue(w.sees("Playlist"), "Expected the playlist detail pane")
        }
        r.define("I test the playlist") { w in
            let button = w.formRow(id: "playlist.test", label: "Test Playlist")
            XCTAssertTrue(button.waitForExistence(timeout: medium), "Test Playlist missing")
            w.scrollIntoView(button)
            w.activate(button)
        }
        r.define("I should see the diagnostics result \"([^\"]+)\"") { w in
            let row = w.app.descendants(matching: .any)["diagnostics.result"]
            XCTAssertTrue(row.waitForExistence(timeout: medium), "Diagnostics result row missing")
            XCTAssertTrue(row.label.contains(w.capture()), "Unexpected result row: \(row.label)")
        }
        r.define("I should see the diagnostics report") { w in
            let report = w.app.staticTexts.containing(
                NSPredicate(format: "label BEGINSWITH %@", "Telly diagnostics report")).firstMatch
            XCTAssertTrue(report.waitForExistence(timeout: medium), "The report text should render")
        }
        r.define("I open the quick bar") { w in
            #if os(tvOS)
            // A long Select is the remote's long-OK (MENU is BACK on Apple TV).
            XCUIRemote.shared.press(.select, forDuration: 1.2)
            w.settle(0.6)
            #else
            w.app.otherElements["player.surface"]
                .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).press(forDuration: 1.0)
            #endif
            XCTAssertTrue(w.app.buttons["quickbar.multiview"].waitForExistence(timeout: short),
                          "The quick bar should be up")
        }
        r.define("I choose the quick-bar slot \"([^\"]+)\"") { w in
            let name = w.capture()
            let slot = w.app.buttons.matching(NSPredicate(format: "label == %@", name)).firstMatch
            XCTAssertTrue(slot.waitForExistence(timeout: short), "Quick-bar slot “\(name)” missing")
            #if os(tvOS)
            // The stage's key layer keeps the native focus (it swallows every arrow),
            // so the bar's cursor is walked with LEFT/RIGHT from its Multiview start
            // and run with Select — the guide grid's cell cursor works the same way.
            let steps = (QuickBarSlots.order.firstIndex(of: name) ?? 0)
                - (QuickBarSlots.order.firstIndex(of: "Multiview") ?? 0)
            w.press(steps >= 0 ? .right : .left, times: abs(steps))
            w.press(.select)
            #else
            // A compact iPhone scrolls the bar; bring a trailing slot into view first.
            for _ in 0..<4 where !slot.isHittable { w.app.scrollViews.firstMatch.swipeLeft(); w.settle(0.3) }
            w.activate(slot)
            #endif
        }
        r.define("I should see the stream info overlay") { w in
            XCTAssertTrue(w.app.otherElements["player.streamInfo"].waitForExistence(timeout: medium),
                          "The stream-info card should be up")
        }
        r.define("I dismiss the overlay") { w in
            #if os(tvOS)
            w.press(.menu)      // BACK pops the pushed card back to the quick-bar
            #else
            // Tap high on the stage: the cards are bottom-anchored, so a tap up
            // there reaches the touch layer, which turns it into BACK.
            w.app.otherElements["player.surface"]
                .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
            #endif
        }
        r.define("the stream info overlay should be gone") { w in
            let card = w.app.otherElements["player.streamInfo"]
            XCTAssertTrue(w.eventually(within: 5) { !card.exists }, "BACK should pop the stream-info card")
        }
    }
}

extension GherkinWorld {
    /// A row inside a `Form`. tvOS wraps each row in a focusable Cell and leaves
    /// the identified Button inside it with a ZERO frame, which the focus walk
    /// cannot steer toward — so match the cell by its label there, and the
    /// accessibility identifier (a tap target) on the touch platforms.
    func formRow(id: String, label: String) -> XCUIElement {
        #if os(tvOS)
        return app.cells.matching(NSPredicate(format: "label == %@", label)).firstMatch
        #else
        return app.buttons[id]
        #endif
    }

    /// Brings a control below the fold into view before activating it: a phone
    /// scrolls the enclosing Form, Apple TV needs nothing (walking focus onto an
    /// element scrolls it in automatically). Bounded — never a fixed sleep.
    func scrollIntoView(_ element: XCUIElement, swipes: Int = 4) {
        #if !os(tvOS)
        for _ in 0..<swipes where !element.isHittable {
            app.swipeUp()
            settle(0.3)
        }
        #endif
    }
}

/// The quick-bar slot labels in order (mirrors ``QuickBarAction``), so the remote
/// walk can count presses from the cursor's Multiview start.
enum QuickBarSlots {
    static let order = ["Search", "Channels list", "Recordings", "Multiview", "Picture-in-picture",
                        "Video track", "Audio track", "Latency", "Subtitles", "Stream info"]
}
