import XCTest
@testable import Basecamp

/// The shipped stores (SPEC §17 "ResponseCache INTERFACE"): InMemoryCache's
/// FIFO bound and partitions, FileCache's layout, atomicity and corrupt-file
/// handling, and the SHA-256 that names both partitions and files.
final class ResponseCacheTests: XCTestCase {
    private func entry(_ tag: String) -> CachedResponse {
        CachedResponse(etag: "\"\(tag)\"", lastModified: nil, body: Data(tag.utf8), headers: ["Link": "<x>; rel=\"next\""])
    }

    // MARK: - SHA-256

    func testSHA256KnownVectors() {
        XCTAssertEqual(sha256Hex(Data()), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        XCTAssertEqual(sha256Hex(Data("abc".utf8)), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        // Two blocks: the padding crosses a 64-byte boundary.
        XCTAssertEqual(
            sha256Hex(Data("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".utf8)),
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1")
    }

    // MARK: - InMemoryCache

    func testInMemoryRoundTripAndMiss() {
        let cache = InMemoryCache(maxEntries: 10)
        cache.set(partition: "p", url: "https://x/a", response: entry("a"))
        XCTAssertEqual(cache.get(partition: "p", url: "https://x/a"), entry("a"))
        XCTAssertNil(cache.get(partition: "p", url: "https://x/b"))
        XCTAssertNil(cache.get(partition: "q", url: "https://x/a"), "another partition never reads this entry")
        XCTAssertFalse(cache.persistent)
    }

    func testInMemoryEvictsOldestInsertedAcrossPartitions() {
        let cache = InMemoryCache(maxEntries: 2)
        cache.set(partition: "p", url: "1", response: entry("1"))
        cache.set(partition: "q", url: "2", response: entry("2"))
        cache.set(partition: "p", url: "3", response: entry("3"))
        XCTAssertNil(cache.get(partition: "p", url: "1"))
        XCTAssertNotNil(cache.get(partition: "q", url: "2"))
        XCTAssertNotNil(cache.get(partition: "p", url: "3"))
        XCTAssertEqual(cache.count, 2)
    }

    func testInMemoryReplaceDoesNotEvictAndReinserts() {
        let cache = InMemoryCache(maxEntries: 2)
        cache.set(partition: "p", url: "1", response: entry("1"))
        cache.set(partition: "p", url: "2", response: entry("2"))
        cache.set(partition: "p", url: "1", response: entry("1b"))
        XCTAssertEqual(cache.get(partition: "p", url: "1"), entry("1b"))
        XCTAssertNotNil(cache.get(partition: "p", url: "2"), "replacing at capacity evicts nothing")
        cache.set(partition: "p", url: "3", response: entry("3"))
        XCTAssertNil(cache.get(partition: "p", url: "2"), "2 is now the oldest-inserted")
        XCTAssertNotNil(cache.get(partition: "p", url: "1"))
    }

    func testInMemoryClearPartitionLeavesOthers() {
        let cache = InMemoryCache(maxEntries: 2)
        cache.set(partition: "A", url: "u", response: entry("a"))
        cache.set(partition: "B", url: "u", response: entry("b"))
        cache.clear(partition: "A")
        XCTAssertNil(cache.get(partition: "A", url: "u"))
        XCTAssertEqual(cache.get(partition: "B", url: "u"), entry("b"))
        // The insertion order forgot A too. Refilling to capacity evicts
        // nothing, and only exceeding it evicts B/u, the oldest real entry: a
        // ghost A at the front would be evicted in its place, leaving three.
        cache.set(partition: "B", url: "v", response: entry("v"))
        XCTAssertEqual(cache.count, 2)
        XCTAssertNotNil(cache.get(partition: "B", url: "u"))
        cache.set(partition: "B", url: "w", response: entry("w"))
        XCTAssertEqual(cache.count, 2)
        XCTAssertNil(cache.get(partition: "B", url: "u"))
        XCTAssertNotNil(cache.get(partition: "B", url: "v"))
        XCTAssertNotNil(cache.get(partition: "B", url: "w"))
        cache.clearAll()
        XCTAssertEqual(cache.count, 0)
    }

    func testInMemoryConcurrentAccess() async {
        let cache = InMemoryCache(maxEntries: 100)
        await withTaskGroup(of: Void.self) { group in
            for i in 0..<50 {
                group.addTask { cache.set(partition: "p", url: "\(i)", response: CachedResponse(etag: "e", lastModified: nil, body: Data())) }
                group.addTask { _ = cache.get(partition: "p", url: "\(i)") }
            }
        }
        XCTAssertEqual(cache.count, 50)
    }

    // MARK: - FileCache

    private var directory: URL!

    override func setUp() {
        super.setUp()
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("basecamp-filecache-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
        super.tearDown()
    }

    func testFileCacheRoundTripsAcrossInstances() throws {
        let response = CachedResponse(
            etag: "\"e\"", lastModified: "Wed, 01 Jan 2025 00:00:00 GMT", body: Data([0, 1, 2, 255]),
            headers: ["Link": "<https://x/2>; rel=\"next\"", "X-Total-Count": "7"])
        try FileCache(directory: directory).set(partition: "user-1", url: "https://x/a?page=1", response: response)
        XCTAssertEqual(try FileCache(directory: directory).get(partition: "user-1", url: "https://x/a?page=1"), response)
        XCTAssertNil(try FileCache(directory: directory).get(partition: "user-2", url: "https://x/a?page=1"))
        XCTAssertTrue(FileCache(directory: directory).persistent)
    }

    func testFileCacheLayoutHashesPartitionAndURL() throws {
        let cache = FileCache(directory: directory)
        try cache.set(partition: "user-1", url: "https://x/a", response: entry("a"))
        let file = directory
            .appendingPathComponent(sha256Hex(Data("user-1".utf8)))
            .appendingPathComponent(sha256Hex(Data("https://x/a".utf8)))
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
        let names = try FileManager.default.subpathsOfDirectory(atPath: directory.path)
        XCTAssertFalse(names.contains { $0.contains("user-1") || $0.contains("https") })
        XCTAssertEqual(names.count, 2, "one partition directory and one entry, no temporary left behind: \(names)")
    }

    func testFileCacheCorruptFileIsAMissAndDeleted() throws {
        let cache = FileCache(directory: directory)
        try cache.set(partition: "p", url: "u", response: entry("a"))
        let file = directory.appendingPathComponent(sha256Hex(Data("p".utf8))).appendingPathComponent(sha256Hex(Data("u".utf8)))
        try Data("{ not json".utf8).write(to: file)
        XCTAssertNil(try cache.get(partition: "p", url: "u"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testFileCacheClearPartitionAndClearAll() throws {
        let cache = FileCache(directory: directory)
        try cache.set(partition: "A", url: "u", response: entry("a"))
        try cache.set(partition: "B", url: "u", response: entry("b"))
        try cache.clear(partition: "A")
        XCTAssertNil(try cache.get(partition: "A", url: "u"))
        XCTAssertEqual(try cache.get(partition: "B", url: "u"), entry("b"))
        try cache.remove(partition: "B", url: "u")
        try cache.remove(partition: "B", url: "u")  // removing nothing is fine
        try cache.set(partition: "C", url: "u", response: entry("c"))
        // A caller's own things beside the store: a file, a directory, and a
        // file named like a partition directory but not one.
        let hexName = String(repeating: "a", count: 64)
        let neighbors = [
            directory.appendingPathComponent("notes.txt"),
            directory.appendingPathComponent("keep", isDirectory: true),
            directory.appendingPathComponent(hexName),
        ]
        try Data("x".utf8).write(to: neighbors[0])
        try FileManager.default.createDirectory(at: neighbors[1], withIntermediateDirectories: true)
        try Data("x".utf8).write(to: neighbors[2])
        try cache.clearAll()
        XCTAssertNil(try cache.get(partition: "C", url: "u"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: directory.path), "clearAll never deletes the directory")
        for neighbor in neighbors {
            XCTAssertTrue(FileManager.default.fileExists(atPath: neighbor.path), "clearAll left \(neighbor.lastPathComponent)")
        }
        let left = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        XCTAssertEqual(Set(left), ["notes.txt", "keep", hexName], "every partition directory is gone")
    }
}
