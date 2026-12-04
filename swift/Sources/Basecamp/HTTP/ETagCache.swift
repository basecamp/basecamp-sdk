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

    /// Returns the whole cached entry for a URL, or nil if not cached: the
    /// snapshot a conditional GET revalidates.
    package func entry(for url: String) -> Entry? {
        lock.withLock {
            entries[url]
        }
    }

    /// Returns the cached response data for a URL, or nil if not cached.
    package func data(for url: String) -> Data? {
        lock.withLock {
            entries[url]?.data
        }
    }

    /// Revalidates `snapshot`, the entry a conditional GET sent the ETag of,
    /// on its 304: each of `headerNames` takes the 304's value when it sent
    /// one, else keeps the snapshot's; a non-empty ETag likewise. Returns the
    /// merge, which answers the request. A merge that changed anything is
    /// stored back, so a later 304 restores the latest continuation rather
    /// than the first 200's, but only over the snapshot itself: an entry a
    /// concurrent 200 or 304 stored since is newer than this 304 and keeps its
    /// place, even under the same ETag, so the whole entry is compared.
    ///
    /// - Parameter notModifiedValue: the 304's own value for a header name
    ///   (looked up case-insensitively by the caller), or nil.
    package func revalidate(
        url: String, snapshot: Entry, etag: String?, headerNames: [String],
        notModifiedValue: (String) -> String?
    ) -> Entry {
        var headers: [String: String] = [:]
        for name in headerNames {
            if let value = notModifiedValue(name) ?? snapshot.headers[name] {
                headers[name] = value
            }
        }
        let freshETag = etag.flatMap { $0.isEmpty ? nil : $0 }
        let merged = Entry(etag: freshETag ?? snapshot.etag, data: snapshot.data, headers: headers)
        if merged != snapshot {
            lock.withLock {
                if entries[url] == snapshot {
                    entries[url] = merged
                }
            }
        }
        return merged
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
