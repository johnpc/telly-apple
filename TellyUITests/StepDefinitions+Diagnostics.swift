import XCTest
import CoreGraphics

/// Diagnostics steps: the wizard's typed load-failure line, the per-playlist
/// "Test playlist" sheet in Settings, and the live player's stream-info card
/// (opened from the quick-bar — a long press on touch, MENU + LEFT/RIGHT + OK on
/// the remote). Anchored on accessibility identifiers, never on wording that
/// depends on the network.
extension StepDefinitions {
    static func registerDiagnostics(_ r: StepRegistry) {
        r.define("I choose the M3U playlist type") { w in w.activate(w.app.buttons["M3U playlist"]) }
        r.define("I enter the playlist URL \"([^\"]+)\"") { w in
            let field = w.app.textFields.firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: medium), "URL field missing")
            field.tap()
            field.typeText(w.capture())
            w.activate(w.app.buttons["Next"])
        }
        r.define("I should see the load failure \"([^\"]+)\"") { w in
            let line = w.app.staticTexts["wizard.loadFailure"]
            XCTAssertTrue(line.waitForExistence(timeout: 40), "The URL step should name the failure")
            XCTAssertTrue(line.label.contains(w.capture()), "Unexpected failure line: \(line.label)")
        }
        r.define("I open the playlist \"([^\"]+)\"") { w in
            let row = w.app.buttons[w.capture()].firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: medium), "Playlist row missing")
            w.activate(row)
            XCTAssertTrue(w.sees("Playlist"), "Expected the playlist detail pane")
        }
        r.define("I test the playlist") { w in
            let button = w.app.buttons["playlist.test"]
            XCTAssertTrue(button.waitForExistence(timeout: medium), "Test Playlist missing")
            w.activate(button)
        }
        r.define("I should see the diagnostics result \"([^\"]+)\"") { w in
            let value = w.app.staticTexts[w.capture()]
            XCTAssertTrue(value.waitForExistence(timeout: medium), "Diagnostics result row missing")
        }
        r.define("I should see the diagnostics report") { w in
            let report = w.app.staticTexts.containing(
                NSPredicate(format: "label BEGINSWITH %@", "Telly diagnostics report")).firstMatch
            XCTAssertTrue(report.waitForExistence(timeout: medium), "The report text should render")
        }
        r.define("I open the quick bar") { w in
            #if os(tvOS)
            w.press(.menu)
            #else
            w.app.otherElements["player.surface"]
                .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).press(forDuration: 1.0)
            #endif
            XCTAssertTrue(w.app.buttons["quickbar.multiview"].waitForExistence(timeout: short),
                          "The quick bar should be up")
        }
        r.define("I choose the quick-bar slot \"([^\"]+)\"") { w in
            let name = w.capture()
            #if os(tvOS)
            // The key layer owns focus: walk the model's slot focus with RIGHT until
            // the named slot is highlighted (bounded by the slot count), then OK.
            let slots = QuickBarSlots.order
            let steps = (slots.firstIndex(of: name) ?? 0) - (slots.firstIndex(of: "Multiview") ?? 0)
            w.press(steps >= 0 ? .right : .left, times: abs(steps))
            w.press(.select)
            #else
            let slot = w.app.buttons.matching(NSPredicate(format: "label == %@", name)).firstMatch
            XCTAssertTrue(slot.waitForExistence(timeout: short), "Quick-bar slot “\(name)” missing")
            // A compact iPhone scrolls the bar; bring a trailing slot into view first.
            for _ in 0..<3 where !slot.isHittable { w.app.scrollViews.firstMatch.swipeLeft(); w.settle(0.3) }
            w.activate(slot)
            #endif
        }
        r.define("I should see the stream info overlay") { w in
            XCTAssertTrue(w.app.otherElements["player.streamInfo"].waitForExistence(timeout: medium),
                          "The stream-info card should be up")
        }
        r.define("I dismiss the overlay") { w in
            #if os(tvOS)
            w.press(.menu)
            #else
            // Tap high on the stage: a card is bottom-anchored, and the stage's own
            // drag gesture turns the tap into BACK wherever it lands.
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

/// The quick-bar slot order as the user sees it (mirrors `QuickBarAction`), so
/// the remote walk can count LEFT/RIGHT presses from the default Multiview focus.
enum QuickBarSlots {
    static let order = ["Search", "Channels list", "Recordings", "Multiview", "Picture-in-picture",
                        "Video track", "Audio track", "Latency", "Subtitles", "Stream info"]
}
