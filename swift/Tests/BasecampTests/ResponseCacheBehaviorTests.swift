import XCTest
@testable import Basecamp

/// SPEC §17: the cache algorithm, cache policy, partitions and observe, driven
/// through generated operations against a scripted transport.
final class ResponseCacheBehaviorTests: XCTestCase {

    // MARK: - Fixtures

    private static func projectJSON(_ id: Int, _ name: String) -> String {
        """
        {"id": \(id), "status": "active", "created_at": "2025-01-01T00:00:00Z", \
        "updated_at": "2025-01-01T00:00:00Z", "name": "\(name)", \
        "url": "https://3.basecampapi.com/999999999/projects/\(id).json", \
        "app_url": "https://3.basecamp.com/999999999/projects/\(id)"}
        """
    }

    private static func project(_ name: String, id: Int = 1) -> Data { Data(projectJSON(id, name).utf8) }
    private static func projects(_ names: [String], from id: Int) -> Data {
        Data("[\(names.enumerated().map { projectJSON(id + $0.offset, $0.element) }.joined(separator: ","))]".utf8)
    }

    private static let projectURL = "https://3.basecampapi.com/999999999/projects/1"
    private static let listURL = "https://3.basecampapi.com/999999999/projects.json"
    private static let page2URL = "https://3.basecampapi.com/999999999/projects.json?page=2"

    private static let cacheOnly = RequestOptions().with(CachePolicy.Key.self, .cacheOnly)
    private static let networkOnly = RequestOptions().with(CachePolicy.Key.self, .networkOnly)

    /// A transport answering each request from `respond(n, request)`, n
    /// counting from 1.
    private func server(
        _ respond: @escaping @Sendable (Int, URLRequest) -> (Int, Data, [String: String])
    ) -> MockTransport {
        let counter = Counter()
        return MockTransport { request in
            let (status, body, headers) = respond(counter.next(), request)
            return (body, makeHTTPResponse(url: request.url!.absoluteString, statusCode: status, headers: headers))
        }
    }

    private func client(
        _ transport: MockTransport,
        token: String = "token-a",
        store: (any ResponseCache)? = InMemoryCache(),
        identity: String? = nil,
        retry: Bool = false,
        hooks: (any BasecampHooks)? = nil
    ) -> AccountClient {
        BasecampClient(
            tokenProvider: StaticTokenProvider(token),
            userAgent: "test-suite",
            config: BasecampConfig(enableRetry: retry, cache: store, cacheIdentity: identity),
            hooks: hooks,
            transport: transport
        ).forAccount("999999999")
    }

    private func header(_ transport: MockTransport, _ index: Int, _ name: String) -> String? {
        transport.requests[index].request.value(forHTTPHeaderField: name)
    }

    private static func collect<T>(_ stream: AsyncThrowingStream<Observed<T>, any Error>) async -> ([Observed<T>], (any Error)?) {
        var emissions: [Observed<T>] = []
        do {
            for try await emission in stream { emissions.append(emission) }
            return (emissions, nil)
        } catch {
            return (emissions, error)
        }
    }

    private func assertCacheMiss(_ body: () async throws -> Void, file: StaticString = #filePath, line: UInt = #line) async {
        do {
            try await body()
            XCTFail("expected cache_miss", file: file, line: line)
        } catch let error as BasecampError {
            guard case .cacheMiss = error else {
                return XCTFail("expected cache_miss, got \(error)", file: file, line: line)
            }
            XCTAssertEqual(error.exitCode, 11, file: file, line: line)
            XCTAssertFalse(error.isRetryable, file: file, line: line)
            XCTAssertNil(error.httpStatusCode, file: file, line: line)
        } catch {
            XCTFail("expected cache_miss, got \(error)", file: file, line: line)
        }
    }

    // MARK: - (1) observe

    func testObserveEmitsCacheThenNetworkWhenStored() async throws {
        let transport = server { n, _ in
            n == 1 ? (200, Self.project("old"), ["ETag": "\"v1\""]) : (200, Self.project("new"), ["ETag": "\"v2\""])
        }
        let account = client(transport)
        _ = try await account.projects.get(projectId: 1)

        let (emissions, error) = await Self.collect(account.observe { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.source), [.cache, .network])
        XCTAssertEqual(emissions.map(\.value.name), ["old", "new"])
        XCTAssertEqual(emissions.map(\.notModified), [false, false])
        XCTAssertEqual(transport.requests.count, 2, "the cache emission sent nothing")
        XCTAssertEqual(header(transport, 1, "If-None-Match"), "\"v1\"")
    }

    func testObserveEmitsOnceWhenNothingStored() async throws {
        let transport = server { _, _ in (200, Self.project("fresh"), ["ETag": "\"v1\""]) }
        let account = client(transport)

        let (emissions, error) = await Self.collect(account.observe { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.source), [.network])
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testObserveWithoutStoreEmitsOnceAndSendsNoCacheDirective() async throws {
        let transport = server { _, _ in (200, Self.project("fresh"), [:]) }
        let account = client(transport, store: nil)

        let (emissions, _) = await Self.collect(account.observe { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })

        XCTAssertEqual(emissions.map(\.source), [.network])
        XCTAssertEqual(transport.requests.count, 1, "no cache-only pass reaches the transport")
        XCTAssertNil(header(transport, 0, "Cache-Control"))
    }

    func testObserveNotModifiedWhenEveryRequestIs304() async throws {
        let transport = server { n, _ in
            n == 1 ? (200, Self.project("same"), ["ETag": "\"v1\""]) : (304, Data(), [:])
        }
        let account = client(transport)
        _ = try await account.projects.get(projectId: 1)

        let (emissions, _) = await Self.collect(account.observe { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })

        XCTAssertEqual(emissions.map(\.source), [.cache, .network])
        XCTAssertEqual(emissions.map(\.notModified), [false, true])
        XCTAssertEqual(emissions.last?.value.name, "same")
    }

    func testObservePolicyOverridesCallersAndKeepsTheirHeaders() async throws {
        let transport = server { _, _ in (200, Self.project("p"), ["ETag": "\"v1\""]) }
        let account = client(transport)
        let options = RequestOptions(headers: ["X-Tag": "t"]).with(CachePolicy.Key.self, .networkOnly)

        _ = await Self.collect(account.observe(requestOptions: options) { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })
        _ = await Self.collect(account.observe(requestOptions: options) { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })

        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertEqual(transport.requests[1].requestOptions?[CachePolicy.Key.self], .default)
        XCTAssertEqual(header(transport, 1, "If-None-Match"), "\"v1\"", "the caller's networkOnly was replaced")
        XCTAssertEqual(header(transport, 1, "X-Tag"), "t")
    }

    func testCancellingObserveCancelsTheRequestInFlight() async throws {
        let started = expectation(description: "request started")
        let cancelled = expectation(description: "request cancelled")
        let transport = MockTransport { request in
            started.fulfill()
            do {
                try await Task.sleep(nanoseconds: 30_000_000_000)
            } catch {
                cancelled.fulfill()
                throw error
            }
            return (Self.project("late"), makeHTTPResponse(url: request.url!.absoluteString))
        }
        let account = client(transport)
        // The task returns only a Sendable count: Task's result must be
        // Sendable, and the collected (emissions, error) pair is not.
        let consumer = Task { @Sendable () async -> Int in
            await Self.collect(account.observe { options in
                try await account.projects.get(projectId: 1, requestOptions: options)
            }).0.count
        }
        await fulfillment(of: [started], timeout: 5)
        let begin = Date()
        consumer.cancel()
        await fulfillment(of: [cancelled], timeout: 5)
        let emissionCount = await consumer.value
        XCTAssertLessThan(Date().timeIntervalSince(begin), 5, "the 30 s request was cancelled, not awaited")
        XCTAssertEqual(emissionCount, 0)
    }

    // MARK: - (2) 304 reuse

    func testRevalidationSendsValidatorsAndAnswers304FromStore() async throws {
        let spy = HookSpy()
        let transport = server { n, _ in
            n == 1
                ? (200, Self.project("stored"), ["ETag": "\"v1\"", "Last-Modified": "Wed, 01 Jan 2025 00:00:00 GMT"])
                : (304, Data(), [:])
        }
        let account = client(transport, hooks: spy)

        _ = try await account.projects.get(projectId: 1)
        let second = try await account.projects.get(projectId: 1)

        XCTAssertEqual(second.name, "stored")
        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertNil(header(transport, 0, "If-None-Match"))
        XCTAssertEqual(header(transport, 1, "If-None-Match"), "\"v1\"")
        XCTAssertEqual(header(transport, 1, "If-Modified-Since"), "Wed, 01 Jan 2025 00:00:00 GMT")
        XCTAssertEqual(spy.requestEnds.map(\.fromCache), [false, true])
        XCTAssertEqual(spy.requestEnds.map(\.statusCode), [200, 200])
    }

    func test304HeadersReplaceTheirStoredNamesakes() async throws {
        let transport = server { n, _ in
            switch n {
            case 1: return (200, Self.projects(["a"], from: 1), ["ETag": "\"v1\"", "X-Total-Count": "1"])
            case 2: return (304, Data(), ["ETag": "\"v2\"", "X-Total-Count": "9"])
            default: return (304, Data(), [:])
            }
        }
        let account = client(transport)
        _ = try await account.projects.list()
        let second = try await account.projects.list()
        let third = try await account.projects.list()

        XCTAssertEqual(second.meta.totalCount, 9)
        XCTAssertEqual(third.meta.totalCount, 9, "the 304's header was stored")
        XCTAssertEqual(header(transport, 2, "If-None-Match"), "\"v2\"", "the 304's validator was stored")
    }

    func testNotModifiedOnlyWhenEveryPageIs304() async throws {
        for secondPage in [304, 200] {
            let transport = server { n, _ in
                switch n {
                case 1: return (200, Self.projects(["a"], from: 1), ["ETag": "\"p1\"", "Link": "<\(Self.page2URL)>; rel=\"next\""])
                case 2: return (200, Self.projects(["b"], from: 2), ["ETag": "\"p2\""])
                case 3: return (304, Data(), [:])
                default: return secondPage == 304 ? (304, Data(), [:]) : (200, Self.projects(["c"], from: 2), ["ETag": "\"p2b\""])
                }
            }
            let account = client(transport)
            _ = try await account.projects.list()

            let (emissions, error) = await Self.collect(account.observe { options in
                Array(try await account.projects.list(requestOptions: options))
            })

            XCTAssertNil(error)
            XCTAssertEqual(emissions.map(\.source), [.cache, .network])
            XCTAssertEqual(emissions.last?.notModified, secondPage == 304, "page 2 answered \(secondPage)")
            XCTAssertEqual(transport.requests.count, 4)
        }
    }

    func testLastModifiedAloneRevalidatesWithIfModifiedSince() async throws {
        let transport = server { n, _ in
            n == 1 ? (200, Self.project("stored"), ["Last-Modified": "Wed, 01 Jan 2025 00:00:00 GMT"]) : (304, Data(), [:])
        }
        let account = client(transport)

        _ = try await account.projects.get(projectId: 1)
        let second = try await account.projects.get(projectId: 1)

        XCTAssertEqual(second.name, "stored")
        XCTAssertNil(header(transport, 1, "If-None-Match"))
        XCTAssertEqual(header(transport, 1, "If-Modified-Since"), "Wed, 01 Jan 2025 00:00:00 GMT")
    }

    func testRevalidatedWalkWhosePagesAll304StillFollowsStoredLink() async throws {
        let transport = server { n, request in
            let isPage2 = request.url!.absoluteString == Self.page2URL
            switch n {
            case 1:
                return (200, Self.projects(["a"], from: 1), [
                    "ETag": "\"p1\"", "X-Total-Count": "2",
                    "Link": "<\(Self.page2URL)>; rel=\"next\"",
                ])
            case 2:
                XCTAssertTrue(isPage2)
                return (200, Self.projects(["b"], from: 2), ["ETag": "\"p2\"", "X-Total-Count": "2"])
            default:
                // A 304 carries neither Link nor X-Total-Count.
                return (304, Data(), [:])
            }
        }
        let account = client(transport)

        let first = try await account.projects.list()
        let second = try await account.projects.list()

        XCTAssertEqual(first.map(\.name), ["a", "b"])
        XCTAssertEqual(second.map(\.name), ["a", "b"])
        XCTAssertEqual(second.meta.totalCount, 2)
        XCTAssertEqual(transport.requests.count, 4)
        XCTAssertEqual(transport.requests[3].request.url?.absoluteString, Self.page2URL, "page 2 found through the stored Link")
        XCTAssertEqual(header(transport, 2, "If-None-Match"), "\"p1\"")
        XCTAssertEqual(header(transport, 3, "If-None-Match"), "\"p2\"")
    }

    func testCacheOnlyWalkReadsEveryPageFromStore() async throws {
        let transport = server { n, _ in
            n == 1
                ? (200, Self.projects(["a"], from: 1), ["ETag": "\"p1\"", "X-Total-Count": "2", "Link": "<\(Self.page2URL)>; rel=\"next\""])
                : (200, Self.projects(["b"], from: 2), ["ETag": "\"p2\""])
        }
        let account = client(transport)
        _ = try await account.projects.list()

        let cached = try await account.projects.list(requestOptions: Self.cacheOnly)

        XCTAssertEqual(cached.map(\.name), ["a", "b"])
        XCTAssertEqual(cached.meta.totalCount, 2)
        XCTAssertEqual(transport.requests.count, 2)
    }

    // MARK: - (3) identity isolation

    func testDerivedPartitionsNeverShareEntries() async throws {
        let store = InMemoryCache()
        let transportA = server { _, _ in (200, Self.project("a's"), ["ETag": "\"a\""]) }
        let transportB = server { _, _ in (200, Self.project("b's"), ["ETag": "\"b\""]) }
        let a = client(transportA, token: "token-a", store: store)
        let b = client(transportB, token: "token-b", store: store)

        _ = try await a.projects.get(projectId: 1)
        await assertCacheMiss { _ = try await b.projects.get(projectId: 1, requestOptions: Self.cacheOnly) }
        XCTAssertEqual(transportB.requests.count, 0)

        _ = try await b.projects.get(projectId: 1)
        XCTAssertNil(header(transportB, 0, "If-None-Match"), "B never sees A's validator")
        XCTAssertEqual(store.count, 2)

        let expected = "credential:" + sha256Hex(Data("Bearer token-a".utf8)).prefix(16)
        XCTAssertNotNil(store.get(partition: expected, url: Self.projectURL))
    }

    func testClearingOneIdentityLeavesAnother() async throws {
        let store = InMemoryCache()
        let transport = server { _, _ in (200, Self.project("p"), ["ETag": "\"v\""]) }
        // The same token under two identities: the partition is the identity.
        let a = client(transport, store: store, identity: "A")
        let b = client(transport, store: store, identity: "B")
        _ = try await a.projects.get(projectId: 1)
        _ = try await b.projects.get(projectId: 1)

        store.clear(partition: "A")

        await assertCacheMiss { _ = try await a.projects.get(projectId: 1, requestOptions: Self.cacheOnly) }
        let fromB = try await b.projects.get(projectId: 1, requestOptions: Self.cacheOnly)
        XCTAssertEqual(fromB.name, "p")
        XCTAssertEqual(transport.requests.count, 2)
    }

    func testClientClearCacheClearsItsOwnDerivedPartitionOnly() async throws {
        let store = InMemoryCache()
        let transport = server { _, _ in (200, Self.project("p"), ["ETag": "\"v\""]) }
        let a = client(transport, token: "token-a", store: store)
        let b = client(transport, token: "token-b", store: store)
        _ = try await a.projects.get(projectId: 1)
        _ = try await b.projects.get(projectId: 1)

        try await a.client.clearCache()

        await assertCacheMiss { _ = try await a.projects.get(projectId: 1, requestOptions: Self.cacheOnly) }
        _ = try await b.projects.get(projectId: 1, requestOptions: Self.cacheOnly)
        XCTAssertEqual(store.count, 1)
    }

    func testAGetInFlightWhenTheCacheIsClearedStoresNothingAfterwards() async throws {
        for identity in [nil, "me"] as [String?] {
            let sent = Gate(), release = Gate()
            let counter = Counter()
            let transport = MockTransport { request in
                let n = counter.next()
                if n == 1 {
                    await sent.open()
                    await release.wait()
                }
                return (Self.project(n == 1 ? "Before" : "After"),
                        makeHTTPResponse(url: request.url!.absoluteString, statusCode: 200, headers: ["ETag": "\"v\(n)\""]))
            }
            let account = client(transport, identity: identity)
            let read = Task { try await account.projects.get(projectId: 1) }
            await sent.wait()
            try await account.client.clearCache()
            await release.open()
            let answered = try await read.value
            XCTAssertEqual(answered.name, "Before")
            await assertCacheMiss { _ = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly) }
            // A GET that begins after the clear stores as usual.
            _ = try await account.projects.get(projectId: 1)
            let after = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly)
            XCTAssertEqual(after.name, "After", "identity \(identity ?? "nil")")
        }
    }

    func testAResponseThatSaysNoStoreIsNotStoredAndEvictsWhatWas() async throws {
        let transport = server { n, _ in
            n == 1 ? (200, Self.project("Old"), ["ETag": "\"v1\""])
                : (200, Self.project("New"), ["ETag": "\"v2\"", "Cache-Control": "private, no-store"])
        }
        let account = client(transport)
        _ = try await account.projects.get(projectId: 1)
        let fresh = try await account.projects.get(projectId: 1)
        XCTAssertEqual(fresh.name, "New")
        await assertCacheMiss { _ = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly) }
    }

    func testANotModifiedThatSaysNoStoreAnswersFromTheEntryThenEvictsIt() async throws {
        let transport = server { n, _ in
            n == 1 ? (200, Self.project("Old"), ["ETag": "\"v1\""]) : (304, Data(), ["Cache-Control": "no-store"])
        }
        let account = client(transport)
        _ = try await account.projects.get(projectId: 1)
        let answered = try await account.projects.get(projectId: 1)
        XCTAssertEqual(answered.name, "Old")
        await assertCacheMiss { _ = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly) }
    }

    func testAResponseVaryingOnAHeaderTheKeyCannotTellApartIsNotStored() async throws {
        let transport = server { n, _ in
            n == 1 ? (200, Self.project("Tagged"), ["ETag": "\"v1\"", "Vary": "Accept, X-Request-Tag"])
                : (200, Self.project("Plain"), ["ETag": "\"v2\"", "Vary": "Accept, Accept-Encoding, Authorization"])
        }
        let account = client(transport)
        _ = try await account.projects.get(projectId: 1)
        await assertCacheMiss { _ = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly) }
        _ = try await account.projects.get(projectId: 1)
        let plain = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly)
        XCTAssertEqual(plain.name, "Plain")
    }

    func testACacheOnlyReadWithConfigureMissesUnlessAnIdentityBindsThePartition() async throws {
        var withConfigure = Self.cacheOnly
        withConfigure.configure = { _ in }
        let unbound = client(server { _, _ in (200, Self.project("Mine"), ["ETag": "\"v1\""]) })
        _ = try await unbound.projects.get(projectId: 1)
        await assertCacheMiss { _ = try await unbound.projects.get(projectId: 1, requestOptions: withConfigure) }
        let bound = client(server { _, _ in (200, Self.project("Mine"), ["ETag": "\"v1\""]) }, identity: "me")
        _ = try await bound.projects.get(projectId: 1)
        let mine = try await bound.projects.get(projectId: 1, requestOptions: withConfigure)
        XCTAssertEqual(mine.name, "Mine")
    }

    func testNoAuthorizationAndNoIdentityStepsAsideFromTheStore() async throws {
        let store = InMemoryCache()
        let transport = server { _, _ in (200, Self.project("p"), ["ETag": "\"v\""]) }
        let account = BasecampClient(
            auth: CookieAuth(), userAgent: "test-suite",
            config: BasecampConfig(enableRetry: false, cache: store), transport: transport
        ).forAccount("999999999")

        _ = try await account.projects.get(projectId: 1)
        _ = try await account.projects.get(projectId: 1)

        XCTAssertEqual(store.count, 0)
        XCTAssertNil(header(transport, 1, "If-None-Match"))

        // Still nothing is sent under cacheOnly, so observe makes one request
        // and one network emission, never a "cache" emission from the wire.
        await assertCacheMiss { _ = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly) }
        XCTAssertEqual(transport.requests.count, 2)
        let (emissions, _) = await Self.collect(account.observe { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })
        XCTAssertEqual(emissions.map(\.source), [.network])
        XCTAssertEqual(transport.requests.count, 3)
    }

    // MARK: - (4) stale on error

    func testStaleOnRetryableErrorKeepsEntry() async throws {
        let transport = server { n, _ in
            n == 1 ? (200, Self.project("stored"), ["ETag": "\"v1\""]) : (503, Data(), [:])
        }
        let account = client(transport)
        _ = try await account.projects.get(projectId: 1)

        let (emissions, error) = await Self.collect(account.observe { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })

        XCTAssertEqual(emissions.map(\.source), [.cache])
        XCTAssertEqual(emissions.first?.value.name, "stored")
        let apiError = try XCTUnwrap(error as? BasecampError)
        XCTAssertEqual(apiError.httpStatusCode, 503)
        XCTAssertTrue(apiError.isRetryable)

        let requestsBefore = transport.requests.count
        let stillStored = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly)
        XCTAssertEqual(stillStored.name, "stored")
        XCTAssertEqual(transport.requests.count, requestsBefore)
    }

    func testStaleOnErrorAfterRetriesExhausted() async throws {
        let transport = server { n, _ in
            n == 1 ? (200, Self.project("stored"), ["ETag": "\"v1\""]) : (503, Data(), ["Retry-After": "0"])
        }
        let account = client(transport, retry: true)
        _ = try await account.projects.get(projectId: 1)

        let (emissions, error) = await Self.collect(account.observe { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })

        XCTAssertEqual(emissions.map(\.source), [.cache])
        XCTAssertTrue((error as? BasecampError)?.isRetryable ?? false)
        XCTAssertEqual(transport.requests.count, 4, "one priming read and three attempts")
        _ = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly)
    }

    func testRefusalsRemoveTheEntry() async throws {
        for status in [401, 403, 404, 410] {
            let transport = server { n, _ in
                n == 1 ? (200, Self.project("stored"), ["ETag": "\"v1\""]) : (status, Data(), [:])
            }
            let account = client(transport)
            _ = try await account.projects.get(projectId: 1)

            let (emissions, error) = await Self.collect(account.observe { options in
                try await account.projects.get(projectId: 1, requestOptions: options)
            })
            XCTAssertEqual(emissions.map(\.source), [.cache], "status \(status)")
            XCTAssertEqual((error as? BasecampError)?.httpStatusCode, status)

            await assertCacheMiss { _ = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly) }
            XCTAssertEqual(transport.requests.count, 2, "status \(status)")
        }
    }

    func testSuccessWithoutValidatorsRemovesTheEntry() async throws {
        let transport = server { n, _ in
            n == 1 ? (200, Self.project("stored"), ["ETag": "\"v1\""]) : (200, Self.project("fresh"), [:])
        }
        let account = client(transport)
        _ = try await account.projects.get(projectId: 1)
        let fresh = try await account.projects.get(projectId: 1)

        XCTAssertEqual(fresh.name, "fresh")
        await assertCacheMiss { _ = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly) }
    }

    // MARK: - (5) cacheOnly

    func testCacheOnlyHitSendsNothingAndFiresOnlyOperationHooks() async throws {
        let spy = HookSpy()
        let transport = server { _, _ in (200, Self.project("stored"), ["ETag": "\"v1\""]) }
        let account = client(transport, hooks: spy)
        _ = try await account.projects.get(projectId: 1)
        spy.reset()

        let cached = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly)

        XCTAssertEqual(cached.name, "stored")
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(spy.operationStarts, 1)
        XCTAssertEqual(spy.operationErrors.count, 1)
        XCTAssertNil(spy.operationErrors[0])
        XCTAssertEqual(spy.requestStarts, 0)
        XCTAssertTrue(spy.requestEnds.isEmpty)
    }

    func testCacheOnlyMissThrowsAndSendsNothing() async throws {
        let spy = HookSpy()
        let transport = server { _, _ in (200, Self.project("p"), ["ETag": "\"v1\""]) }
        let account = client(transport, hooks: spy)

        await assertCacheMiss { _ = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly) }

        XCTAssertEqual(transport.requests.count, 0)
        XCTAssertEqual(spy.requestStarts, 0)
        XCTAssertEqual(spy.operationStarts, 1)
        guard case .cacheMiss? = spy.operationErrors.first.flatMap({ $0 as? BasecampError }) else {
            return XCTFail("operation end carries cache_miss: \(spy.operationErrors)")
        }
    }

    func testARetryUnderARefreshedCredentialStoresUnderTheRefreshedPartition() async throws {
        let transport = server { n, _ in n == 1 ? (503, Data(), [:]) : (200, Self.project("fresh"), ["ETag": "\"v1\""]) }
        let store = InMemoryCache()
        let account = BasecampClient(
            auth: RotatingAuth(), userAgent: "test-suite",
            config: BasecampConfig(enableRetry: true, cache: store), transport: transport
        ).forAccount("999999999")

        _ = try await account.projects.get(projectId: 1)

        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertEqual(header(transport, 1, "Authorization"), "Bearer rotated-2")
        func partition(_ authorization: String) -> String {
            "credential:" + sha256Hex(Data(authorization.utf8)).prefix(16)
        }
        XCTAssertNil(store.get(partition: partition("Bearer rotated-1"), url: Self.projectURL))
        XCTAssertEqual(store.get(partition: partition("Bearer rotated-2"), url: Self.projectURL)?.etag, "\"v1\"")
    }

    func testCacheOnlyUnderACacheIdentityNeverRunsTheAuthStrategy() async throws {
        let store = InMemoryCache()
        store.set(partition: "me", url: Self.projectURL, response: CachedResponse(
            etag: "\"v1\"", lastModified: nil, body: Self.project("offline"), headers: [:]))
        let transport = server { _, _ in (200, Self.project("network"), [:]) }
        let auth = CountingAuth()
        let account = BasecampClient(
            auth: auth, userAgent: "test-suite",
            config: BasecampConfig(enableRetry: false, cache: store, cacheIdentity: "me"), transport: transport
        ).forAccount("999999999")

        let cached = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly)
        XCTAssertEqual(cached.name, "offline")
        await assertCacheMiss { _ = try await account.projects.get(projectId: 2, requestOptions: Self.cacheOnly) }

        // observe's cache emission survives an auth strategy that cannot run.
        let (emissions, error) = await Self.collect(account.observe { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })
        XCTAssertEqual(emissions.map(\.source), [.cache])
        XCTAssertEqual(emissions.first?.value.name, "offline")
        XCTAssertNotNil(error, "the network pass fails at the auth strategy")

        try await account.client.clearCache()
        XCTAssertEqual(store.count, 0)
        XCTAssertEqual(auth.calls, 1, "only observe's network pass ran the auth strategy")
        XCTAssertEqual(transport.requests.count, 0)
    }

    func testARetryReSignedWithAnotherCredentialReadsValidatorsFromItsOwnPartition() async throws {
        func partition(_ authorization: String) -> String {
            "credential:" + sha256Hex(Data(authorization.utf8)).prefix(16)
        }
        let store = InMemoryCache()
        store.set(partition: partition("Bearer rotated-1"), url: Self.projectURL, response: CachedResponse(
            etag: "\"a\"", lastModified: "Wed, 01 Jan 2025 00:00:00 GMT", body: Self.project("A's"), headers: [:]))
        let transport = server { n, _ in n == 1 ? (503, Data(), [:]) : (200, Self.project("B's"), ["ETag": "\"b\""]) }
        let account = BasecampClient(
            auth: RotatingAuth(), userAgent: "test-suite",
            config: BasecampConfig(enableRetry: true, cache: store), transport: transport
        ).forAccount("999999999")

        let project = try await account.projects.get(projectId: 1)

        XCTAssertEqual(project.name, "B's")
        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertEqual(header(transport, 0, "If-None-Match"), "\"a\"", "attempt 1 is signed A")
        XCTAssertNil(header(transport, 1, "If-None-Match"), "B has no entry, so attempt 2 sends no validators")
        XCTAssertNil(header(transport, 1, "If-Modified-Since"))
        XCTAssertEqual(store.get(partition: partition("Bearer rotated-1"), url: Self.projectURL)?.etag, "\"a\"")
        XCTAssertEqual(store.get(partition: partition("Bearer rotated-2"), url: Self.projectURL)?.etag, "\"b\"")
    }

    func testCallerIfModifiedSinceStepsAsideExceptUnderCacheOnly() async throws {
        let transport = server { n, _ in (200, Self.project("v\(n)"), ["ETag": "\"v\(n)\""]) }
        let store = InMemoryCache()
        let account = client(transport, store: store, identity: "me")
        let since = "Wed, 01 Jan 2025 00:00:00 GMT"
        let conditional = RequestOptions(headers: ["If-Modified-Since": since])

        _ = try await account.projects.get(projectId: 1)
        _ = try await account.projects.get(projectId: 1, requestOptions: conditional)

        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertNil(header(transport, 1, "If-None-Match"), "the store adds no validators")
        XCTAssertEqual(header(transport, 1, "If-Modified-Since"), since)
        XCTAssertEqual(store.get(partition: "me", url: Self.projectURL)?.etag, "\"v1\"", "nor stores the answer")

        let cached = try await account.projects.get(
            projectId: 1, requestOptions: conditional.with(CachePolicy.Key.self, .cacheOnly))
        XCTAssertEqual(cached.name, "v1")
        XCTAssertEqual(transport.requests.count, 2, "cache-only sends nothing")
    }

    func testAConfigureThatMovesTheURLDetachesTheAttemptFromTheStore() async throws {
        let transport = server { n, request in
            let isTwo = request.url!.path.hasSuffix("/projects/2")
            return switch n {
            case 1: (200, Self.project("one"), ["ETag": "\"v1\""])
            case 2: (200, Self.project("two", id: 2), ["ETag": "\"v2\""])
            case 3: (304, Data(), ["ETag": "\"v1\""])
            default: (isTwo ? 500 : 304, Data(), [:])
            }
        }
        let store = InMemoryCache()
        let account = client(transport, store: store, identity: "me")
        let configured = Counter()
        let toTwo = RequestOptions(configure: { request in
            configured.next()
            request.url = URL(string: request.url!.absoluteString.replacingOccurrences(of: "/projects/1", with: "/projects/2"))
        })

        _ = try await account.projects.get(projectId: 1)

        // Moved: no validators from 1's entry, and the answer is not stored under 1.
        let moved = try await account.projects.get(projectId: 1, requestOptions: toTwo)
        XCTAssertEqual(moved.name, "two")
        XCTAssertEqual(transport.requests[1].request.url?.path, "/999999999/projects/2")
        XCTAssertNil(header(transport, 1, "If-None-Match"))
        XCTAssertEqual(store.get(partition: "me", url: Self.projectURL)?.etag, "\"v1\"")
        XCTAssertEqual(store.count, 1)

        // A 304 to a moved request is the wire's, not answered from 1's entry.
        do {
            _ = try await account.projects.get(projectId: 1, requestOptions: toTwo)
            XCTFail("a 304 to a moved request is not a cached 200")
        } catch {}
        XCTAssertEqual(store.get(partition: "me", url: Self.projectURL)?.etag, "\"v1\"", "nor removes the entry")

        // Cache-only answers for the read's URL and runs no configure.
        let before = configured.next()
        let cached = try await account.projects.get(
            projectId: 1, requestOptions: toTwo.with(CachePolicy.Key.self, .cacheOnly))
        XCTAssertEqual(cached.name, "one")
        XCTAssertEqual(configured.next(), before + 1, "configure did not run")
        XCTAssertEqual(transport.requests.count, 3)

        // A configure that leaves the URL alone still revalidates and caches.
        let tagged = RequestOptions(configure: { $0.setValue("1", forHTTPHeaderField: "X-Trace") })
        let same = try await account.projects.get(projectId: 1, requestOptions: tagged)
        XCTAssertEqual(same.name, "one", "the 304 is answered from the store")
        XCTAssertEqual(header(transport, 3, "If-None-Match"), "\"v1\"")
    }

    func testAConfigureThatSwapsTheCredentialDetachesTheAttemptFromTheStore() async throws {
        for identity in [nil, "me"] as [String?] {
            let transport = server { n, _ in
                switch n {
                case 1: (200, Self.project("mine"), ["ETag": "\"mine\""])
                case 2: (200, Self.project("theirs"), ["ETag": "\"theirs\""])
                default: (304, Data(), ["ETag": "\"mine\""])
                }
            }
            let store = InMemoryCache()
            let account = client(transport, store: store, identity: identity)
            let asOther = RequestOptions(configure: { $0.setValue("Bearer other", forHTTPHeaderField: "Authorization") })

            _ = try await account.projects.get(projectId: 1)
            let theirs = try await account.projects.get(projectId: 1, requestOptions: asOther)
            XCTAssertEqual(theirs.name, "theirs")
            XCTAssertEqual(header(transport, 1, "Authorization"), "Bearer other")
            XCTAssertNil(header(transport, 1, "If-None-Match"), "no validators from the plan's partition")
            XCTAssertEqual(store.count, 1, "the other credential's answer is not stored")
            let cached = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly)
            XCTAssertEqual(cached.name, "mine")

            // A 304 to the other credential is the wire's, not the plan's stored body.
            do {
                _ = try await account.projects.get(projectId: 1, requestOptions: asOther)
                XCTFail("a 304 to another credential is not a cached 200")
            } catch {}
            XCTAssertNil(header(transport, 2, "If-None-Match"))
        }
    }

    func testAValidatorOfConfiguresOwnIsNotAnsweredFromTheStore() async throws {
        for policy in [CachePolicy.default, .networkOnly] {
            let transport = server { n, _ in
                n == 1 ? (200, Self.project("one"), ["ETag": "\"v1\""]) : (304, Data(), ["ETag": "\"v2\""])
            }
            let store = InMemoryCache()
            let account = client(transport, store: store, identity: "me")
            _ = try await account.projects.get(projectId: 1)
            let own = RequestOptions(configure: { $0.setValue("\"v2\"", forHTTPHeaderField: "If-None-Match") })
                .with(CachePolicy.Key.self, policy)
            do {
                _ = try await account.projects.get(projectId: 1, requestOptions: own)
                XCTFail("a 304 to configure's own validator is not a cached 200")
            } catch {}
            XCTAssertEqual(header(transport, 1, "If-None-Match"), "\"v2\"")
            XCTAssertEqual(store.get(partition: "me", url: Self.projectURL)?.etag, "\"v1\"")
        }
    }

    func testAConfigureThatRemovesTheCredentialUnderAnIdentityStoresNothing() async throws {
        let transport = server { _, _ in (200, Self.project("anon"), ["ETag": "\"anon\""]) }
        let store = InMemoryCache()
        let account = client(transport, store: store, identity: "me")
        _ = try await account.projects.get(
            projectId: 1,
            requestOptions: RequestOptions(configure: { $0.setValue(nil, forHTTPHeaderField: "Authorization") }))
        XCTAssertNil(header(transport, 0, "Authorization"))
        XCTAssertEqual(store.count, 0)
    }

    func testAConfigureThatChangesTheMethodIsRefusedAndTheEntryStays() async throws {
        let transport = server { _, _ in (200, Self.project("one"), ["ETag": "\"one\""]) }
        let store = InMemoryCache()
        let account = client(transport, store: store)
        _ = try await account.projects.get(projectId: 1)
        do {
            _ = try await account.projects.get(projectId: 1, requestOptions: RequestOptions(configure: { $0.httpMethod = "PUT" }))
            XCTFail("expected usage")
        } catch let error as BasecampError {
            guard case .usage = error else { return XCTFail("expected usage, got \(error)") }
        }
        XCTAssertEqual(transport.requests.count, 1)
        let cached = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly)
        XCTAssertEqual(cached.name, "one")
    }

    func testAConfigureThatMovesAFollowUpPageDetachesThatPage() async throws {
        let transport = server { n, request in
            let isPage2 = request.url!.query?.contains("page=2") == true
            switch n {
            case 1: return (200, Self.projects(["a"], from: 1), ["ETag": "\"p1\"", "Link": "<\(Self.page2URL)>; rel=\"next\""])
            case 2: return (200, Self.projects(["b"], from: 2), ["ETag": "\"p2\""])
            default:
                return isPage2
                    ? (200, Self.projects(["b2"], from: 2), ["ETag": "\"p2b\""])
                    : (304, Data(), [:])
            }
        }
        let store = InMemoryCache()
        let account = client(transport, store: store, identity: "me")
        let movePage2 = RequestOptions(configure: { request in
            if request.url!.query?.contains("page=2") == true {
                request.url = URL(string: request.url!.absoluteString + "&trace=1")
            }
        })

        _ = try await account.projects.list()
        let walked = try await account.projects.list(requestOptions: movePage2)

        XCTAssertEqual(walked.map(\.name), ["a", "b2"])
        XCTAssertEqual(transport.requests.count, 4)
        XCTAssertEqual(header(transport, 2, "If-None-Match"), "\"p1\"", "page 1 still revalidates")
        XCTAssertNil(header(transport, 3, "If-None-Match"), "the moved page carries no validators")
        XCTAssertEqual(store.get(partition: "me", url: Self.page2URL)?.etag, "\"p2\"", "nor is it stored")
    }

    func testCacheOnlyIgnoresCallerIfNoneMatchAndNeverSends() async throws {
        let transport = server { _, _ in (200, Self.project("stored"), ["ETag": "\"v1\""]) }
        let account = client(transport)
        let conditionalCacheOnly = RequestOptions(headers: ["If-None-Match": "\"mine\""])
            .with(CachePolicy.Key.self, .cacheOnly)

        // Nothing stored: cache_miss, nothing sent.
        await assertCacheMiss { _ = try await account.projects.get(projectId: 1, requestOptions: conditionalCacheOnly) }
        XCTAssertEqual(transport.requests.count, 0)

        // Stored: answered from the store, nothing sent.
        _ = try await account.projects.get(projectId: 1)
        let cached = try await account.projects.get(projectId: 1, requestOptions: conditionalCacheOnly)
        XCTAssertEqual(cached.name, "stored")
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testPolicyDoesNotAffectNonGET() async throws {
        let transport = server { _, _ in (204, Data(), [:]) }
        let account = client(transport)
        try await account.projects.trash(projectId: 1, requestOptions: Self.cacheOnly)
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertNil(header(transport, 0, "Cache-Control"))
    }

    // MARK: - (6) networkOnly

    func testNetworkOnlySendsNoValidatorsAndStores() async throws {
        let transport = server { n, _ in
            n == 1
                ? (200, Self.project("old"), ["ETag": "\"v1\"", "Last-Modified": "Wed, 01 Jan 2025 00:00:00 GMT"])
                : (200, Self.project("new"), ["ETag": "\"v2\""])
        }
        let account = client(transport)
        _ = try await account.projects.get(projectId: 1)

        let fresh = try await account.projects.get(projectId: 1, requestOptions: Self.networkOnly)

        XCTAssertEqual(fresh.name, "new")
        XCTAssertNil(header(transport, 1, "If-None-Match"))
        XCTAssertNil(header(transport, 1, "If-Modified-Since"))
        XCTAssertNil(header(transport, 1, "Cache-Control"), "with a store the SDK acts on the policy itself")
        let stored = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly)
        XCTAssertEqual(stored.name, "new")
    }

    // MARK: - (7) corrupt entries

    func testCorruptEntryAnswered304IsRefetchedUnconditionally() async throws {
        let store = InMemoryCache()
        store.set(partition: "me", url: Self.projectURL,
                      response: CachedResponse(etag: "\"bad\"", lastModified: nil, body: Data("{ not json".utf8)))
        let transport = server { n, _ in
            n == 1 ? (304, Data(), [:]) : (200, Self.project("good"), ["ETag": "\"good\""])
        }
        let account = client(transport, store: store, identity: "me")

        let value = try await account.projects.get(projectId: 1)

        XCTAssertEqual(value.name, "good")
        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertEqual(header(transport, 0, "If-None-Match"), "\"bad\"")
        XCTAssertNil(header(transport, 1, "If-None-Match"), "the refetch is networkOnly")
        XCTAssertEqual(transport.requests[1].requestOptions?[CachePolicy.Key.self], .networkOnly)
        XCTAssertEqual(store.get(partition: "me", url: Self.projectURL)?.etag, "\"good\"")
    }

    func testCorruptEntryUnderCacheOnlyIsAMissAndRemoved() async throws {
        let store = InMemoryCache()
        store.set(partition: "me", url: Self.projectURL,
                      response: CachedResponse(etag: "\"bad\"", lastModified: nil, body: Data("[]".utf8)))
        let transport = server { _, _ in (200, Self.project("p"), [:]) }
        let account = client(transport, store: store, identity: "me")

        await assertCacheMiss { _ = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly) }

        XCTAssertEqual(transport.requests.count, 0)
        XCTAssertNil(store.get(partition: "me", url: Self.projectURL))
    }

    func testCorruptStoredSecondPageIsRefetchedDuringWalk() async throws {
        let store = InMemoryCache()
        store.set(partition: "me", url: Self.listURL, response: CachedResponse(
            etag: "\"p1\"", lastModified: nil, body: Self.projects(["a"], from: 1),
            headers: ["Link": "<\(Self.page2URL)>; rel=\"next\"", "X-Total-Count": "2"]))
        store.set(partition: "me", url: Self.page2URL,
                      response: CachedResponse(etag: "\"p2\"", lastModified: nil, body: Data("{".utf8)))
        let transport = server { n, _ in
            n < 3 ? (304, Data(), [:]) : (200, Self.projects(["b"], from: 2), ["ETag": "\"p2b\""])
        }
        let account = client(transport, store: store, identity: "me")

        let list = try await account.projects.list()

        XCTAssertEqual(list.map(\.name), ["a", "b"])
        XCTAssertEqual(transport.requests.map { $0.request.url!.absoluteString }, [Self.listURL, Self.page2URL, Self.page2URL])
        XCTAssertNil(header(transport, 2, "If-None-Match"))
    }

    func testCorruptStoredWrapperIsRefetched() async throws {
        let store = InMemoryCache()
        let url = "https://3.basecampapi.com/999999999/reports/users/progress/7.json"
        // The items decode; the wrapper's person does not.
        store.set(partition: "me", url: url, response: CachedResponse(
            etag: "\"bad\"", lastModified: nil, body: Data(#"{"events": [], "person": "nope"}"#.utf8)))
        let good = Data(#"{"events": [], "person": {"id": 7, "name": "Victor Cooper", "personable_type": "User"}}"#.utf8)
        let transport = server { n, _ in n == 1 ? (304, Data(), [:]) : (200, good, ["ETag": "\"good\""]) }
        let account = client(transport, store: store, identity: "me")

        let result = try await account.reports.personProgress(personId: 7)

        XCTAssertEqual(result.person.name, "Victor Cooper")
        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertNil(header(transport, 1, "If-None-Match"))
    }

    func testEntryWithoutValidatorsOrAThrowingStoreIsAMiss() async throws {
        let store = InMemoryCache()
        store.set(partition: "me", url: Self.projectURL,
                      response: CachedResponse(etag: nil, lastModified: nil, body: Self.project("x")))
        let transport = server { _, _ in (200, Self.project("p"), [:]) }
        await assertCacheMiss {
            _ = try await self.client(transport, store: store, identity: "me")
                .projects.get(projectId: 1, requestOptions: Self.cacheOnly)
        }
        XCTAssertNil(store.get(partition: "me", url: Self.projectURL), "a validator-less entry is removed")

        let failing = client(transport, store: ThrowingStore(), identity: "me")
        let value = try await failing.projects.get(projectId: 1)
        XCTAssertEqual(value.name, "p", "a store that throws never fails the call")
        XCTAssertNil(header(transport, 0, "If-None-Match"))
    }

    // MARK: - (8) no store

    func testNoStoreSendsDirectiveAndTransportSeesKey() async throws {
        let transport = server { _, _ in (200, Self.project("p"), [:]) }
        let account = client(transport, store: nil)

        _ = try await account.projects.get(projectId: 1, requestOptions: Self.cacheOnly)
        _ = try await account.projects.get(projectId: 1, requestOptions: Self.networkOnly)
        _ = try await account.projects.get(projectId: 1)
        _ = try await account.projects.get(
            projectId: 1,
            requestOptions: RequestOptions(headers: ["Cache-Control": "max-age=0"]).with(CachePolicy.Key.self, .cacheOnly))

        XCTAssertEqual(header(transport, 0, "Cache-Control"), "only-if-cached")
        XCTAssertEqual(transport.requests[0].requestOptions?[CachePolicy.Key.self], .cacheOnly)
        XCTAssertEqual(header(transport, 1, "Cache-Control"), "no-cache")
        XCTAssertEqual(transport.requests[1].requestOptions?[CachePolicy.Key.self], .networkOnly)
        XCTAssertNil(header(transport, 2, "Cache-Control"))
        XCTAssertEqual(header(transport, 3, "Cache-Control"), "max-age=0", "the caller's header wins")
    }

    func testNoStoreDirectiveReachesEveryPageOfAWalk() async throws {
        let transport = server { n, _ in
            n == 1
                ? (200, Self.projects(["a"], from: 1), ["Link": "<\(Self.page2URL)>; rel=\"next\""])
                : (200, Self.projects(["b"], from: 2), [:])
        }
        let account = client(transport, store: nil)
        _ = try await account.projects.list(requestOptions: Self.cacheOnly)
        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertEqual(header(transport, 1, "Cache-Control"), "only-if-cached")
    }

    // MARK: - (9) construction

    func testPersistentStoreWithoutIdentityIsUsage() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        assertUsage { _ = try BasecampConfig(cache: FileCache(directory: directory)).resolvedCache() }
        assertUsage { _ = try BasecampConfig(enableCache: true, cacheIdentity: "").resolvedCache() }
        assertUsage { _ = try BasecampConfig(enableCache: true, cacheIdentity: "credential:abc").resolvedCache() }
        XCTAssertTrue(try BasecampConfig(cache: FileCache(directory: directory), cacheIdentity: "u1").resolvedCache() is FileCache)
        XCTAssertTrue(try BasecampConfig(enableCache: true).resolvedCache() is InMemoryCache)
        XCTAssertNil(try BasecampConfig().resolvedCache())
        let mine = InMemoryCache()
        XCTAssertTrue(try BasecampConfig(enableCache: true, cache: mine).resolvedCache() as AnyObject === mine,
                      "a store wins over enableCache")
    }

    private func assertUsage(_ body: () throws -> Void, line: UInt = #line) {
        XCTAssertThrowsError(try body(), line: line) { error in
            guard case .usage? = error as? BasecampError else {
                return XCTFail("expected usage, got \(error)", line: line)
            }
        }
    }
}

// MARK: - Helpers

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func next() -> Int { lock.withLock { value += 1; return value } }
}

/// Signs each attempt with a new bearer token, as a refreshing provider would.
private struct RotatingAuth: AuthStrategy {
    let counter = Counter()
    func authenticate(_ request: inout URLRequest) async throws {
        request.setValue("Bearer rotated-\(counter.next())", forHTTPHeaderField: "Authorization")
    }
}

/// Counts its calls and fails each one, as a provider refreshing an expired
/// token while offline would.
private final class CountingAuth: AuthStrategy, @unchecked Sendable {
    struct Offline: Error {}
    private let lock = NSLock()
    private var count = 0
    var calls: Int { lock.withLock { count } }
    func authenticate(_ request: inout URLRequest) async throws {
        lock.withLock { count += 1 }
        throw Offline()
    }
}

private struct CookieAuth: AuthStrategy {
    func authenticate(_ request: inout URLRequest) async throws {
        request.setValue("session=1", forHTTPHeaderField: "Cookie")
    }
}

private final class ThrowingStore: ResponseCache, @unchecked Sendable {
    struct Failure: Error {}
    var persistent: Bool { false }
    func get(partition: String, url: String) throws -> CachedResponse? { throw Failure() }
    func set(partition: String, url: String, response: CachedResponse) throws { throw Failure() }
    func remove(partition: String, url: String) throws { throw Failure() }
    func clear(partition: String) throws { throw Failure() }
    func clearAll() throws { throw Failure() }
}

private final class HookSpy: BasecampHooks, @unchecked Sendable {
    private let lock = NSLock()
    private var _operationStarts = 0
    private var _operationErrors: [(any Error)?] = []
    private var _requestStarts = 0
    private var _requestEnds: [RequestResult] = []

    var operationStarts: Int { lock.withLock { _operationStarts } }
    var operationErrors: [(any Error)?] { lock.withLock { _operationErrors } }
    var requestStarts: Int { lock.withLock { _requestStarts } }
    var requestEnds: [RequestResult] { lock.withLock { _requestEnds } }

    func reset() {
        lock.withLock {
            _operationStarts = 0; _operationErrors = []; _requestStarts = 0; _requestEnds = []
        }
    }

    func onOperationStart(_ info: OperationInfo) { lock.withLock { _operationStarts += 1 } }
    func onOperationEnd(_ info: OperationInfo, result: OperationResult) { lock.withLock { _operationErrors.append(result.error) } }
    func onRequestStart(_ info: RequestInfo) { lock.withLock { _requestStarts += 1 } }
    func onRequestEnd(_ info: RequestInfo, result: RequestResult) { lock.withLock { _requestEnds.append(result) } }
    func onRetry(_ info: RequestInfo, attempt: Int, error: any Error, delaySeconds: TimeInterval) {}
}

/// Opens once; every waiter, before or after, then proceeds.
private actor Gate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func open() {
        isOpen = true
        waiters.forEach { $0.resume() }
        waiters = []
    }

    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { waiters.append($0) }
    }
}
