import Foundation

/// In-memory cache for ETag-based HTTP caching.
///
/// Thread-safe via `NSLock`. Bounded to `maxEntries` to prevent unbounded growth.
/// When the cache is full, the oldest entry (by insertion order) is evicted (FIFO).
package final class ETagCache: Sendable {
    package static let defaultMaxEntries = 1000

    /// One cached response: its ETag, its body and the page headers a 304
    /// need not repeat (`Link`, `X-Total-Count`), always read and written
    /// together.
    package struct Entry: Sendable, Equatable {
        package let etag: String
        package let data: Data
        package let headers: [String: String]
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

    /// Revalidates the entry for a URL on a 304, under one lock: each of
    /// `headerNames` takes the 304's value when it sent one, else keeps the
    /// cached one; the ETag likewise. A merge that changed anything is stored
    /// back, so a later 304 restores the latest continuation rather than the
    /// first 200's. Returns the merged entry, or nil if nothing is cached.
    ///
    /// - Parameter notModifiedValue: the 304's own value for a header name
    ///   (looked up case-insensitively by the caller), or nil.
    package func revalidate(
        url: String, etag: String?, headerNames: [String],
        notModifiedValue: (String) -> String?
    ) -> Entry? {
        lock.withLock {
            guard let cached = entries[url] else { return nil }
            var headers: [String: String] = [:]
            for name in headerNames {
                if let value = notModifiedValue(name) ?? cached.headers[name] {
                    headers[name] = value
                }
            }
            let merged = Entry(etag: etag ?? cached.etag, data: cached.data, headers: headers)
            if merged != cached {
                entries[url] = merged
            }
            return merged
        }
    }

    /// Stores a response with its ETag for a URL, plus the headers that
    /// describe its body (`Link`, `X-Total-Count`), so a 304 that omits
    /// them can still be read as the page it stands for.
    package func store(url: String, data: Data, etag: String, headers: [String: String] = [:]) {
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

            entries[url] = Entry(etag: etag, data: data, headers: headers)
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
