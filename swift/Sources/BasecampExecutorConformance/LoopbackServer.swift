import Foundation
#if canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(Darwin)
import Darwin
#endif

/// A minimal HTTP/1.1 server on 127.0.0.1, over POSIX sockets so it runs the
/// same on Linux and Apple platforms with no dependency. One request per
/// connection (it always answers `Connection: close`), a thread per
/// connection, request bodies by `Content-Length` or chunked transfer coding.
final class LoopbackServer: @unchecked Sendable {
    struct Request: Sendable {
        let method: String
        /// Path and query, exactly as sent on the request line.
        let target: String
        let headers: [(name: String, value: String)]
        let body: Data

        func header(_ name: String) -> String? {
            headers.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }?.value
        }

        /// Every line of a list-valued header, joined with commas as RFC 9110
        /// §5.3 combines them: a directive may arrive on any of them.
        func combined(_ name: String) -> String? {
            let values = headers.filter { $0.name.caseInsensitiveCompare(name) == .orderedSame }.map(\.value)
            return values.isEmpty ? nil : values.joined(separator: ", ")
        }

        var path: String { String(target.split(separator: "?", maxSplits: 1).first ?? "") }
    }

    enum Reply: Sendable {
        case respond(status: Int, headers: [(String, String)], body: Data)
        /// Hold the response back for up to this many seconds, then answer
        /// with `status`, `headers` and `body` (by default a 200 of `[]`).
        /// The hold ends early on `stop()`, on `release(path:)`, or when the
        /// client closes the connection, which `closedEarly(path:)` then counts.
        /// Every connection has a thread of its own, so the server answers
        /// other requests, for any path, while it holds one.
        case hold(
            seconds: Double, status: Int = 200, headers: [(String, String)] = [("Content-Type", "application/json")],
            body: Data = Data("[]".utf8))
    }

    let port: UInt16
    private let listener: Int32
    private let handler: @Sendable (Request) -> Reply
    private let lock = NSLock()
    // Guarded by lock.
    private var received: [Request] = []
    private var closedEarlyPaths: [String] = []
    private var releasedPaths: Set<String> = []
    private var stopped = false

    init(handler: @escaping @Sendable (Request) -> Reply) throws {
        self.handler = handler
        #if os(Linux)
        let fd = socket(AF_INET, Int32(SOCK_STREAM.rawValue), 0)
        #else
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        #endif
        guard fd >= 0 else { throw ServerError("socket() failed: \(errno)") }
        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))

        var address = sockaddr_in()
        #if !os(Linux)
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        #endif
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = 0
        address.sin_addr = in_addr(s_addr: UInt32(0x7F00_0001).bigEndian)
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bound == 0, listen(fd, 64) == 0 else {
            close(fd)
            throw ServerError("bind/listen on 127.0.0.1 failed: \(errno)")
        }
        var actual = sockaddr_in()
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &actual) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &length) }
        }
        self.listener = fd
        self.port = UInt16(bigEndian: actual.sin_port)

        let thread = Thread { [self] in acceptLoop() }
        thread.start()
    }

    var baseURL: String { "http://127.0.0.1:\(port)" }

    func url(_ target: String) -> URL { URL(string: baseURL + target)! }

    /// Requests received so far, in arrival order.
    var requests: [Request] { lock.withLock { received } }

    func count(path: String) -> Int { requests.filter { $0.path == path }.count }

    /// How many held exchanges for `path` the client ended (closed or reset
    /// the connection) while the server still held their answers back.
    func closedEarly(path: String) -> Int { lock.withLock { closedEarlyPaths.filter { $0 == path }.count } }

    /// Ends every hold for `path`, now and later: each answers its 200.
    func release(path: String) { lock.withLock { _ = releasedPaths.insert(path) } }

    func stop() {
        let wasStopped = lock.withLock { () -> Bool in
            defer { stopped = true }
            return stopped
        }
        guard !wasStopped else { return }
        shutdown(listener, Int32(SHUT_RDWR))
        close(listener)
    }

    private var isStopped: Bool { lock.withLock { stopped } }

    private func acceptLoop() {
        while !isStopped {
            let connection = accept(listener, nil, nil)
            if connection < 0 {
                if isStopped { return }
                continue
            }
            #if !os(Linux)
            var yes: Int32 = 1
            setsockopt(connection, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))
            #endif
            var timeout = timeval(tv_sec: 15, tv_usec: 0)
            setsockopt(connection, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
            let thread = Thread { [self] in serve(connection) }
            thread.start()
        }
    }

    private func serve(_ connection: Int32) {
        defer { close(connection) }
        var reader = Reader(fd: connection)
        guard let request = reader.readRequest() else { return }
        lock.withLock { received.append(request) }
        switch handler(request) {
        case .respond(let status, let headers, let body):
            write(connection, status: status, headers: headers, body: body)
        case .hold(let seconds, let status, let headers, let body):
            let path = request.path
            let deadline = Date().addingTimeInterval(seconds)
            while Date() < deadline, !isStopped, !lock.withLock({ releasedPaths.contains(path) }) {
                if peerClosed(connection) {
                    // Nobody is left to answer: record it, and stop holding.
                    lock.withLock { closedEarlyPaths.append(path) }
                    return
                }
            }
            write(connection, status: status, headers: headers, body: body)
        }
    }

    /// Waits up to 20 ms for the connection to become readable, and reports
    /// whether the peer has closed it: a held request has been read whole, so
    /// readable with nothing to read (or an error) means closed or reset.
    private func peerClosed(_ connection: Int32) -> Bool {
        var descriptor = pollfd(fd: connection, events: Int16(POLLIN | POLLHUP), revents: 0)
        let ready = poll(&descriptor, 1, 20)
        if ready < 0 { return errno != EINTR }
        if ready == 0 { return false }
        if descriptor.revents & Int16(POLLHUP | POLLERR | POLLNVAL) != 0 { return true }
        var byte: UInt8 = 0
        let n = recv(connection, &byte, 1, Int32(MSG_PEEK | MSG_DONTWAIT))
        if n == 0 { return true }
        if n < 0 { return errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR }
        // Bytes past the request (none are expected): hold on, without spinning.
        usleep(20_000)
        return false
    }

    private func write(_ connection: Int32, status: Int, headers: [(String, String)], body: Data) {
        var head = "HTTP/1.1 \(status) \(Self.reason(status))\r\n"
        for (name, value) in headers { head += "\(name): \(value)\r\n" }
        if status != 304, status != 204, !(100..<200).contains(status) {
            head += "Content-Length: \(body.count)\r\n"
        }
        head += "Connection: close\r\n\r\n"
        var bytes = Data(head.utf8)
        if status != 304, status != 204 { bytes.append(body) }
        bytes.withUnsafeBytes { raw in
            var offset = 0
            while offset < raw.count {
                #if os(Linux)
                let n = send(connection, raw.baseAddress! + offset, raw.count - offset, Int32(MSG_NOSIGNAL))
                #else
                let n = send(connection, raw.baseAddress! + offset, raw.count - offset, 0)
                #endif
                if n <= 0 { return }
                offset += n
            }
        }
    }

    private static func reason(_ status: Int) -> String {
        switch status {
        case 200: "OK"
        case 201: "Created"
        case 304: "Not Modified"
        case 401: "Unauthorized"
        case 403: "Forbidden"
        case 404: "Not Found"
        case 422: "Unprocessable Entity"
        case 429: "Too Many Requests"
        case 500: "Internal Server Error"
        case 503: "Service Unavailable"
        case 504: "Gateway Timeout"
        default: "Status"
        }
    }

    struct ServerError: Error, CustomStringConvertible {
        let description: String
        init(_ description: String) { self.description = description }
    }

    /// Buffered reads off one connection.
    private struct Reader {
        let fd: Int32
        var buffer = Data()

        init(fd: Int32) { self.fd = fd }

        mutating func fill() -> Bool {
            var chunk = [UInt8](repeating: 0, count: 64 * 1024)
            let n = recv(fd, &chunk, chunk.count, 0)
            guard n > 0 else { return false }
            buffer.append(chunk, count: n)
            return true
        }

        mutating func line() -> String? {
            while true {
                if let range = buffer.range(of: Data("\r\n".utf8)) {
                    let line = String(decoding: buffer[buffer.startIndex..<range.lowerBound], as: UTF8.self)
                    buffer.removeSubrange(buffer.startIndex..<range.upperBound)
                    return line
                }
                guard fill() else { return nil }
            }
        }

        mutating func bytes(_ count: Int) -> Data? {
            while buffer.count < count {
                guard fill() else { return nil }
            }
            let out = Data(buffer.prefix(count))
            buffer.removeFirst(count)
            return out
        }

        mutating func readRequest() -> Request? {
            guard let requestLine = line() else { return nil }
            let parts = requestLine.split(separator: " ")
            guard parts.count >= 2 else { return nil }
            var headers: [(name: String, value: String)] = []
            while let headerLine = line(), !headerLine.isEmpty {
                guard let colon = headerLine.firstIndex(of: ":") else { continue }
                let name = String(headerLine[..<colon])
                let value = headerLine[headerLine.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                headers.append((name, value))
            }
            func header(_ name: String) -> String? {
                headers.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }?.value
            }
            var body = Data()
            if header("Transfer-Encoding")?.lowercased().contains("chunked") == true {
                while let sizeLine = line() {
                    let size = Int(sizeLine.split(separator: ";").first.map(String.init) ?? "", radix: 16) ?? 0
                    if size == 0 {
                        // Trailers, then the blank line.
                        while let trailer = line(), !trailer.isEmpty {}
                        break
                    }
                    guard let chunk = bytes(size) else { return nil }
                    body.append(chunk)
                    _ = line()
                }
            } else if let length = header("Content-Length").flatMap({ Int($0) }), length > 0 {
                guard let content = bytes(length) else { return nil }
                body = content
            }
            return Request(method: String(parts[0]), target: String(parts[1]), headers: headers, body: body)
        }
    }
}
