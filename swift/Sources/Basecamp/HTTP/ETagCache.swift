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
///
/// It keeps page walks (SPEC §13 "Page walks"): each entry carries the tag
/// of the walk request that stored or refreshed it, and a walk begun here is
/// held apart, unseen, until it finishes: committed over the stored entries
/// (except those a walk begun later wrote) or dropped.
package final class ETagCache: PageWalkStaging {
    package static let defaultMaxEntries = 1000
    /// Walks held at once; beginning another forgets the oldest.
    package static let maxHeldWalks = 16
    /// Finished and forgotten walk ids remembered, so a late answer under one
    /// is dropped, never stored.
    private static let maxClosedWalks = 256

    /// One stored response: its validator, body, the headers it answers
    /// with (`Link`, `X-Total-Count`, which a 304 need not repeat), and the
    /// URL it finally came from. Always read and written together.
    package struct Entry: Sendable, Equatable {
        package let etag: String
        package let data: Data
        package let headers: [String: String]
        package let url: URL?
        /// The tag of the walk request that stored or last refreshed it.
        package let walkTag: String?
        /// The begin order of the held walk whose commit wrote it; nil for
        /// any other write.
        package let walkStamp: UInt64?

        package init(
            etag: String, data: Data, headers: [String: String] = [:], url: URL? = nil,
            walkTag: String? = nil, walkStamp: UInt64? = nil
        ) {
            self.etag = etag
            self.data = data
            self.headers = headers
            self.url = url
            self.walkTag = walkTag
            self.walkStamp = walkStamp
        }

        func stamped(_ stamp: UInt64) -> Entry {
            Entry(etag: etag, data: data, headers: headers, url: url, walkTag: walkTag, walkStamp: stamp)
        }
    }

    /// A walk begun here: its begin order, and what it stored so far.
    private struct HeldWalk {
        let stamp: UInt64
        var entries: [String: Entry] = [:]
    }

    private let lock = NSLock()
    private let maxEntries: Int
    // Nonisolated(unsafe) because access is serialized by NSLock
    nonisolated(unsafe) private var entries: [String: Entry] = [:]
    nonisolated(unsafe) private var insertionOrder: [String] = []
    nonisolated(unsafe) private var held: [String: HeldWalk] = [:]
    nonisolated(unsafe) private var heldOrder: [String] = []
    nonisolated(unsafe) private var closed: Set<String> = []
    nonisolated(unsafe) private var closedOrder: [String] = []
    nonisolated(unsafe) private var lastStamp: UInt64 = 0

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

    /// Removes the entry for a key, if any.
    /// A refusal is never held: it applies now, and drops the key from
    /// every held walk, so no commit brings back what the server refused.
    package func remove(_ url: String) {
        lock.withLock {
            if entries.removeValue(forKey: url) != nil {
                insertionOrder.removeAll { $0 == url }
            }
            for id in held.keys { held[id]?.entries.removeValue(forKey: url) }
        }
    }

    // MARK: - Page walks

    package func beginWalk(_ id: String) async {
        lock.withLock {
            guard held[id] == nil, !closed.contains(id) else { return }
            lastStamp += 1
            heldOrder.append(id)
            held[id] = HeldWalk(stamp: lastStamp)
            if heldOrder.count > Self.maxHeldWalks { close(heldOrder[0]) }
        }
    }

    package func finishWalk(_ id: String, commit: Bool) async {
        lock.withLock {
            let walk = held[id]
            close(id)
            guard commit, let walk else { return }
            for (key, entry) in walk.entries {
                // Begin order: a walk begun after this one, committed first,
                // keeps its pages.
                if let stamp = entries[key]?.walkStamp, stamp > walk.stamp { continue }
                insert(key, entry.stamped(walk.stamp))
            }
        }
    }

    /// Ends a held walk, dropping what it holds, and remembers its id. Caller
    /// holds the lock.
    private func close(_ id: String) {
        if held.removeValue(forKey: id) != nil { heldOrder.removeAll { $0 == id } }
        guard closed.insert(id).inserted else { return }
        closedOrder.append(id)
        if closedOrder.count > Self.maxClosedWalks { closed.remove(closedOrder.removeFirst()) }
    }

    /// Takes a walk's write when it is not to be stored now: held, for a walk
    /// begun here; dropped, for one already finished or forgotten. False for
    /// no walk, or one never begun here. Caller holds the lock.
    private func holds(_ walk: PageWalk?, _ key: String, _ entry: Entry) -> Bool {
        guard let walk else { return false }
        guard held[walk.id] != nil else { return closed.contains(walk.id) }
        held[walk.id]?.entries[key] = entry
        // A walk that outgrows the store is forgotten: its commit writes nothing.
        if let count = held[walk.id]?.entries.count, count > maxEntries { close(walk.id) }
        return true
    }

    /// Revalidates `snapshot`, the entry a conditional GET sent the ETag of,
    /// on its 304: each of `headerNames` takes the 304's value when it sent
    /// one, else keeps the snapshot's; a non-empty ETag likewise, and the URL
    /// the 304 answered from, which a stored relative `Link` resolves
    /// against. Returns the
    /// merge, which answers the request. A merge that changed anything is
    /// stored back, so a later 304 restores the latest continuation rather
    /// than the first 200's, but only over the snapshot itself: an entry a
    /// concurrent 200 or 304 stored since is newer than this 304 and keeps its
    /// place, even under the same ETag, so the whole entry is compared.
    ///
    /// - Parameter notModifiedValue: the 304's own value for a header name
    ///   (looked up case-insensitively by the caller), or nil.
    ///
    /// Under a walk the merge carries the walk's tag, so a 304 that changed
    /// nothing else is still stored back (or held, for a walk held here,
    /// while the stored entry still carries the snapshot's ETag).
    /// Outside one it keeps the snapshot's tag only if nothing else changed.
    package func revalidate(
        url: String, snapshot: Entry, etag: String?, headerNames: [String],
        responseURL: URL? = nil, walk: PageWalk? = nil, notModifiedValue: (String) -> String?
    ) -> Entry {
        var headers: [String: String] = [:]
        for name in headerNames {
            if let value = notModifiedValue(name) ?? snapshot.headers[name] {
                headers[name] = value
            }
        }
        let freshETag = etag.flatMap { $0.isEmpty ? nil : $0 }
        let resolvedURL = responseURL ?? snapshot.url
        let resolvedETag = freshETag ?? snapshot.etag
        let unchanged = resolvedETag == snapshot.etag && headers == snapshot.headers && resolvedURL == snapshot.url
        let merged = if let walk {
            Entry(etag: resolvedETag, data: snapshot.data, headers: headers, url: resolvedURL, walkTag: walk.tag)
        } else if unchanged {
            snapshot
        } else {
            Entry(etag: resolvedETag, data: snapshot.data, headers: headers, url: resolvedURL)
        }
        lock.withLock {
            // The 304 refreshes only the entry its request validated. A
            // removal since stands (the snapshot is what the server refused),
            // and so does an entry stored since under another ETag (a 200
            // newer than this 304's body), even after a removal: no walk holds
            // the merge and nothing stores it. Under the same ETag the body is
            // the same, so a held walk keeps the refresh.
            guard let stored = entries[url], stored.etag == snapshot.etag else { return }
            if !holds(walk, url, merged), merged != snapshot, stored == snapshot {
                entries[url] = merged
            }
        }
        return merged
    }

    /// Stores a response with its ETag (and the headers to answer with) for a key.
    ///
    /// A request of a walk held here is held, not stored, until the walk
    /// finishes; any other walk's is stored now with its tag.
    package func store(
        url: String, data: Data, etag: String, headers: [String: String] = [:], responseURL: URL? = nil,
        walk: PageWalk? = nil
    ) {
        let entry = Entry(etag: etag, data: data, headers: headers, url: responseURL, walkTag: walk?.tag)
        lock.withLock {
            if !holds(walk, url, entry) { insert(url, entry) }
        }
    }

    /// Stores an entry now. Caller holds the lock.
    private func insert(_ url: String, _ entry: Entry) {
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

        entries[url] = entry
        insertionOrder.append(url)
    }

    /// Removes all cached entries.
    package func removeAll() {
        lock.withLock {
            entries.removeAll()
            insertionOrder.removeAll()
            for id in heldOrder { close(id) }
        }
    }
}
