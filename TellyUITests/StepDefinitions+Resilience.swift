import XCTest

/// Stream-resilience steps (contract vocabulary, `stream-resilience.feature`).
/// The Given step brings up the in-bundle ``FixtureServer`` and relaunches the app
/// seeded with ONE channel per container through the scenario's fault profile;
/// every assertion reads the stage's `player.state` beacon or a chrome element by
/// identifier — never the picture — with a bounded poll, never a fixed sleep.
extension StepDefinitions {
    static func registerResilience(_ r: StepRegistry) {
        r.define("the channel \"([^\"]+)\" streams through the \"([^\"]+)\" fault profile") { w in
            let channel = w.capture(0), profile = w.capture(1)
            let server = FixtureServer.shared
            do { try server.start() } catch { XCTFail("The fixture server should listen on a loopback port: \(error)") }
            server.state.reset()
            w.relaunch(arguments: ["-tellySeedIffy", server.baseUrl, "-tellyIffyProfile", profile])
            XCTAssertTrue(w.sees("Channels"), "The iffy seed should land on the channel list")
            XCTAssertTrue(w.app.staticTexts[channel].waitForExistence(timeout: medium), "“\(channel)” should be listed")
        }
        r.define("I tune to \"([^\"]+)\"") { w in w.openChannel(w.capture()) }
        r.define("playback starts within (\\d+) seconds") { w in
            XCTAssertTrue(w.playerState(becomes: "playing", within: w.seconds()), "Playback should start — \(w.fixtureSeen)")
        }
        r.define("playback resumes within (\\d+) seconds") { w in
            XCTAssertTrue(w.playerState(becomes: "playing", within: w.seconds()), "Playback should resume — \(w.fixtureSeen)")
        }
        r.define("the player shows \"Reconnecting\" within (\\d+) seconds") { w in
            let pill = w.app.descendants(matching: .any)["player.reconnecting"]
            XCTAssertTrue(w.eventually(within: w.seconds()) { pill.exists }, "The Reconnecting pill should show — \(w.fixtureSeen)")
        }
        r.define("the player never shows \"Reconnecting\" for (\\d+) seconds") { w in
            let pill = w.app.descendants(matching: .any)["player.reconnecting"]
            let error = w.app.descendants(matching: .any)["player.error"]
            XCTAssertFalse(w.eventually(within: w.seconds()) { pill.exists || error.exists },
                           "A stall the buffer absorbs must not reconnect — \(w.fixtureSeen)")
        }
        r.define("the player shows no error for (\\d+) seconds") { w in
            let error = w.app.descendants(matching: .any)["player.error"]
            XCTAssertFalse(w.eventually(within: w.seconds()) { error.exists }, "The stream must not hard-fail — \(w.fixtureSeen)")
        }
        r.define("the player shows \"([^\"]+)\" with a Retry action within (\\d+) seconds") { w in
            let message = w.capture(0)
            let error = w.app.descendants(matching: .any)["player.error"]
            XCTAssertTrue(w.eventually(within: w.seconds(1)) { error.exists },
                          "The error card should show (state \(w.playerStateLabel)) — \(w.fixtureSeen)")
            XCTAssertEqual(error.label, message)
            XCTAssertTrue(w.app.descendants(matching: .any)["player.retry"].exists, "Retry should be offered")
        }
        r.define("I choose Retry") { w in
            #if os(tvOS)
            w.press(.select)      // the stage's key layer owns focus; OK is the Retry pill's action
            #else
            w.activate(w.app.buttons["player.retry"])
            #endif
        }
    }
}

extension GherkinWorld {
    /// What the fixture server has been asked for since the scenario's reset.
    var fixtureSeen: String { "fixture saw: \(FixtureServer.shared.state.summary)" }

    /// The stage's `player.state` beacon label right now ("" when absent).
    var playerStateLabel: String {
        let beacon = app.descendants(matching: .any)["player.state"]
        return beacon.exists ? beacon.label : ""
    }

    /// The `(\d+)` capture at `index` as a timeout.
    func seconds(_ index: Int = 0) -> TimeInterval { TimeInterval(capture(index)) ?? 0 }

    /// Polls the stage's `player.state` beacon until its label is `label`.
    func playerState(becomes label: String, within seconds: TimeInterval) -> Bool {
        let beacon = app.descendants(matching: .any)["player.state"]
        return eventually(within: seconds) { beacon.exists && beacon.label == label }
    }

    /// Terminates and relaunches with exactly `arguments` (a `-telly…` launch wipes state first).
    func relaunch(arguments: [String]) {
        app.terminate()
        app.launchArguments = arguments
        app.launch()
    }

    /// Opens a channel from the list the way the platform does (shared by
    /// "I open the channel" and the contract's "I tune to").
    func openChannel(_ name: String) {
        lastOpenedChannel = name
        #if os(tvOS)
        // tvOS rows are focusable buttons labelled "<number>, <name>, <group>".
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", ", \(name), ")).firstMatch
        #else
        let row = app.staticTexts[name]
        #endif
        XCTAssertTrue(row.waitForExistence(timeout: StepDefinitions.medium), "Channel “\(name)” should be listed")
        activate(row)
    }
}
