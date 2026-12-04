import Foundation

/// A wire response the cache holds: the validators the server sent, the body
/// exactly as received, and the response's STORED_HEADERS (SPEC §17).
///
/// The body is never a decoded model. It is decoded on every use exactly as a
/// fresh body is, so a change to the typed models never strands an entry.
public struct CachedResponse: Sendable, Equatable, Codable {
    /// The `ETag` the response carried, sent back as `If-None-Match`.
    public var etag: String?
    /// The `Last-Modified` the response carried, sent back as `If-Modified-Since`.
    public var lastModified: String?
    /// The body as received.
    public var body: Data
    /// The STORED_HEADERS the response carried, keyed by their canonical names.
    /// `Link` and `X-Total-Count` are why headers are stored at all: a page
    /// answered from the store keeps the continuation and total it was read with.
    public var headers: [String: String]

    public init(etag: String?, lastModified: String?, body: Data, headers: [String: String] = [:]) {
        self.etag = etag
        self.lastModified = lastModified
        self.body = body
        self.headers = headers
    }

    /// The headers a cache may hold (compared case-insensitively). An
    /// allowlist, so a persistent store never holds `Set-Cookie` or any header
    /// nobody reviewed.
    public static let storedHeaders = [
        "Content-Type", "ETag", "Last-Modified", "Link", "X-Total-Count", "Cache-Control", "Date",
    ]

    /// The STORED_HEADERS `response` carried, under their canonical names.
    static func storedHeaders(of response: HTTPURLResponse) -> [String: String] {
        var headers: [String: String] = [:]
        for name in storedHeaders {
            if let value = response.value(forHTTPHeaderField: name) {
                headers[name] = value
            }
        }
        return headers
    }
}

/// Where the SDK keeps wire responses for conditional revalidation and
/// cache-only reads (SPEC §17 "ResponseCache INTERFACE").
///
/// Every entry is keyed by `(partition, url)`. The partition is the client's
/// `cacheIdentity`, or one derived from the credential, so one identity's
/// entries can be cleared without touching another's.
///
/// A store never fails a call: a `get` that throws (or returns an entry with
/// neither validator) is a miss and the SDK removes the entry; a `set` or
/// `remove` that throws is ignored.
public protocol ResponseCache: Sendable {
    /// What is held for `url` in `partition`, if anything.
    func get(partition: String, url: String) throws -> CachedResponse?
    /// Holds `response` for `url` in `partition`, replacing what was there.
    func set(partition: String, url: String, response: CachedResponse) throws
    /// Forgets what is held for `url` in `partition`.
    func remove(partition: String, url: String) throws
    /// Forgets one partition's entries, and no other's, whatever the URLs.
    func clear(partition: String) throws
    /// Forgets everything.
    func clearAll() throws
    /// True when entries outlive the process. A client with a persistent store
    /// must name its `cacheIdentity`.
    var persistent: Bool { get }
}

/// Keeps cached responses for the life of the process; what
/// `BasecampConfig.enableCache` turns on.
///
/// Bounded to `maxEntries` across partitions (`MAX_CACHE_ENTRIES`, 1000, by
/// default). When full, the oldest-inserted entry is evicted (FIFO, not LRU);
/// replacing an entry re-inserts it. `maxEntries` must be positive.
public final class InMemoryCache: ResponseCache, @unchecked Sendable {
    /// SPEC §17 `MAX_CACHE_ENTRIES`.
    public static let defaultMaxEntries = 1000

    private struct Key: Hashable {
        let partition: String
        let url: String
    }

    private let lock = NSLock()
    private let maxEntries: Int
    // Guarded by `lock`.
    private var entries: [Key: CachedResponse] = [:]
    private var insertionOrder: [Key] = []

    public init(maxEntries: Int = defaultMaxEntries) {
        precondition(maxEntries > 0, "maxEntries must be positive, got: \(maxEntries)")
        self.maxEntries = maxEntries
    }

    public var persistent: Bool { false }

    /// How many responses are held, across partitions.
    public var count: Int {
        lock.withLock { entries.count }
    }

    public func get(partition: String, url: String) -> CachedResponse? {
        lock.withLock { entries[Key(partition: partition, url: url)] }
    }

    public func set(partition: String, url: String, response: CachedResponse) {
        let key = Key(partition: partition, url: url)
        lock.withLock {
            if entries[key] != nil {
                insertionOrder.removeAll { $0 == key }
            } else if entries.count >= maxEntries, !insertionOrder.isEmpty {
                entries.removeValue(forKey: insertionOrder.removeFirst())
            }
            entries[key] = response
            insertionOrder.append(key)
        }
    }

    public func remove(partition: String, url: String) {
        let key = Key(partition: partition, url: url)
        lock.withLock {
            if entries.removeValue(forKey: key) != nil {
                insertionOrder.removeAll { $0 == key }
            }
        }
    }

    public func clear(partition: String) {
        lock.withLock {
            entries = entries.filter { $0.key.partition != partition }
            insertionOrder.removeAll { $0.partition == partition }
        }
    }

    public func clearAll() {
        lock.withLock {
            entries.removeAll()
            insertionOrder.removeAll()
        }
    }
}

/// Keeps cached responses on disk, one file per entry under
/// `directory/<hex SHA-256 of partition>/<hex SHA-256 of url>`.
///
/// Persistent, so a client using it must name its `cacheIdentity`. Writes go
/// to a temporary file renamed into place, so a crash never leaves half an
/// entry; a file that does not parse is a miss and is deleted. Neither the
/// partition nor the URL appears in a path.
///
/// Give it a directory of its own. `clearAll()` removes only what this store
/// writes there (the 64-hex-digit partition directories), but anything else
/// named that way would go with them.
public final class FileCache: ResponseCache, Sendable {
    /// The directory the cache writes into. `clearAll()` removes the partition
    /// directories it holds and leaves any other file or directory alone.
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    public var persistent: Bool { true }

    private func partitionDirectory(_ partition: String) -> URL {
        directory.appendingPathComponent(sha256Hex(Data(partition.utf8)), isDirectory: true)
    }

    private func entryFile(_ partition: String, _ url: String) -> URL {
        partitionDirectory(partition).appendingPathComponent(sha256Hex(Data(url.utf8)), isDirectory: false)
    }

    public func get(partition: String, url: String) throws -> CachedResponse? {
        let file = entryFile(partition, url)
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        let data = try Data(contentsOf: file)
        guard let entry = try? JSONDecoder().decode(CachedResponse.self, from: data) else {
            try? FileManager.default.removeItem(at: file)
            return nil
        }
        return entry
    }

    public func set(partition: String, url: String, response: CachedResponse) throws {
        let folder = partitionDirectory(partition)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // `.atomic` writes a temporary file in the same directory and renames
        // it over the entry.
        try JSONEncoder().encode(response).write(to: entryFile(partition, url), options: .atomic)
    }

    public func remove(partition: String, url: String) throws {
        try removeIfPresent(entryFile(partition, url))
    }

    public func clear(partition: String) throws {
        try removeIfPresent(partitionDirectory(partition))
    }

    public func clearAll() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        let items = try FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.isDirectoryKey])
        for item in items where Self.isPartitionDirectory(item) {
            try removeIfPresent(item)
        }
    }

    /// A directory named as `partitionDirectory` names one: 64 lowercase hex
    /// digits.
    private static func isPartitionDirectory(_ item: URL) -> Bool {
        let name = item.lastPathComponent
        guard name.utf8.count == 64,
              name.utf8.allSatisfy({ (0x30...0x39).contains($0) || (0x61...0x66).contains($0) })
        else { return false }
        return (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
    }

    private func removeIfPresent(_ url: URL) throws {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }
}
