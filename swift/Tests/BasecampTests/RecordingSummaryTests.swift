import XCTest

@testable import Basecamp
@testable import BasecampSDKCore
@testable import BasecampMentions
@testable import BasecampRecordingSummaries

/// The half of the recording-summary contract the shared fixture cannot reach.
///
/// `conformance/tests/recording_summary.json` pins the routing matrix, the
/// projection, and the happy and unhappy paths of Campfire discovery, and those
/// are not restated here. What is restated here is everything that needs a wire
/// shape the fixture has no way to script: a bucket the read disagrees with, a
/// bucket with more visible Campfires than one call may try, a listing past its
/// cap, a Ping standing in for the project dock, and the bucket cache
/// actually being reused between two calls.
final class RecordingSummaryTests: XCTestCase {
    private let accountId = "999999999"

    // MARK: - Routing, before any request

    func testRefusesAnEventTypeThatNamesNoRecordingType() async throws {
        let server = RecordingServer()
        let account = makeTestAccountClient(transport: server.makeTransport())

        await assertSummarizeFails(
            account,
            RecordingRef(bucketId: 1, recordingId: 2, eventType: "boost.created")
        ) { error in
            guard case .noRecordingType(let ref) = error else {
                return XCTFail("expected noRecordingType, got \(error)")
            }
            XCTAssertEqual(ref.routingKey, "boost.created")
            XCTAssertTrue(error.message.contains("names no recording type"), error.message)
        }
        XCTAssertEqual(server.paths, [], "the refusal happens before any request")
    }

    func testRefusesATypeOutsideTheRoutingTable() async throws {
        let server = RecordingServer()
        let account = makeTestAccountClient(transport: server.makeTransport())

        for ref in [
            // Readable in this SDK, deliberately not routed.
            RecordingRef(bucketId: 1, recordingId: 2, recordingType: "Timesheet::Entry"),
            // Not a feed type at all: a subject with no action.
            RecordingRef(bucketId: 1, recordingId: 2, eventType: "comment"),
            // An action with no subject.
            RecordingRef(bucketId: 1, recordingId: 2, eventType: ".created"),
            // Neither field carries anything.
            RecordingRef(bucketId: 1, recordingId: 2),
        ] {
            await assertSummarizeFails(account, ref) { error in
                guard case .unknownRecordingType = error else {
                    return XCTFail("expected unknownRecordingType for \(ref), got \(error)")
                }
            }
        }
        XCTAssertEqual(server.paths, [])
    }

    /// Routing is decided over UTF-8 BYTES and over Go's whitespace set, and
    /// each of the three comparisons it makes was wrong in a different way.
    ///
    ///   * `CharacterSet.whitespacesAndNewlines` is Go's `unicode.IsSpace` PLUS
    ///     U+200B ZERO WIDTH SPACE. One scalar, and it runs the permissive way:
    ///     a recording type of `"\u{200B}"` is a type Go cannot route, and it
    ///     trimmed to nothing here, fell through to the event type, and ISSUED
    ///     A READ.
    ///   * `hasPrefix` walks grapheme clusters, so a combining mark on the
    ///     prefix's last character hides it — `"Chat::Lines::\u{0301}RichText"`
    ///     is a chat line Go routes and this refused.
    ///   * `lastIndex(of: ".")` the same, for the feed type's separator.
    ///
    /// Two directions from three lines, and the first of them reaches the
    /// network: routing is what decides whether a request happens at all.
    func testRoutingComparesBytesAndGosWhitespace() async throws {
        let server = RecordingServer()
        let account = makeTestAccountClient(transport: server.makeTransport())

        for ref in [
            // A zero-width space is not whitespace to Go, so these are types it
            // cannot route — and no request may leave for them.
            RecordingRef(
                bucketId: 1, recordingId: 2, eventType: "comment.created",
                recordingType: "\u{200B}"),
            RecordingRef(
                bucketId: 1, recordingId: 2, eventType: "comment.created",
                recordingType: "\u{200B}Comment"),
            RecordingRef(bucketId: 1, recordingId: 2, eventType: "\u{200B}comment.created"),
        ] {
            await assertSummarizeFails(account, ref) { error in
                guard case .unknownRecordingType = error else {
                    return XCTFail("expected unknownRecordingType for \(ref), got \(error)")
                }
            }
        }
        XCTAssertEqual(server.paths, [], "a type Go cannot route must not reach the network")

        // The whitespace Go DOES trim still trims, or a type read off a
        // line-terminated field stops routing.
        XCTAssertEqual(
            try RecordingsService.route(
                RecordingRef(bucketId: 1, recordingId: 2, recordingType: "Comment\n\t ")),
            .comment)
        // And a mark inside the prefix or on the dot is not the prefix or the
        // dot, here as in Go — asserted as the KIND Go routes to, because
        // "does not throw" is satisfied by routing to the wrong read.
        XCTAssertEqual(
            try RecordingsService.route(
                RecordingRef(
                    bucketId: 1, recordingId: 2, recordingType: "Chat::Lines::\u{0301}RichText")),
            .chatLine)
        XCTAssertEqual(
            try RecordingsService.route(
                RecordingRef(bucketId: 1, recordingId: 2, eventType: "comment.\u{0301}created")),
            .comment)
    }

    /// The routing tables are looked up by BYTES, because Swift `String` keys
    /// compare by canonical equivalence and Go's map keys do not.
    ///
    /// Exactly three scalars decompose to pure ASCII — U+037E is `;`, U+1FEF is
    /// a backtick, U+212A KELVIN SIGN is `K` — and one of them reaches a key
    /// here. `"\u{212A}anban::Card"` is a recording type Go refuses before any
    /// request, and it matched `"Kanban::Card"` and issued a read.
    ///
    /// This sat one line below the `hasPrefix` that was moved to bytes in the
    /// commit before: the lookups the byte comparisons FEED were left as they
    /// were.
    func testTheRoutingTablesAreLookedUpByBytes() async throws {
        let server = RecordingServer()
        let account = makeTestAccountClient(transport: server.makeTransport())

        for type in [
            "\u{212A}anban::Card", "\u{212A}anban::Step", "\u{212A}anban::Board",
            "\u{212A}anban::Column",
        ] {
            await assertSummarizeFails(
                account, RecordingRef(bucketId: 1, recordingId: 2, recordingType: type)
            ) { error in
                guard case .unknownRecordingType = error else {
                    return XCTFail("expected unknownRecordingType for \(type), got \(error)")
                }
            }
        }
        XCTAssertEqual(server.paths, [], "a type Go cannot route must not reach the network")

        // The ASCII spellings still route, or the fix is a refusal rather than a
        // comparison.
        XCTAssertEqual(
            try RecordingsService.route(
                RecordingRef(bucketId: 1, recordingId: 2, recordingType: "Kanban::Card")),
            .card)
        XCTAssertEqual(
            try RecordingsService.route(
                RecordingRef(bucketId: 1, recordingId: 2, eventType: "card.created")),
            .card)
    }

    func testTheRecordingTypeWinsOverTheEventType() async throws {
        let server = RecordingServer()
        let account = makeTestAccountClient(transport: server.makeTransport())

        // A pointer whose event type would route to a comment and whose
        // recording type says message: the more exact of the two wins.
        _ = try await account.recordings.summarize(
            RecordingRef(
                bucketId: 1, recordingId: 7, eventType: "comment.created",
                recordingType: "Message"))

        XCTAssertEqual(server.paths, ["/\(accountId)/messages/7.json"])
    }

    /// Go trims with `strings.TrimSpace`, which takes newlines too. A type read
    /// off a line-terminated feed field must still route, and a whitespace-only
    /// recording type must read as ABSENT so the event type is consulted —
    /// otherwise a pointer Go resolves becomes a refusal here.
    func testRoutingTrimsTheWhitespaceGoTrims() async throws {
        let server = RecordingServer()
        let account = makeTestAccountClient(transport: server.makeTransport())

        _ = try await account.recordings.summarize(
            RecordingRef(bucketId: 1, recordingId: 7, recordingType: "Comment\n"))
        _ = try await account.recordings.summarize(
            RecordingRef(bucketId: 1, recordingId: 7, eventType: "comment.created\n"))
        _ = try await account.recordings.summarize(
            RecordingRef(
                bucketId: 1, recordingId: 7, eventType: "comment.created",
                recordingType: "\n \t"))

        XCTAssertEqual(
            server.paths, Array(repeating: "/\(accountId)/comments/7.json", count: 3))
    }

    /// The projection is one shape across every SDK, so a nested identity the
    /// payload did not carry is ABSENT rather than an object of empty fields.
    func testAnAllZeroParentAndAnEmptyAssigneeListAreAbsent() async throws {
        let server = RecordingServer(emptyParent: true)
        let account = makeTestAccountClient(transport: server.makeTransport())

        let summary = try await account.recordings.summarize(
            RecordingRef(bucketId: 1, recordingId: 7, recordingType: "Comment"))

        XCTAssertNil(summary.parent, "an id-less, title-less parent is not a parent")
        XCTAssertNotNil(summary.bucket, "the bucket this one does carry stays")
        XCTAssertNil(summary.assignees, "a comment has none, and none is absent, not []")

        let encoded = try XCTUnwrap(
            String(data: try BaseService.encoder.encode(summary), encoding: .utf8))
        XCTAssertFalse(encoded.contains("\"parent\""), encoded)
        XCTAssertFalse(encoded.contains("\"assignees\""), encoded)
    }

    /// A server-sent empty assignee list stays an empty list, as Go's
    /// `omitzero` keeps it; only an absent list is left out.
    func testAServerSentEmptyAssigneeListStaysEmpty() async throws {
        let todo: [String: Any] = [
            "id": 9, "status": "active", "visible_to_clients": false, "inherits_status": true,
            "title": "Buy milk", "type": "Todo", "content": "Buy milk", "completed": false,
            "created_at": "2026-01-01T00:00:00Z", "updated_at": "2026-01-01T00:00:00Z",
            "url": "https://3.basecampapi.com/999999999/buckets/1/todos/9.json",
            "app_url": "https://3.basecamp.com/999999999/buckets/1/todos/9",
            "parent": [
                "id": 2, "title": "Todolist", "type": "Todolist",
                "url": "https://3.basecampapi.com/999999999/buckets/1/todolists/2.json",
                "app_url": "https://3.basecamp.com/999999999/buckets/1/todolists/2",
            ] as [String: Any],
            "bucket": ["id": 1, "name": "Project", "type": "Project"] as [String: Any],
            "creator": ["id": 1, "name": "Test User"] as [String: Any],
            "description": "", "description_attachments": [] as [Any],
            "completion_subscribers": [] as [Any],
            "assignees": [] as [Any],
        ]
        let body = try JSONSerialization.data(withJSONObject: todo)
        let account = makeTestAccountClient(
            transport: MockTransport { request in
                (
                    body,
                    makeHTTPResponse(
                        url: request.url!.absoluteString, statusCode: 200,
                        headers: ["Content-Type": "application/json"])
                )
            })

        let summary = try await account.recordings.summarize(
            RecordingRef(bucketId: 1, recordingId: 9, recordingType: "Todo"))

        XCTAssertEqual(summary.assignees?.count, 0, "[] from the server is an empty list, not absent")
        let encoded = try XCTUnwrap(
            String(data: try BaseService.encoder.encode(summary), encoding: .utf8))
        XCTAssertTrue(encoded.contains("\"assignees\":[]"), encoded)
    }

    func testRequiresBothIds() async {
        let server = RecordingServer()
        let account = makeTestAccountClient(transport: server.makeTransport())

        for ref in [
            RecordingRef(bucketId: 0, recordingId: 2, recordingType: "Comment"),
            RecordingRef(bucketId: 1, recordingId: 0, recordingType: "Comment"),
        ] {
            do {
                _ = try await account.recordings.summarize(ref)
                XCTFail("expected a usage error for \(ref)")
            } catch let error as BasecampError {
                guard case .usage = error else { return XCTFail("expected usage, got \(error)") }
            } catch {
                XCTFail("expected a BasecampError, got \(error)")
            }
        }
        XCTAssertEqual(server.paths, [])
    }

    func testTheDocumentedTypeListsMatchTheRoutingTable() {
        let types = RecordingsService.summarizableRecordingTypes
        XCTAssertEqual(types, types.sorted())
        XCTAssertTrue(types.contains("Chat::Lines::*"), "the subtypes share one prefix")
        XCTAssertTrue(types.contains("Kanban::Card"))
        XCTAssertFalse(types.contains("Timesheet::Entry"), "the set is deliberate, not exhaustive")
        XCTAssertEqual(
            types.count, RecordingsService.summarizableTypes.count + 1,
            "every routed type is listed, plus the chat-line prefix")

        XCTAssertEqual(
            RecordingsService.summarizableEventTypes,
            ["card.*", "chat.line.*", "comment.*", "message.*", "todo.*"],
            "boost is absent on purpose — it names no recording type")
    }

    // MARK: - Bucket check

    func testRefusesARecordingFromAnotherBucket() async throws {
        let server = RecordingServer(commentBucketId: 4242)
        let account = makeTestAccountClient(transport: server.makeTransport())

        await assertSummarizeFails(
            account, RecordingRef(bucketId: 1, recordingId: 7, recordingType: "Comment")
        ) { error in
            guard case .bucketMismatch(let ref, let actual) = error else {
                return XCTFail("expected bucketMismatch, got \(error)")
            }
            XCTAssertEqual(ref.bucketId, 1)
            XCTAssertEqual(actual, 4242)
        }
    }

    // MARK: - Chat-line content

    func testOnlyARichTextChatLineCanCarryAMention() async throws {
        // The same content under two subtypes. A Text line's content was
        // HTML-escaped on the way out, so a literal tag in it is text.
        let sgid = "eyJfcmFpbHMiOnsiZGF0YSI6ImdpZDovL2JjMy9QZXJzb24vNDIiLCJwdXIiOiJhdHRhY2hhYmxlIn19"
        let markup = "<bc-attachment sgid=\"\(sgid)\"></bc-attachment>"

        for (type, expected) in [("Chat::Lines::Text", [Int]()), ("Chat::Lines::RichText", [42])] {
            let server = RecordingServer(
                dockCampfireIds: [10], lineType: type, lineContent: markup)
            let account = makeTestAccountClient(transport: server.makeTransport())

            let summary = try await account.recordings.summarize(
                RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created"))

            XCTAssertEqual(summary.mentionedPersonIds, expected, "for \(type)")
            XCTAssertEqual(summary.campfireId, 10, "the reply destination is reported")
        }
    }

    // MARK: - Campfire discovery

    func testReadsTheDockOnceForTwoLinesInTheSameBucket() async throws {
        let server = RecordingServer(dockCampfireIds: [10])
        let account = makeTestAccountClient(transport: server.makeTransport())

        for recordingId in [7, 8] {
            _ = try await account.recordings.summarize(
                RecordingRef(
                    bucketId: 1, recordingId: recordingId, eventType: "chat.line.created"))
        }

        XCTAssertEqual(
            server.paths.filter { $0.hasSuffix("/projects/1.json") }.count, 1,
            "the second line is answered from the cached dock")
        XCTAssertEqual(
            server.paths.filter { $0.hasSuffix("/chats.json") }.count, 0,
            "the listing is never fetched once the dock has answered")
        XCTAssertFalse(
            server.paths.contains { $0.contains("/circles/") }, "a project never pays for a Ping read")
    }

    func testACallWithACachePolicyDiscoversThroughAnIndexOfItsOwn() async throws {
        let server = RecordingServer(dockCampfireIds: [10])
        let account = makeTestAccountClient(transport: server.makeTransport())
        let ref = RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created")
        let dockReads = { server.paths.filter { $0.hasSuffix("/projects/1.json") }.count }

        _ = try await account.recordings.summarize(
            ref, requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
        _ = try await account.recordings.summarize(
            ref, requestOptions: RequestOptions().with(CachePolicy.Key.self, .networkOnly))
        XCTAssertEqual(dockReads(), 2, "the network pass reads the dock itself, not the cache pass's")

        _ = try await account.recordings.summarize(ref)
        XCTAssertEqual(dockReads(), 3, "nor did either pass fill the shared index")
        _ = try await account.recordings.summarize(ref)
        XCTAssertEqual(dockReads(), 3, "default calls still share it")
    }

    private enum Identity: RequestOptionKey { typealias Value = String }

    /// An app's identity, a configure hook or a caller Cache-Control can
    /// change what a discovery read sees, so such a call discovers through an
    /// index of its own: one identity's dock never answers another's call.
    func testACallWithValuesConfigureOrCacheControlDiscoversThroughAnIndexOfItsOwn() async throws {
        let server = RecordingServer(dockCampfireIds: [10])
        let account = makeTestAccountClient(transport: server.makeTransport())
        let ref = RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created")
        let dockReads = { server.paths.filter { $0.hasSuffix("/projects/1.json") }.count }

        _ = try await account.recordings.summarize(ref, requestOptions: RequestOptions().with(Identity.self, "a"))
        _ = try await account.recordings.summarize(ref, requestOptions: RequestOptions().with(Identity.self, "b"))
        XCTAssertEqual(dockReads(), 2, "identity b does not reuse identity a's dock")
        _ = try await account.recordings.summarize(ref, requestOptions: RequestOptions(configure: { _ in }))
        XCTAssertEqual(dockReads(), 3)
        _ = try await account.recordings.summarize(
            ref, requestOptions: RequestOptions(headers: ["cache-control": "max-age=0"]))
        XCTAssertEqual(dockReads(), 4)

        _ = try await account.recordings.summarize(ref, requestOptions: RequestOptions(headers: ["X-Trace": "1"]))
        _ = try await account.recordings.summarize(ref)
        XCTAssertEqual(dockReads(), 5, "a plain header shares the index, and none of the above filled it")
    }

    /// Under an app executor no call shares the index, even one with no
    /// request options: the executor authenticates each request itself and
    /// may choose the identity from state the SDK never sees.
    func testAnExecutorChoosingTheIdentityFromItsOwnStateNeverSharesTheIndex() async throws {
        final class Current: @unchecked Sendable {
            private let lock = NSLock()
            private var _who = "a"
            var who: String {
                get { lock.withLock { _who } }
                set { lock.withLock { _who = newValue } }
            }
        }
        let current = Current()
        // Each identity's dock lists only its own Campfire, and only that
        // Campfire holds the line for it.
        let servers = ["a": RecordingServer(dockCampfireIds: [10]), "b": RecordingServer(dockCampfireIds: [20])]
        let routes = servers.mapValues { TestExecutor(transport: $0.makeTransport()) }
        let executor = TestExecutor { request in try await routes[current.who]!.execute(request) }
        let account = try makeExecutorClient(executor).forAccount(accountId)
        let ref = RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created")

        let a = try await account.recordings.summarize(ref)
        XCTAssertEqual(a.campfireId, 10)
        current.who = "b"
        let b = try await account.recordings.summarize(ref)
        XCTAssertEqual(b.campfireId, 20)
        XCTAssertEqual(
            servers["b"]!.paths.filter { $0.hasSuffix("/projects/1.json") }.count, 1,
            "B reads its own dock and never tries the Campfire A's dock listed")
    }

    /// The index lives on the BasecampClient, so fresh forAccount wrappers
    /// share it, and another client starts its own.
    func testTheDockCacheIsPerClientAndSharedAcrossAccountWrappers() async throws {
        let server = RecordingServer(dockCampfireIds: [10])
        let client = makeTestClient(transport: server.makeTransport())

        for recordingId in [7, 8] {
            _ = try await client.forAccount(accountId).recordings.summarize(
                RecordingRef(bucketId: 1, recordingId: recordingId, eventType: "chat.line.created"))
        }
        XCTAssertEqual(
            server.paths.filter { $0.hasSuffix("/projects/1.json") }.count, 1,
            "a second wrapper for the same account reads the cached dock")

        let other = makeTestClient(transport: server.makeTransport())
        _ = try await other.forAccount(accountId).recordings.summarize(
            RecordingRef(bucketId: 1, recordingId: 9, eventType: "chat.line.created"))
        XCTAssertEqual(
            server.paths.filter { $0.hasSuffix("/projects/1.json") }.count, 2,
            "another client keeps its own index")
    }

    func testTheListingIsNotFetchedUntilTheDockHasHadItsSay() async throws {
        let server = RecordingServer(dockCampfireIds: [10])
        let account = makeTestAccountClient(transport: server.makeTransport())

        _ = try await account.recordings.summarize(
            RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created"))

        XCTAssertEqual(
            server.paths,
            ["/\(accountId)/projects/1.json", "/\(accountId)/chats/10/lines/7.json"],
            "a project's line costs one project read and one line read, and no Ping read")
    }

    /// A ping's bucket is not a project, and BC3's Campfire listing holds only
    /// dock-positioned Campfires, so the Ping read is the only thing that
    /// names a ping's Campfire.
    func testALineInAPingIsFoundThroughItsRoomAndTheAnswerIsCached() async throws {
        let server = RecordingServer(pingCampfireId: 10)
        let account = makeTestAccountClient(transport: server.makeTransport())

        let summary = try await account.recordings.summarize(
            RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created"))

        XCTAssertEqual(summary.campfireId, 10)
        XCTAssertEqual(
            server.paths,
            ["/\(accountId)/projects/1.json", "/\(accountId)/circles/1.json", "/\(accountId)/chats/10/lines/7.json"],
            "a ping's line costs the project read, the Ping read and the line read, and no listing")

        _ = try await account.recordings.summarize(
            RecordingRef(bucketId: 1, recordingId: 8, eventType: "chat.line.created"))
        XCTAssertEqual(
            Array(server.paths.dropFirst(3)), ["/\(accountId)/chats/10/lines/8.json"],
            "a second line in the same Ping costs neither the project nor the Ping read")
    }

    func testAPingReadThatFailsIsReturnedNotReportedUnresolved() async throws {
        let server = RecordingServer(pingCampfireId: 10, pingStatus: 403)
        let account = makeTestAccountClient(transport: server.makeTransport())

        do {
            _ = try await account.recordings.summarize(
                RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created"))
            XCTFail("expected the Ping read's 403")
        } catch let error as BasecampError {
            guard case .forbidden = error else { return XCTFail("expected forbidden, got \(error)") }
        }

        XCTAssertEqual(
            server.paths, ["/\(accountId)/projects/1.json", "/\(accountId)/circles/1.json"],
            "a disabled-pings 403 stops discovery: it is a failed read, not an absent bucket")
    }

    func testABucketThatIsNeitherAProjectNorAPingSeesThePing404BeforeTheListing() async throws {
        let server = RecordingServer(listedCampfireIds: [10])
        let account = makeTestAccountClient(transport: server.makeTransport())

        _ = try await account.recordings.summarize(
            RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created"))

        XCTAssertEqual(
            server.paths,
            [
                "/\(accountId)/projects/1.json", "/\(accountId)/circles/1.json",
                "/\(accountId)/chats.json", "/\(accountId)/chats/10/lines/7.json",
            ])
    }

    func testAPingWhoseRoomNamesNoCampfireYieldsNoCandidatesAndFallsThrough() async throws {
        let server = RecordingServer(
            listedCampfireIds: [10], pingCampfireId: 11,
            pingRoomURL: "https://3.basecampapi.com/999999999/buckets/1/todos/11.json")
        server.lineFoundUnder = 10
        let account = makeTestAccountClient(transport: server.makeTransport())

        _ = try await account.recordings.summarize(
            RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created"))

        XCTAssertEqual(
            server.paths,
            [
                "/\(accountId)/projects/1.json", "/\(accountId)/circles/1.json",
                "/\(accountId)/chats.json", "/\(accountId)/chats/10/lines/7.json",
            ])
    }

    func testTheCampfireIdIsReadFromTheEndOfARoomURL() {
        let cases: [(String, Int?)] = [
            ("https://3.basecampapi.com/1/buckets/2/chats/3.json", 3),
            ("https://3.basecampapi.com/1/buckets/2/chats/3", 3),
            ("https://3.basecampapi.com/1/chats/3.json", 3),
            ("https://3.basecampapi.com/1/buckets/2/chats/3.json?x=1#y", 3),
            ("https://3.basecampapi.com/1/buckets/2/chats/3/lines.json", nil),
            ("https://3.basecampapi.com/1/buckets/2/todos/3.json", nil),
            ("https://3.basecampapi.com/1/buckets/2/chats/.json", nil),
            ("https://3.basecampapi.com/1/buckets/2/chats/x3.json", nil),
            ("https://3.basecampapi.com/1/buckets/2/chats/3.xml", nil),
            ("https://3.basecampapi.com/1/buckets/2/chats/0.json", nil),
            ("https://3.basecampapi.com/1/buckets/2/chats/99999999999999999999.json", nil),
            ("https://3.basecampapi.com/1/buckets/2/chats/\u{663}.json", nil),
            ("", nil),
        ]
        for (roomURL, expected) in cases {
            XCTAssertEqual(CampfireIndex.campfireId(fromRoomURL: roomURL), expected, roomURL)
        }
    }

    func testACandidatesNon404IsReturnedAsThatReadsError() async throws {
        let server = RecordingServer(dockCampfireIds: [10, 11], lineStatusByCampfire: [10: 403])
        let account = makeTestAccountClient(transport: server.makeTransport())

        do {
            _ = try await account.recordings.summarize(
                RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created"))
            XCTFail("expected the candidate's 403")
        } catch let error as BasecampError {
            guard case .forbidden = error else { return XCTFail("expected forbidden, got \(error)") }
        }

        XCTAssertFalse(
            server.paths.contains("/\(accountId)/chats/11/lines/7.json"),
            "the loop stops at the first non-404 rather than hiding it behind the next candidate")
    }

    func testEveryCandidateSaying404IsUnresolvedRatherThanAFailedRead() async throws {
        let server = RecordingServer(dockCampfireIds: [10, 11], lineStatusByCampfire: [:])
        server.lineFoundUnder = nil
        let account = makeTestAccountClient(transport: server.makeTransport())

        await assertSummarizeFails(
            account, RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created")
        ) { error in
            guard case .recordingUnresolved(let unresolved) = error else {
                return XCTFail("expected recordingUnresolved, got \(error)")
            }
            XCTAssertEqual(unresolved.campfireIds, [10, 11], "the candidates tried, in order")
            XCTAssertEqual(unresolved.bucketId, 1)
            XCTAssertEqual(unresolved.recordingId, 7)
            XCTAssertFalse(
                unresolved.refreshed,
                "both sources were loaded during this very call, so there was nothing to re-read")
            XCTAssertEqual(unresolved.staleCampfireIds, [], "stale is only meaningful after a refresh")
        }
    }

    /// Nothing left unsearched is ever reported absent.
    func testABucketWithMoreCandidatesThanTheBudgetIsIncompleteNotUnresolved() async throws {
        let campfireIds = Array(100..<(100 + RecordingsService.maxCampfireCandidates + 1))
        let server = RecordingServer(dockCampfireIds: campfireIds)
        server.lineFoundUnder = nil
        let account = makeTestAccountClient(transport: server.makeTransport())

        await assertSummarizeFails(
            account, RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created")
        ) { error in
            guard case .campfireDiscoveryIncomplete(let incomplete) = error else {
                return XCTFail("expected campfireDiscoveryIncomplete, got \(error)")
            }
            XCTAssertTrue(
                incomplete.reason.contains("\(RecordingsService.maxCampfireCandidates)"),
                incomplete.reason)
            XCTAssertTrue(
                incomplete.reason.contains("before the account listing was consulted"),
                "the budget ran out before a source that was never consulted: \(incomplete.reason)")
        }

        XCTAssertEqual(
            server.paths.filter { $0.contains("/lines/") }.count,
            RecordingsService.maxCampfireCandidates,
            "the budget bounds the reads one call makes")
    }

    /// The boundary the budget guard exists for, and the one a `skipped`-keyed
    /// guard misses: a dock holding EXACTLY the budget, every entry answering
    /// 404. Every candidate was observed and tried, so nothing was skipped and
    /// the budget is spent — and the account listing has not been consulted, so
    /// candidates may exist there unsearched.
    ///
    /// Reading `skipped` here would fall through and fetch the listing: a
    /// request that cannot help, whose failure would replace a settled
    /// "incomplete" with a transient error a consumer retries forever.
    func testASpentBudgetBeforeTheListingIsIncompleteRatherThanAFetchThatCannotHelp() async throws {
        let campfireIds = Array(100..<(100 + RecordingsService.maxCampfireCandidates))
        let server = RecordingServer(dockCampfireIds: campfireIds)
        server.lineFoundUnder = nil
        let account = makeTestAccountClient(transport: server.makeTransport())

        await assertSummarizeFails(
            account, RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created")
        ) { error in
            guard case .campfireDiscoveryIncomplete(let incomplete) = error else {
                return XCTFail("expected campfireDiscoveryIncomplete, got \(error)")
            }
            XCTAssertTrue(
                incomplete.reason.contains("before the account listing was consulted"),
                incomplete.reason)
        }

        XCTAssertFalse(
            server.paths.contains { $0.hasSuffix("/chats.json") },
            "the listing is never fetched: no candidate it returned could be tried")
        XCTAssertEqual(
            server.paths.filter { $0.contains("/lines/") }.count,
            RecordingsService.maxCampfireCandidates,
            "every candidate the budget allows was tried first")
    }

    /// A second line in a bucket whose dock is cached costs no project read, and
    /// still concludes incomplete when the budget was spent before the listing.
    ///
    /// What this does NOT isolate, and the next person should not assume it
    /// does: the `budgetRemaining > 0` half of the pass-2 dock gate. Two calls
    /// in one test are milliseconds apart, so the 30-second refresh floor
    /// declines the re-read on its own — reverting the budget half of the gate
    /// leaves this test, and the whole suite, green. Driving that half needs the
    /// cached dock to be older than the floor, which needs a clock seam the
    /// client does not expose; see the note on
    /// `RecordingsService.campfireIndexMinRefresh`. The floor and the budget
    /// gate are two independent reasons not to re-read, and only the floor is
    /// reachable from here.
    func testASpentBudgetDoesNotReReadASourceAlreadyConsulted() async throws {
        // Exactly the budget, in the dock, so the second call finds it cached
        // and spends the budget on it before reaching the refresh.
        let campfireIds = Array(100..<(100 + RecordingsService.maxCampfireCandidates))
        let server = RecordingServer(dockCampfireIds: campfireIds)
        server.lineFoundUnder = nil
        let account = makeTestAccountClient(transport: server.makeTransport())

        await assertSummarizeFails(
            account, RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created")
        ) { _ in }
        let afterFirst = server.paths.count
        XCTAssertEqual(
            server.paths.filter { $0.hasSuffix("/projects/1.json") }.count, 1,
            "precondition: the first call read the dock once and cached it")

        await assertSummarizeFails(
            account, RecordingRef(bucketId: 1, recordingId: 8, eventType: "chat.line.created")
        ) { error in
            guard case .campfireDiscoveryIncomplete = error else {
                return XCTFail("expected campfireDiscoveryIncomplete, got \(error)")
            }
        }

        let secondCall = Array(server.paths.dropFirst(afterFirst))
        XCTAssertEqual(
            secondCall.filter { $0.contains("/lines/") }.count,
            RecordingsService.maxCampfireCandidates,
            "every candidate the budget allows was tried")
        XCTAssertFalse(
            secondCall.contains { $0.hasSuffix("/projects/1.json") },
            "and the dock was NOT re-read: the budget it would hand back is already spent")
    }

    /// The third property of the budget rule, and the one that produces a WRONG
    /// VERDICT rather than a wasted request: a spent budget where BOTH sources
    /// were consulted is `unresolved`, not `incomplete`. Everything was
    /// searched, so nothing is unsearched — and `unresolved` is settled while
    /// `incomplete` tells a consumer to look again for a recording that was
    /// thoroughly searched for and is not there.
    func testASpentBudgetWithBothSourcesConsultedIsUnresolvedNotIncomplete() async throws {
        // Exactly the budget, in the listing rather than the dock, so the second
        // call finds the listing already cached.
        let campfireIds = Array(100..<(100 + RecordingsService.maxCampfireCandidates))
        let server = RecordingServer(listedCampfireIds: campfireIds)
        server.lineFoundUnder = nil
        let account = makeTestAccountClient(transport: server.makeTransport())

        // First call populates both caches: an empty dock and the listing. It is
        // itself the case a budget check placed AFTER the listing fetch would
        // get wrong — the budget is spent by the time the listing's candidates
        // have all been tried, but both sources were consulted, so the verdict
        // is unresolved.
        await assertSummarizeFails(
            account, RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created")
        ) { error in
            guard case .recordingUnresolved(let unresolved) = error else {
                return XCTFail(
                    "a freshly fetched listing whose candidates exhaust the budget is still fully consulted, got \(error)"
                )
            }
            XCTAssertEqual(
                unresolved.campfireIds.count, RecordingsService.maxCampfireCandidates)
        }
        let afterFirst = server.paths.count

        // Second call: the dock is cached and empty, the listing is cached and
        // holds exactly the budget, every candidate answers 404.
        await assertSummarizeFails(
            account, RecordingRef(bucketId: 1, recordingId: 8, eventType: "chat.line.created")
        ) { error in
            guard case .recordingUnresolved(let unresolved) = error else {
                return XCTFail("expected recordingUnresolved, got \(error)")
            }
            XCTAssertEqual(
                unresolved.campfireIds.count, RecordingsService.maxCampfireCandidates,
                "every candidate was tried, so nothing was left unsearched")
        }

        let secondCall = Array(server.paths.dropFirst(afterFirst))
        XCTAssertFalse(
            secondCall.contains { $0.hasSuffix("/chats.json") },
            "the listing was already consulted, so a spent budget does not re-read it")
        XCTAssertFalse(
            secondCall.contains { $0.hasSuffix("/projects/1.json") || $0.hasSuffix("/circles/1.json") },
            "nor the bucket's own Campfire")
    }

    func testAListingPastItsCapIsIncompleteNotUnresolved() async throws {
        // The dock answers with nothing, so discovery falls through to the
        // listing — which advertises a further page the page cap will not let it
        // walk, which is how an over-cap listing presents.
        let server = RecordingServer(dockCampfireIds: [], listingAdvertisesMore: true)
        let client = BasecampClient(
            tokenProvider: StaticTokenProvider("test-token"),
            userAgent: "test-suite",
            config: BasecampConfig(
                baseURL: "https://3.basecampapi.com", enableRetry: false, maxPages: 1),
            transport: server.makeTransport())
        let account = client.forAccount(accountId)

        await assertSummarizeFails(
            account, RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created")
        ) { error in
            guard case .campfireDiscoveryIncomplete(let incomplete) = error else {
                return XCTFail("expected campfireDiscoveryIncomplete, got \(error)")
            }
            XCTAssertTrue(incomplete.reason.contains("listing"), incomplete.reason)
        }
    }

    // MARK: - Classification

    /// The canonical code each verdict is classified under, and the exit status
    /// it decides. Spelled out per identity rather than as a set: a set over
    /// five verdicts lets four of them be misclassified without changing it,
    /// which is how `campfire_discovery_incomplete` came to exit 1 from the
    /// Kotlin SDK and 7 from Python's with every test green in both. Settled on
    /// cards 40 (`campfire_discovery_incomplete`) and 41 (`bucket_mismatch`).
    func testEachVerdictCarriesTheCodeAndExitStatusItSettledOn() {
        let ref = RecordingRef(bucketId: 1, recordingId: 2, eventType: "chat.line.created")
        let classified: [(RecordingSummaryError, String, Int)] = [
            (.noRecordingType(ref), "usage", 1),
            (.unknownRecordingType(ref), "usage", 1),
            (.bucketMismatch(ref, 9), "usage", 1),
            (
                .recordingUnresolved(
                    UnresolvedRecording(
                        bucketId: 1, recordingId: 2, campfireIds: [], refreshed: false,
                        staleCampfireIds: [])), "not_found", 2
            ),
            (
                .campfireDiscoveryIncomplete(
                    IncompleteCampfireDiscovery(bucketId: 1, recordingId: 2, reason: "r")),
                "usage", 1
            ),
        ]
        // SPEC §6's taxonomy, closed. Kotlin asserts this membership and Go gets
        // it by construction (it returns the Code* constants); Swift has no
        // public code vocabulary of its own, so without this the accessor could
        // mint a name outside the taxonomy and only the per-identity literals
        // above would notice — and they are the same literals, so they would
        // not.
        let canonical: Set<String> = [
            "usage", "not_found", "auth_required", "forbidden", "rate_limit",
            "network", "api_error", "ambiguous", "validation", "limit_exceeded",
        ]
        for (error, code, exit) in classified {
            XCTAssertEqual(error.canonicalCode, code, error.message)
            XCTAssertEqual(error.exitCode, exit, error.message)
            XCTAssertTrue(
                canonical.contains(error.canonicalCode),
                "\(error.canonicalCode) is outside SPEC §6's closed taxonomy")
        }
    }

    // MARK: - Helpers

    private func assertSummarizeFails(
        _ account: AccountClient,
        _ ref: RecordingRef,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ check: (RecordingSummaryError) -> Void
    ) async {
        do {
            _ = try await account.recordings.summarize(ref)
            XCTFail("expected summarize to fail", file: file, line: line)
        } catch let error as RecordingSummaryError {
            check(error)
        } catch {
            XCTFail("expected a RecordingSummaryError, got \(error)", file: file, line: line)
        }
    }
}

// MARK: - A scriptable BC3

/// Answers the reads `summarize` makes, by path, so a test can shape the wire
/// rather than the SDK's internals.
private final class RecordingServer: @unchecked Sendable {
    private let lock = NSLock()
    private var _paths: [String] = []

    private let commentBucketId: Int
    private let emptyParent: Bool
    private let dockCampfireIds: [Int]
    private let listedCampfireIds: [Int]
    private let listingAdvertisesMore: Bool
    private let lineType: String
    private let lineContent: String
    private let lineStatusByCampfire: [Int: Int]
    private let pingCampfireId: Int?
    private let pingRoomURL: String?
    private let pingStatus: Int?
    /// The Campfire the line is under, or nil when it is under none of them.
    var lineFoundUnder: Int?

    var paths: [String] { lock.withLock { _paths } }

    init(
        commentBucketId: Int = 1,
        emptyParent: Bool = false,
        dockCampfireIds: [Int] = [],
        listedCampfireIds: [Int] = [],
        listingAdvertisesMore: Bool = false,
        lineType: String = "Chat::Lines::Text",
        lineContent: String = "Hello everyone!",
        lineStatusByCampfire: [Int: Int] = [:],
        pingCampfireId: Int? = nil,
        pingRoomURL: String? = nil,
        pingStatus: Int? = nil
    ) {
        self.commentBucketId = commentBucketId
        self.emptyParent = emptyParent
        self.dockCampfireIds = dockCampfireIds
        self.listedCampfireIds = listedCampfireIds
        self.listingAdvertisesMore = listingAdvertisesMore
        self.lineType = lineType
        self.lineContent = lineContent
        self.lineStatusByCampfire = lineStatusByCampfire
        self.pingCampfireId = pingCampfireId
        self.pingRoomURL = pingRoomURL
        self.pingStatus = pingStatus
        self.lineFoundUnder =
            dockCampfireIds.first ?? pingCampfireId ?? listedCampfireIds.first
    }

    func makeTransport() -> MockTransport {
        MockTransport { [self] request in
            let path = request.url?.path ?? ""
            lock.withLock { _paths.append(path) }
            let segments = path.split(separator: "/").map(String.init)

            func reply(_ body: Any, status: Int = 200, headers: [String: String] = [:]) throws -> (
                Data, URLResponse
            ) {
                var allHeaders = headers
                allHeaders["Content-Type"] = "application/json"
                return (
                    try JSONSerialization.data(withJSONObject: body),
                    makeHTTPResponse(
                        url: request.url!.absoluteString, statusCode: status, headers: allHeaders)
                )
            }
            func notFound() throws -> (Data, URLResponse) {
                try reply(["error": "Record not found"], status: 404)
            }

            // The id in a `{id}.json` member segment, and nil for any other
            // form: a read without the documented suffix falls through to 404.
            func memberId(_ segment: String) -> Int? {
                segment.hasSuffix(".json") ? Int(segment.dropLast(".json".count)) : nil
            }

            // /{account}/projects/{id}.json
            if segments.count == 3, segments[1] == "projects", let id = memberId(segments[2]) {
                guard !dockCampfireIds.isEmpty else { return try notFound() }
                return try reply(projectJSON(id: id))
            }
            // /{account}/circles/{id}.json
            if segments.count == 3, segments[1] == "circles", let id = memberId(segments[2]) {
                if let pingStatus { return try reply(["error": "Pings have been disabled"], status: pingStatus) }
                guard let pingCampfireId else { return try notFound() }
                return try reply(
                    pingJSON(id: id, campfireId: pingCampfireId))
            }
            // /{account}/chats.json
            if segments.count == 2, segments[1] == "chats.json" {
                var headers: [String: String] = [:]
                if listingAdvertisesMore {
                    headers["Link"] =
                        "<\(request.url!.absoluteString)?page=2>; rel=\"next\""
                }
                return try reply(listedCampfireIds.map { campfireJSON(id: $0) }, headers: headers)
            }
            // /{account}/chats/{campfireId}/lines/{lineId}.json
            if segments.count == 5, segments[1] == "chats", segments[3] == "lines",
                let lineId = memberId(segments[4])
            {
                let campfireId = Int(segments[2]) ?? 0
                if let status = lineStatusByCampfire[campfireId] {
                    return try reply(["error": "no"], status: status)
                }
                guard campfireId == lineFoundUnder else { return try notFound() }
                return try reply(
                    lineJSON(id: lineId, campfireId: campfireId))
            }
            // /{account}/comments/{id}.json and /{account}/messages/{id}.json
            if segments.count == 3, segments[1] == "comments" || segments[1] == "messages",
                let id = memberId(segments[2])
            {
                return try reply(
                    recordingJSON(
                        id: id,
                        type: segments[1] == "comments" ? "Comment" : "Message",
                        bucketId: commentBucketId))
            }
            return try notFound()
        }
    }

    private var personJSON: [String: Any] {
        ["id": 1_049_715_914, "name": "Victor Cooper"]
    }

    private var bucketJSON: [String: Any] {
        ["id": 1, "name": "The Leto Laptop", "type": "Project"]
    }

    private func parentJSON(id: Int, type: String) -> [String: Any] {
        [
            "id": id, "title": "Parent", "type": type,
            "url": "https://3.basecampapi.com/999999999/buckets/1/x/\(id).json",
            "app_url": "https://3.basecamp.com/999999999/buckets/1/x/\(id)",
        ]
    }

    private func projectJSON(id: Int) -> [String: Any] {
        [
            "id": id, "status": "active", "name": "The Leto Laptop",
            "created_at": "2026-01-01T00:00:00.000Z", "updated_at": "2026-01-01T00:00:00.000Z",
            "url": "https://3.basecampapi.com/999999999/projects/\(id).json",
            "app_url": "https://3.basecamp.com/999999999/projects/\(id)", "people": ["team": ["count": 0, "sample": [Any]()] as [String: Any]],
            "dock": dockCampfireIds.map { campfireId in
                [
                    "id": campfireId, "title": "Campfire", "name": "chat", "enabled": true,
                    "position": 1,
                    "url": "https://3.basecampapi.com/999999999/buckets/\(id)/chats/\(campfireId).json",
                    "app_url": "https://3.basecamp.com/999999999/buckets/\(id)/chats/\(campfireId)",
                ] as [String: Any]
            } + [
                // A non-chat tool, so the filter is doing something.
                [
                    "id": 999, "title": "Message Board", "name": "message_board", "enabled": true,
                    "position": 2,
                    "url": "https://3.basecampapi.com/999999999/buckets/\(id)/message_boards/999.json",
                    "app_url": "https://3.basecamp.com/999999999/buckets/\(id)/message_boards/999",
                ] as [String: Any]
            ],
        ]
    }

    private func pingJSON(id: Int, campfireId: Int) -> [String: Any] {
        let room =
            pingRoomURL
            ?? "https://3.basecampapi.com/999999999/buckets/\(id)/chats/\(campfireId).json"
        let app = "https://3.basecamp.com/999999999/circles/\(id)"
        let api = "https://3.basecampapi.com/999999999/circles/\(id).json"
        return [
            "id": id, "title": "Annie Bryan", "named": false,
            "created_at": "2026-01-01T00:00:00.000Z", "updated_at": "2026-01-01T00:00:00.000Z",
            "avatar_url": "https://3.basecamp-static.com/999999999/circles/\(id)/avatar",
            "url": api, "app_url": app,
            "bookmark_url": "https://3.basecampapi.com/999999999/my/bookmarks/ping\(id).json",
            "room_url": room,
            "links": ["self": api, "app": app, "bookmark": "b", "lines": "l", "files": "f"],
            "people": [personJSON],
        ]
    }

    private func campfireJSON(id: Int) -> [String: Any] {
        [
            "id": id, "status": "active", "visible_to_clients": false, "inherits_status": true,
            "title": "Campfire", "type": "Chat::Transcript",
            "created_at": "2026-01-01T00:00:00.000Z", "updated_at": "2026-01-01T00:00:00.000Z",
            "url": "https://3.basecampapi.com/999999999/buckets/1/chats/\(id).json",
            "app_url": "https://3.basecamp.com/999999999/buckets/1/chats/\(id)",
            "bucket": bucketJSON, "creator": personJSON,
        ]
    }

    private func lineJSON(id: Int, campfireId: Int) -> [String: Any] {
        [
            "id": id, "status": "active", "visible_to_clients": false, "inherits_status": true,
            "title": "Hello everyone!", "type": lineType, "content": lineContent,
            "created_at": "2026-01-01T00:00:00.000Z", "updated_at": "2026-01-01T00:00:00.000Z",
            "url": "https://3.basecampapi.com/999999999/buckets/1/chats/\(campfireId)/lines/\(id).json",
            "app_url": "https://3.basecamp.com/999999999/buckets/1/chats/\(campfireId)#\(id)",
            "bucket": bucketJSON, "creator": personJSON,
            "parent": parentJSON(id: campfireId, type: "Chat::Transcript"),
        ]
    }

    private func recordingJSON(id: Int, type: String, bucketId: Int) -> [String: Any] {
        var json: [String: Any] = [
            "id": id, "status": "active", "visible_to_clients": false, "inherits_status": true,
            "title": "Re: We won Leto!", "type": type, "content": "<div>On it.</div>",
            "content_attachments": [] as [Any],
            "created_at": "2026-01-01T00:00:00.000Z", "updated_at": "2026-01-01T00:00:00.000Z",
            "url": "https://3.basecampapi.com/999999999/buckets/\(bucketId)/x/\(id).json",
            "app_url": "https://3.basecamp.com/999999999/buckets/\(bucketId)/x/\(id)",
            "bucket": ["id": bucketId, "name": "The Leto Laptop", "type": "Project"],
            "creator": personJSON,
            "parent": emptyParent
                ? ["id": 0, "title": "", "type": "", "url": "", "app_url": ""] as [String: Any]
                : parentJSON(id: 1, type: "Message::Board"),
        ]
        if type == "Message" { json["subject"] = "We won Leto!" }
        return json
    }
}

// SPEC §13 "The executor's own errors are the app's": the line read's
// 404-means-try-the-next-Campfire branch reads only a BasecampError, so an app
// executor's own error passes through it as the instance it threw.
extension RecordingSummaryTests {
    private final class AppError: Error, @unchecked Sendable {}

    func testSummarizesLineReadPassesAnExecutorsOwnErrorThroughItsNotFoundBranch() async throws {
        let server = RecordingServer(dockCampfireIds: [10])
        let inner = TestExecutor(transport: server.makeTransport())
        let thrown = AppError()
        let executor = TestExecutor { request in
            if request.url.path.contains("/lines/") { throw thrown }
            return try await inner.execute(request)
        }
        let account = try makeExecutorClient(executor).forAccount(accountId)

        do {
            _ = try await account.recordings.summarize(
                RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created"))
            XCTFail("expected the executor's error")
        } catch {
            XCTAssertTrue((error as? AppError) === thrown, "got \(error)")
        }
        XCTAssertEqual(executor.requests.filter { $0.url.path.contains("/lines/") }.count, 1, "no further Campfire tried")
    }
}

// SPEC §18 / §13: a composite hands its request options to every request it makes.
extension RecordingSummaryTests {
    func testSummarizePassesItsRequestOptionsToEveryRequestCampfireDiscoveryIncluded() async throws {
        let server = RecordingServer(dockCampfireIds: [10])
        let executor = TestExecutor(transport: server.makeTransport())
        let account = try makeExecutorClient(executor).forAccount(accountId)

        _ = try await account.recordings.summarize(
            RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created"), requestOptions: tracedOptions)
        _ = try await account.recordings.summarize(
            RecordingRef(bucketId: 1, recordingId: 7, eventType: "comment.created"), requestOptions: tracedOptions)

        XCTAssertEqual(executor.count, 3, "the dock read, the line read, the comment read")
        XCTAssertTrue(allTraced(executor.requests))
    }
}
