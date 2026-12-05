import Foundation
import Network

/// The hermetic IPTV provider the stream-resilience scenarios tune to: an HTTP
/// server inside the UI-test bundle, bound to 127.0.0.1 ONLY on a port the system
/// picks, serving the bundled `news-one.ts` through the shared fault catalog
/// (``FaultProfile``; `docs/stream-resilience.md` in telly-iffy). The port reaches
/// the app via `-tellySeedIffy http://127.0.0.1:<port>/`. One process-wide
/// instance; `state.reset()` clears the cross-connection memory (fail-first
/// counters, HLS clocks) between scenarios, like the reference server's `/reset`.
final class FixtureServer {
    static let shared = FixtureServer()

    enum StartError: Error { case notListening }

    let source = FixtureSource.bundled()
    let state = FixtureState()
    private let queue = DispatchQueue(label: "com.johncorser.telly.uitests.fixture")
    private var listener: NWListener?
    private(set) var port: UInt16 = 0

    var baseUrl: String { "http://127.0.0.1:\(port)/" }

    /// Starts listening (once) and returns when the port is known.
    func start() throws {
        guard listener == nil else { return }
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = NWEndpoint.hostPort(host: "127.0.0.1", port: .any)
        parameters.allowLocalEndpointReuse = true
        let listener = try NWListener(using: parameters)
        let ready = DispatchSemaphore(value: 0)
        listener.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready: self?.port = listener.port?.rawValue ?? 0; ready.signal()
            case .failed, .cancelled: ready.signal()
            default: break
            }
        }
        listener.newConnectionHandler = { [weak self] connection in self?.accept(connection) }
        listener.start(queue: queue)
        self.listener = listener
        _ = ready.wait(timeout: .now() + 5)
        guard port != 0 else { throw StartError.notListening }
    }

    private func accept(_ connection: NWConnection) {
        let router = FixtureRouter(source: source, state: state, baseUrl: baseUrl)
        FixtureConnection(connection, router: router, queue: queue).start()
    }
}

/// Cross-connection memory: fail-first counters, HLS playlist clocks, and the
/// request tally every assertion message carries (what the player actually asked
/// for is the first question when a scenario fails).
final class FixtureState {
    private let lock = NSLock()
    private var failed: [String: Int] = [:]
    private var hlsStarted: [String: Date] = [:]
    private var requests: [String: Int] = [:]

    func reset() {
        lock.withLock { failed = [:]; hlsStarted = [:]; requests = [:] }
    }

    func note(_ path: String) {
        lock.withLock { requests[path, default: 0] += 1 }
    }

    /// `path ×count` per distinct path, most requested first.
    var summary: String {
        lock.withLock {
            requests.sorted { $0.value > $1.value }.map { "\($0.key) ×\($0.value)" }.joined(separator: ", ")
        }
    }

    /// Whether this request for `key` is within the first `n` (and counts it).
    func shouldFail(_ key: String, n: Int) -> Bool {
        lock.withLock {
            let seen = failed[key] ?? 0
            guard seen < n else { return false }
            failed[key] = seen + 1
            return true
        }
    }

    /// Seconds since the first request for this HLS profile.
    func hlsElapsed(_ key: String, now: Date = Date()) -> TimeInterval {
        lock.withLock {
            let started = hlsStarted[key] ?? now
            hlsStarted[key] = started
            return now.timeIntervalSince(started)
        }
    }
}
