import XCTest
@testable import Basecamp
@testable import BasecampSDKCore
#if canImport(Network)
import Network
#endif

/// SPEC §14 "Hop Transports": download hop 2 is bounded by the configured
/// timeout as a no-progress bound, not a whole-request cap. Both cases run the
/// transport the SDK builds by default (`URLSessionTransport()`, whose hop 2 is
/// `SignedDownloadTransport.shared`) against real loopback sockets: a storage
/// host that reads the request and never answers fails within about the bound,
/// and one that dribbles a body slower in total than the bound, but never idle
/// for it, succeeds. `URLRequest.timeoutInterval` is documented as an idle
/// timer reset on load activity; these tests are the evidence that it is one.
final class DownloadHopTimeoutTests: XCTestCase {
    #if canImport(Network)
    private static let bound: TimeInterval = 1
    private static let signedPath = "/signed/file.bin?X-Amz-Signature=SECRET"

    private func account(redirectingTo storage: StorageServer) async throws -> (AccountClient, LocalHTTPServer) {
        let location = "http://127.0.0.1:\(storage.port)\(Self.signedPath)"
        let api = try await LocalHTTPServer(respond: { _, _ in .redirect(location) })
        let account = BasecampClient(
            tokenProvider: StaticTokenProvider("sdk-token"), userAgent: "test-suite",
            config: BasecampConfig(
                baseURL: "http://127.0.0.1:\(api.port)", enableRetry: false, timeoutInterval: Self.bound)
        ).forAccount("999999999")
        return (account, api)
    }

    private static let source = "https://3.basecampapi.com/999999999/blobs/abc/download/file.bin"

    func testAStorageHostThatNeverAnswersFailsWithinTheBound() async throws {
        let storage = try await StorageServer(mode: .silent)
        defer { storage.stop() }
        let (account, api) = try await account(redirectingTo: storage)
        defer { api.stop() }

        let started = ContinuousClock.now
        var caught: (any Error)?
        do {
            _ = try await account.downloadURL(Self.source)
        } catch {
            caught = error
        }
        let elapsed = (ContinuousClock.now - started) / .seconds(1)

        let error = try XCTUnwrap(caught, "a silent storage host must fail the download")
        guard case .network(_, let cause)? = error as? BasecampError else {
            return XCTFail("expected network, got \(error)")
        }
        XCTAssertNil(cause)
        XCTAssertGreaterThanOrEqual(elapsed, Self.bound * 0.8, "it failed before the bound could have fired")
        XCTAssertLessThan(elapsed, Self.bound * 10, "hop 2 waited far past its bound")
        XCTAssertEqual(storage.requestLines, ["GET \(Self.signedPath) HTTP/1.1"],
                       "the storage host got the signed request, verbatim, and then went silent")
        XCTAssertEqual(storage.connections, 1, "hop 2 is never retried")
        for text in ["\(error)", String(reflecting: error), error.localizedDescription] {
            XCTAssertFalse(text.contains("SECRET"), text)
        }
    }

    func testASlowButProgressingBodyIsNotCutOff() async throws {
        let chunks = (0..<15).map { Data(String(format: "chunk-%02d;", $0).utf8) }
        let body = chunks.reduce(Data(), +)
        let storage = try await StorageServer(mode: .dribble(chunks, gap: Self.bound / 5))
        defer { storage.stop() }
        let (account, api) = try await account(redirectingTo: storage)
        defer { api.stop() }

        let started = ContinuousClock.now
        let result = try await account.downloadURL(Self.source)
        let elapsed = (ContinuousClock.now - started) / .seconds(1)

        XCTAssertEqual(result.body, body)
        XCTAssertGreaterThan(elapsed, Self.bound * 2, "the body should have taken longer than the bound in total")
        XCTAssertEqual(storage.connections, 1)
    }
    #endif
}

#if canImport(Network)
/// A loopback HTTP/1.1 storage host. Every connection is held until `stop()`
/// (a released NWConnection cancels, which would end the silent case early)
/// and counted; once a request head arrives it either stays silent or sends
/// headers and then the body in chunks `gap` apart.
private final class StorageServer: @unchecked Sendable {
    enum Mode {
        case silent
        case dribble([Data], gap: TimeInterval)
    }

    private let listener: NWListener
    private let mode: Mode
    private let queue = DispatchQueue(label: "StorageServer")
    private let lock = NSLock()
    private var held: [NWConnection] = []
    private var lines: [String] = []

    var port: UInt16 { listener.port?.rawValue ?? 0 }
    var connections: Int { lock.withLock { held.count } }
    var requestLines: [String] { lock.withLock { lines } }

    init(mode: Mode) async throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        self.mode = mode
        listener.newConnectionHandler = { [weak self] connection in self?.serve(connection) }
        let ready = ReadyOnce()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready: ready.run { continuation.resume() }
                case .failed(let error): ready.run { continuation.resume(throwing: error) }
                default: break
                }
            }
            listener.start(queue: queue)
        }
    }

    func stop() {
        listener.cancel()
        lock.withLock { held }.forEach { $0.cancel() }
    }

    private func serve(_ connection: NWConnection) {
        lock.withLock { held.append(connection) }
        connection.start(queue: queue)
        read(connection, buffer: Data())
    }

    private func read(_ connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] chunk, _, done, error in
            guard let self else { return }
            let buffer = buffer + (chunk ?? Data())
            guard let end = buffer.range(of: Data("\r\n\r\n".utf8)) else {
                if !(done || error != nil) { self.read(connection, buffer: buffer) }
                return
            }
            let head = String(decoding: buffer[..<end.lowerBound], as: UTF8.self)
            let line = head.components(separatedBy: "\r\n").first ?? ""
            self.lock.withLock { self.lines.append(line) }
            self.respond(on: connection)
        }
    }

    private func respond(on connection: NWConnection) {
        guard case .dribble(let chunks, let gap) = mode else { return }
        let length = chunks.reduce(0) { $0 + $1.count }
        let head = "HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\n"
            + "Content-Length: \(length)\r\nConnection: close\r\n\r\n"
        connection.send(content: Data(head.utf8), completion: .contentProcessed { _ in })
        for (index, chunk) in chunks.enumerated() {
            queue.asyncAfter(deadline: .now() + gap * Double(index + 1)) {
                connection.send(content: chunk, completion: .contentProcessed { _ in })
            }
        }
    }
}

private final class ReadyOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false
    func run(_ body: () -> Void) {
        let first = lock.withLock { () -> Bool in defer { done = true }; return !done }
        if first { body() }
    }
}
#endif
