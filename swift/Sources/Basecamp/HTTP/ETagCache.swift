import Foundation

/// In-memory cache for ETag-based HTTP caching.
///
/// Keys are the caller's to form: `HTTPClient` keys an entry by URL and the
/// credential headers the auth strategy set (`HTTPClient.storeKey`), so one
/// identity's entry never answers another's read. An entry keeps the
/// response headers a walk needs (`Link`, `X-Total-Count`) beside the body.
///
/// Thread-safe via `NSLock`. Bounded to `maxEntries` to prevent unbounded growth.
/// When the cache is full, the oldest entry (by insertion order) is evicted (FIFO).
package final class ETagCache: Sendable {
    package static let defaultMaxEntries = 1000

    /// One stored response: its validator, body, the headers it answers
    /// with, and the URL it finally came from.
    package struct Entry: Sendable {
        package let etag: String
        package let data: Data
        package let headers: [String: String]
        package let url: URL?
    }

    private let lock = NSLock()
    private let maxEntries: Int
    // Nonisolated(unsafe) because access is serialized by NSLock
    nonisolated(unsafe) private var entries: [String: Entry] = [:]
    nonisolated(unsafe) private var insertionOrder: [String] = []

    package init(maxEntries: Int = defaultMaxEntries) {
        self.maxEntries = maxEntries
    }

    /// Returns the cached ETag for a URL, or nil if not cached.
    package func etag(for url: String) -> String? {
        lock.withLock {
            entries[url]?.etag
        }
    }

    /// Returns the cached response data for a URL, or nil if not cached.
    package func data(for url: String) -> Data? {
        lock.withLock {
            entries[url]?.data
        }
    }

    /// The whole stored entry for a key, read once, or nil if not cached.
    package func entry(for url: String) -> Entry? {
        lock.withLock {
            entries[url]
        }
    }

    /// Removes the entry for a key, if any.
    package func remove(_ url: String) {
        lock.withLock {
            if entries.removeValue(forKey: url) != nil {
                insertionOrder.removeAll { $0 == url }
            }
        }
    }

    /// Stores a response with its ETag (and the headers to answer with) for a key.
    package func store(
        url: String, data: Data, etag: String, headers: [String: String] = [:], responseURL: URL? = nil
    ) {
        lock.withLock {
            let isUpdate = entries[url] != nil

            // Remove existing entry from insertion order if updating
            if isUpdate {
                insertionOrder.removeAll { $0 == url }
            }

            // Evict oldest if at capacity (only needed for new entries)
            if !isUpdate, entries.count >= maxEntries, let oldest = insertionOrder.first {
                entries.removeValue(forKey: oldest)
                insertionOrder.removeFirst()
            }

            entries[url] = Entry(etag: etag, data: data, headers: headers, url: responseURL)
            insertionOrder.append(url)
        }
    }

    /// Removes all cached entries.
    package func removeAll() {
        lock.withLock {
            entries.removeAll()
            insertionOrder.removeAll()
        }
    }
}
