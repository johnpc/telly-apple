import Foundation
import Network

/// One accepted socket: reads the request head, asks the router for a plan and
/// hands the plan to a ``FixtureStreamer`` on its own thread (pacing blocks, and
/// the listener's queue must keep accepting the player's next connection).
final class FixtureConnection {
    private let connection: NWConnection
    private let router: FixtureRouter
    private let queue: DispatchQueue
    private var buffer = Data()

    init(_ connection: NWConnection, router: FixtureRouter, queue: DispatchQueue) {
        self.connection = connection
        self.router = router
        self.queue = queue
    }

    func start() {
        connection.start(queue: queue)
        receive()
    }

    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [self] data, _, complete, error in
            if let data { buffer.append(data) }
            if let request = FixtureRequest.parse(buffer) {
                let plan = router.plan(for: request)
                let writer = FixtureWriter(connection)
                Thread { FixtureStreamer(writer: writer, source: self.router.source).run(plan) }.start()
                return
            }
            if complete || error != nil { connection.cancel(); return }
            receive()
        }
    }
}

/// Blocking writes over an `NWConnection`, so the streamer can pace with plain
/// sleeps: `write` returns once the bytes are handed to the transport (false once
/// the peer is gone), `close` sends FIN, `abort` an RST, `holdOpen` keeps a dead
/// connection up until the client gives up on it.
final class FixtureWriter {
    private let connection: NWConnection

    init(_ connection: NWConnection) { self.connection = connection }

    @discardableResult
    func write(_ data: Data) -> Bool {
        let done = DispatchSemaphore(value: 0)
        var delivered = false
        connection.send(content: data, completion: .contentProcessed { error in
            delivered = error == nil
            done.signal()
        })
        done.wait()
        return delivered
    }

    /// A clean end of stream (`drop`, and every finished response).
    func close() {
        connection.send(content: nil, contentContext: .finalMessage, isComplete: true,
                        completion: .contentProcessed { [connection] _ in connection.cancel() })
    }

    /// A TCP reset (`reset`): abort without the pending sends or a FIN.
    func abort() { connection.forceCancel() }

    /// `dead`: never send a body byte; tear down only once the peer closes.
    func holdOpen() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1) { [connection] _, _, complete, error in
            if complete || error != nil { connection.cancel() } else { self.holdOpen() }
        }
    }
}
