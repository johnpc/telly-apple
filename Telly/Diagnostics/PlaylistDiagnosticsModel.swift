import Foundation

/// The "Test playlist" sheet's state machine: `idle` → `running` → `done`
/// carrying the gathered ``DiagnosticsInput`` (rows + report are derived from
/// it). The probe is an injected async closure, so the transitions are
/// unit-testable without a network.
@MainActor
@Observable
final class PlaylistDiagnosticsModel {
    enum Phase: Equatable {
        case idle
        case running
        case done(DiagnosticsInput)
    }

    private(set) var phase: Phase = .idle
    private let probe: (String) async -> DiagnosticsInput

    init(probe: @escaping (String) async -> DiagnosticsInput) { self.probe = probe }

    var isRunning: Bool { phase == .running }

    /// The gathered facts once the probe finished; nil before / while running.
    var result: DiagnosticsInput? {
        if case let .done(input) = phase { return input }
        return nil
    }

    /// The plain-text report for the current result ("" until there is one).
    var report: String { result.map(DiagnosticsReport.render) ?? "" }

    func run(_ url: String) async {
        phase = .running
        phase = .done(await probe(url))
    }
}
