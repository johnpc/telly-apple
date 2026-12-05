import Testing
@testable import Telly

/// `PlayerState` equality — documents intent and keeps the enum referenced.
struct PlayerStateTests {
    @Test func errorEqualityComparesTheMessage() {
        #expect(PlayerState.error("x") == PlayerState.error("x"))
        #expect(PlayerState.error("x") != PlayerState.error("y"))
    }

    @Test func distinctCasesAreNotEqual() {
        #expect(PlayerState.playing != PlayerState.buffering)
        #expect(PlayerState.idle != PlayerState.ended)
        #expect(PlayerState.reconnecting(ReconnectAttempt(number: 1, total: 4)) != PlayerState.playing)
    }

    @Test func labelsAreStableAccessibilityAnchors() {
        #expect(PlayerState.playing.label == "playing")
        #expect(PlayerState.reconnecting(ReconnectAttempt(number: 2, total: 4)).label == "reconnecting 2/4")
        #expect(PlayerState.error("Connection lost").label == "error")
        #expect(PlayerState.reconnecting(ReconnectAttempt(number: 1, total: 4)).isReconnecting)
        #expect(!PlayerState.buffering.isReconnecting)
    }
}
