// A stand-in for a customer's app. This target imports the SDK the way an
// external package does — plain `import Basecamp`, never `@testable import` —
// and it exists solely to be compiled.
//
// Why it exists (#735): Swift's implicit memberwise initializer is `internal`,
// so a generated model with no explicit `public init` is unconstructible
// outside the module. Every test source in Tests/BasecampTests that imports the
// SDK imports it as `@testable import Basecamp`, which raises internal to
// visible, and none plain-imports it — so 35 all-optional models, two of them
// *request* payloads whose operations were therefore uncallable, compiled fine
// in-repo and shipped broken. Nothing in the package built against the public
// surface, so no CI job modelled a customer. The missing init was the defect;
// the missing consumer is why it took a customer to find it.
//
// Two rules keep this target honest, both enforced by PublicInitCoverageTests:
//
//   1. It must never use `@testable`. That single word re-opens the exact
//      blind spot this target closes, and it is the natural "fix" for anyone
//      hitting a compile error here.
//   2. It must stay a non-test target. `swift build` compiles it — so
//      `make swift-build`, `make swift-check`, the Swift CI job, the release
//      workflow, and the CodeQL Swift build all cover it, not just `swift test`.
//
// One way this target is *not* a customer, stated so nobody assumes otherwise:
// it lives in the same SwiftPM package, so `package`-level declarations — e.g.
// `BasecampClient.httpClient` — are visible here and are not visible to an
// external package. Nothing below touches one, and nothing added below should.
// Closing that last gap would mean a separate nested package, which would drop
// out of `swift build` and need its own CI step; the failure class this target
// exists for is internal-vs-public, which it does observe.
//
// Nothing here performs I/O; the async entry points are type-checked, never run.

import Basecamp
import Foundation

/// Public-surface exercises. Every member is written the way a consumer would
/// write it, using only what `import Basecamp` exports.
public enum PublicAPIConsumer {
    // MARK: - The #735 case: all-optional request payloads

    /// `GaugeNeedleUpdatePayload` had one optional member and no required one
    /// when #735 found it: the payload had no `public init`, so
    /// `UpdateGaugeNeedleRequest(gaugeNeedle:)` could only ever be handed
    /// `nil` — an empty `{}` PUT that bc3 rejects. #731 then made both the
    /// wrapper and its `description` required, which is what bc3 always
    /// demanded, so this is now written the way a consumer writes a
    /// required-member payload; `PreferencesPayload` below keeps the
    /// all-optional shape #735 was about.
    public static func updateGaugeNeedleDescription(
        account: AccountClient,
        needleId: Int,
        description: String
    ) async throws -> GaugeNeedle {
        try await account.gauges.updateGaugeNeedle(
            needleId: needleId,
            req: UpdateGaugeNeedleRequest(gaugeNeedle: GaugeNeedleUpdatePayload(description: description))
        )
    }

    /// The same defect on the other affected operation: `PreferencesPayload` is
    /// all-optional, and `UpdateMyPreferences` carries nothing else.
    public static func updateMyTimeZone(
        account: AccountClient,
        timeZoneName: String
    ) async throws -> Preferences {
        let payload = PreferencesPayload(timeZoneName: timeZoneName)
        return try await account.people.updateMyPreferences(
            req: UpdateMyPreferencesRequest(person: payload)
        )
    }

    // MARK: - Client construction

    /// The documented entry point, exercised end to end so the consumer path is
    /// not just model construction.
    public static func makeAccountClient(accessToken: String, accountId: String) -> AccountClient {
        let client = BasecampClient(
            accessToken: accessToken,
            userAgent: "PublicAPIConsumer/1.0 (sdk@basecamp.com)"
        )
        return client.forAccount(accountId)
    }

    // MARK: - The SPEC Appendix F composites

    /// A consumer resolving an event-feed pointer. The point of writing it here
    /// is access control, not behaviour: `RecordingRef`, `RecordingSummary` and
    /// the error identity must all be reachable through a plain `import
    /// Basecamp`, or the composite ships unusable in exactly the way #735
    /// shipped 35 models unconstructible.
    public static func summarizeAnEventFeedPointer(
        account: AccountClient, bucketId: Int, recordingId: Int, eventType: String
    ) async throws -> (type: String, mentions: [Int], campfireId: Int?) {
        do {
            let summary = try await account.recordings.summarize(
                RecordingRef(
                    bucketId: bucketId, recordingId: recordingId, eventType: eventType))
            return (summary.type, summary.mentionedPersonIds, summary.campfireId)
        } catch RecordingSummaryError.recordingUnresolved(let unresolved) {
            // The identity a consumer has to be able to match: not a read
            // failure, so the record is marked blocked and retried on its own
            // schedule rather than treated as gone.
            throw RecordingSummaryError.recordingUnresolved(unresolved)
        }
    }

    /// The merged upcoming schedule (SPEC §18): the composite and its result
    /// type must be reachable through a plain `import Basecamp`.
    public static func mergedUpcomingOrder(
        account: AccountClient, windowStartsOn: String, windowEndsOn: String
    ) async throws -> [(id: Int, startsAt: FlexibleTime)] {
        let merged: MergedUpcomingSchedule = try await account.reports.upcomingMerged(
            windowStartsOn: windowStartsOn, windowEndsOn: windowEndsOn)
        let mine = try await account.reports.myUpcomingScheduleMerged(
            windowStartsOn: windowStartsOn, windowEndsOn: windowEndsOn, timeZone: "America/Los_Angeles",
            requestOptions: RequestOptions())
        _ = MergedUpcomingSchedule(scheduleEntries: mine.scheduleEntries, assignables: mine.assignables)
        return merged.scheduleEntries.map { ($0.id, $0.startsAt) }
    }

    /// The write side, plus the pure helper underneath it.
    public static func commentMentioning(
        account: AccountClient, recordingId: Int, content: String, personIds: [Int]
    ) async throws -> [Int] {
        let comment = try await account.comments.createWithMentions(
            recordingId: recordingId, content: content, mentions: personIds)
        return Mentions.personIds(in: comment.content)
    }

    /// The routing contract a consumer can enumerate rather than guess at.
    public static func summarizableSurface() -> (types: [String], events: [String], ttl: Double) {
        (
            RecordingsService.summarizableRecordingTypes,
            RecordingsService.summarizableEventTypes,
            RecordingsService.campfireIndexTTL
        )
    }

    // MARK: - Every all-optional model, constructed from outside the module

    /// The full roster of generated models that carry no required member, each
    /// built with the zero-argument initializer a consumer needs.
    ///
    /// Listing all of them rather than a sample is deliberate: each line is an
    /// independent compile-time assertion, so reverting the generator fix
    /// produces 34 errors here instead of one that could be argued away. A
    /// model that disappears or is renamed also breaks this list, which is the
    /// intended signal — the roster is meant to be re-read, not auto-followed.
    /// It was 35 until `GetPersonProgressResponseContent`'s two members were
    /// modeled `@required` (#728), which moved it to the required-member
    /// function below — a model leaving this roster because it gained a
    /// required member is the roster working, not shrinking.
    ///
    /// The complementary guarantee lives in `PublicInitCoverageTests`, which scans
    /// *every* generated model for a `public init` and so covers models added
    /// after this list was written.
    public static func allOptionalModelsAreConstructibleFromOutsideTheModule() {
        _ = AccountLimits()
        _ = AccountLogo()
        _ = AccountSettings()
        _ = AccountSubscription()
        _ = CampfireLineAttachment()
        _ = ClientApprovalResponse()
        _ = ClientSide()
        _ = CreateAttachmentResponseContent()
        _ = DoorService()
        _ = EventDetails()
        _ = EverythingFile()
        _ = GetAssignedTodosResponseContent()
        _ = GetMyAssignmentsResponseContent()
        _ = GetOverdueTodosResponseContent()
        _ = OutOfOffice()
        _ = PauseQuestionResponseContent()
        _ = Preferences()
        _ = PreferencesPayload()
        _ = PreviewableAttachment()
        _ = ProjectAccessResult()
        _ = QuestionReminder()
        _ = QuestionSchedule()
        _ = ResumeQuestionResponseContent()
        _ = ScheduleAttributes()
        _ = TimelineAttachment()
        _ = TimelineEvent()
        _ = UpdateQuestionNotificationSettingsResponseContent()
        _ = WebhookCopy()
        _ = WebhookCopyBucket()
        _ = WebhookDelivery()
        _ = WebhookDeliveryRequest()
        _ = WebhookDeliveryResponse()
        _ = WebhookEvent()
    }

    // MARK: - Models that already had an init, so the fix is checked both ways

    /// `GaugeNeedlePayload` has a required `position` and was always
    /// constructible. Keeping it here proves the generator change widened the
    /// init to all-optional models without altering the required-member shape:
    /// required parameters still take no default, optional ones still default
    /// to nil.
    public static func requiredMemberModelsKeepTheirInitShape() {
        _ = GaugeNeedlePayload(position: 50)
        _ = GaugeNeedlePayload(position: 50, color: "#00ff00", description: "<div>note</div>")
        // Arrived here from the all-optional roster above when both its members
        // were modeled @required (#728). A response model rather than a payload,
        // which is the point of keeping it: the generator widens the init for
        // all-optional models in either direction, and this is the one model in
        // the package that has crossed the line.
        _ = GetPersonProgressResponseContent(
            events: [], person: Person(id: 1, name: "Victor Cooper"))
    }

    // MARK: - Per-call request options (SPEC §13)

    /// The motivating case, written as an app writes it: a cache policy chosen
    /// per call, carried to the app's own transport under the app's own key.
    public enum CachePolicy: Sendable { case cacheOnly, network }

    public enum CachePolicyKey: RequestOptionKey {
        public typealias Value = CachePolicy
    }

    /// A transport that reads the options. `data(for:)` and `dataNoRedirect`
    /// are still required; the options entry point is the one the SDK calls.
    public struct CachePolicyTransport: Transport {
        public init() {}

        public func data(for request: URLRequest, requestOptions: RequestOptions) async throws -> (Data, URLResponse) {
            let policy: CachePolicy? = requestOptions[CachePolicyKey.self]
            _ = policy
            return try await data(for: request)
        }

        public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
            throw URLError(.notConnectedToInternet)
        }

        public func dataNoRedirect(for request: URLRequest) async throws -> (Data, URLResponse) {
            throw URLError(.notConnectedToInternet)
        }

        /// Download hop 2's transport is overridable from outside the module
        /// (SPEC §14 "Hop Transports"); this one adds nothing to a request.
        public var signedDownloadTransport: any Transport { self }
    }

    public static func listProjectsFromCache(account: AccountClient) async throws -> ListResult<Project> {
        try await account.projects.list(
            requestOptions: .init().with(CachePolicyKey.self, .cacheOnly))
    }

    public static func requestOptionsSurface() -> RequestOptions {
        var options = RequestOptions(headers: ["X-Request-Tag": "t"]) { request in
            request.timeoutInterval = 5
        }
        options[CachePolicyKey.self] = .network
        _ = options.value(for: CachePolicyKey.self)
        _ = options.isEmpty
        options.headers["Idempotency-Key"] = "k"
        options.configure = nil
        return options.with(CachePolicyKey.self, .cacheOnly)
    }

    // MARK: - Request executor (SPEC §13)

    /// An app's own executor, written as an app writes it: it sends what it is
    /// handed, authenticating the request itself.
    public struct AppExecutor: RequestExecutor {
        public init() {}

        public func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
            var urlRequest = URLRequest(url: request.url)
            urlRequest.httpMethod = request.method
            for (name, value) in request.headers { urlRequest.setValue(value, forHTTPHeaderField: name) }
            urlRequest.setValue("Bearer app-token", forHTTPHeaderField: "Authorization")
            if let body = request.body {
                urlRequest.httpBody = try body.readAll()
                _ = body.contentType
                _ = body.length
                _ = try body.makeStream()
                body.onProgress?(0, body.length)
            }
            _ = request.operation.operation
            _ = request.idempotent
            _ = request.requestOptions[Basecamp.CachePolicy.Key.self]
            _ = request.header("cache-control")
            if request.url.host == nil { throw ExecutorError.cacheMiss }
            if request.url.path.isEmpty { throw ExecutorError.timedOut }
            let response = ExecutorResponse(
                status: 200, headers: ["Content-Type": "application/json"], body: Data("[]".utf8), url: request.url,
                notModified: false)
            _ = response.notModified
            return response
        }
    }

    public static func executorClient() throws -> BasecampClient {
        _ = DefaultExecutor(accessToken: "token", userAgent: "consumer/1.0")
        _ = DefaultExecutor(tokenProvider: StaticTokenProvider("token"), userAgent: "consumer/1.0")
        _ = DefaultExecutor(auth: BearerAuth(tokenProvider: StaticTokenProvider("token")), userAgent: "consumer/1.0")
        _ = ExecutorRequest(
            operation: OperationInfo(service: "S", operation: "O", resourceType: "r", isMutation: false),
            method: "GET", url: URL(string: "https://3.basecampapi.com/1/projects.json")!, idempotent: true)
        // Hop 2's transport is nameable from outside the module (SPEC §14).
        _ = try BasecampClient(
            executor: AppExecutor(), userAgent: "consumer/1.0", signedDownloadTransport: URLSessionTransport())
        return try BasecampClient(executor: AppExecutor(), userAgent: "consumer/1.0", hooks: nil)
    }

    /// Streamed uploads, from a file or a stream, with progress.
    public static func upload(account: AccountClient, file: URL) async throws {
        _ = try await account.attachments.create(
            body: .file(file, contentType: "image/png") { sent, total in _ = (sent, total) },
            name: "a.png")
        _ = try await account.campfires.createUpload(
            campfireId: 1,
            body: .stream(contentType: "text/plain", length: 2, onProgress: nil) { InputStream(data: Data("hi".utf8)) },
            name: "a.txt")
        _ = RequestBody.data(Data(), contentType: "text/plain")
    }

    // MARK: - Cache policy and reactive reads (SPEC §13)

    public static func cachedThenFresh(account: AccountClient) async throws -> [Project] {
        var latest: [Project] = []
        for try await update in account.observe({ options in
            Array(try await account.projects.list(requestOptions: options))
        }) {
            if update.source == .network && update.notModified { continue }
            latest = update.value
        }
        _ = Observed(value: 1, source: .cache, notModified: false)
        _ = ObservedPages<Project>(pages: [], source: .network, complete: true).notModified
        _ = ObservedPages<Project>(pages: [], source: .network, complete: true, notModified: true)
        let cachedOnly = RequestOptions().with(Basecamp.CachePolicy.Key.self, .cacheOnly)
        do {
            _ = try await account.projects.list(requestOptions: cachedOnly)
        } catch BasecampError.cacheMiss {
            // nothing stored
        }
        _ = account.client.observe(requestOptions: .init().with(Basecamp.CachePolicy.Key.self, .networkOnly)) { _ in 1 }
        return latest
    }

    // MARK: - Server-provided links (SPEC §24)

    /// A link value from a model's typed accessor and one wrapped from a
    /// persisted string, each sent through its kind's `ByLink` sibling.
    public static func actOnLinks(
        account: AccountClient, notification: Basecamp.BasecampNotification, savedCompletionURL: String
    ) async throws -> BookmarkStatus? {
        if let unread = notification.unreadLink {
            try await account.myNotifications.markReadableReadByLink(unread)
        }
        try await account.todos.completeByLink(TodoCompletionLink(savedCompletionURL))
        let persisted: String = TodoCompletionLink(savedCompletionURL).url
        _ = persisted
        guard let bookmark = notification.bookmarkLink else { return nil }
        return try await account.bookmarks.getBookmarkByLink(
            bookmark, requestOptions: .init().with(CachePolicyKey.self, .cacheOnly))
    }

    // MARK: - Test doubles through the service protocols

    /// The fake an app test writes against the public surface alone: it
    /// conforms to the service protocol and to `BasecampFake`, implements the
    /// one method its test reaches, and inherits a throwing body for the rest.
    /// Outside the module is the only place this can be proved: the protocol,
    /// the marker and the constrained defaults all have to be public.
    struct FakeProjects: ProjectsServiceProtocol, BasecampFake {
        let project: Project
        func get(projectId: Int, requestOptions _: RequestOptions) async throws -> Project { project }
    }

    /// App code depends on the protocol; production hands it `account.projects`.
    public static func projectName(_ projects: any ProjectsServiceProtocol, projectId: Int) async throws -> String {
        try await projects.get(projectId: projectId).name
    }

    public static func realProjects(account: AccountClient) -> any ProjectsServiceProtocol {
        account.projects
    }

    public static func fakeProjects(answering project: Project) -> any ProjectsServiceProtocol {
        FakeProjects(project: project)
    }

    /// A wrapped-pagination result is constructible outside the module, so a
    /// fake can return one.
    struct FakeReports: ReportsServiceProtocol, BasecampFake {
        func personProgress(
            personId: Int, options: PersonProgressReportOptions?, requestOptions _: RequestOptions
        ) async throws -> PersonProgressResult {
            PersonProgressResult(events: ListResult([], meta: ListMeta()), person: Person(id: 1, name: "Victor Cooper"))
        }

        /// A page sibling is a requirement too, and its wrapped result is as
        /// constructible as the walk's.
        func personProgressPage(
            personId: Int, options: PersonProgressPageReportOptions?, continuation: String?,
            requestOptions _: RequestOptions
        ) async throws -> PersonProgressPageResult {
            PersonProgressPageResult(
                events: Page([], next: nil, totalCount: nil), person: Person(id: 1, name: "Victor Cooper"))
        }
    }

    public static func fakeReports() -> any ReportsServiceProtocol { FakeReports() }

    /// Defaulted-argument conveniences reach through the protocol type, and the
    /// unfaked method's error is public and matchable.
    public static func listThroughTheProtocol(_ projects: any ProjectsServiceProtocol) async -> NotFakedError? {
        do {
            _ = try await projects.list()
            _ = try await projects.list(options: ListProjectOptions(maxItems: 1))
            // A page sibling's conveniences, as a caller writes them on the class.
            let first = try await projects.listPage()
            _ = try await projects.listPage(continuation: first.next)
            return nil
        } catch {
            return error as? NotFakedError
        }
    }
}

// MARK: - Configuration entry checks (SPEC §9, §24)

extension PublicAPIConsumer {
    /// An app filters the lists it builds at run time with the checks the
    /// initializer applies, so the initializer never traps on them.
    public static func filteredConfig(hosts: [String], origins: [String]) -> (BasecampConfig, [String]) {
        let goodHosts = Set(hosts.filter { BasecampConfig.refusal(developmentHost: $0) == nil })
        var refused: [BasecampConfig.Refusal] = hosts.compactMap { BasecampConfig.refusal(developmentHost: $0) }
        refused += origins.compactMap { BasecampConfig.refusal(webOrigin: $0, developmentHosts: Set(hosts)) }
        let goodOrigins = Set(origins.filter { BasecampConfig.refusal(webOrigin: $0, developmentHosts: goodHosts) == nil })
        let made = BasecampConfig.Refusal(entry: "x", reason: "y")
        _ = (made == refused.first, Set(refused))
        return (
            BasecampConfig(developmentHTTPHosts: goodHosts, webOrigins: goodOrigins),
            refused.map { "\($0.entry) \($0.reason) \($0.description)" })
    }
}

// MARK: - Read-your-writes and idempotency keys (SPEC §13)

extension PublicAPIConsumer {
    /// A read that must reflect the app's own writes, as an app writes it:
    /// `require` under the SDK's key, the not-confirmed failure caught by its
    /// own type (BasecampError stays closed), and the jar handle for a token
    /// carried in from elsewhere.
    public static func confirmedRead(_ client: BasecampClient, account: String, token: String?) async -> String {
        if let token { try? client.freshAfter.absorb(token) }
        let carried = client.freshAfter.tokens().joined(separator: ", ")
        do {
            let project = try await client.forAccount(account).projects.get(
                projectId: 1, requestOptions: .init().with(FreshnessMode.Key.self, .require))
            return project.name
        } catch let error as NotConfirmedError {
            let freshness: NotConfirmedError.Freshness = error.freshness
            switch freshness {
            case .stale, .unknown: break
            }
            client.freshAfter.clear()
            return "\(carried) \(freshness.rawValue) \(error.httpStatus) \(error.isRetryable) \(error.exitCode) \(error.localizedDescription)"
        } catch {
            let mode: FreshnessMode = .omit
            _ = (mode == .automatic, FreshnessMode.require)
            return "\(error)"
        }
    }

    /// A create the app persisted a key for, resent with that key; a refusal
    /// whose outcome is unknown comes back as its own type, with the key.
    public static func keyedCreate(_ client: BasecampClient, account: String, key: String) async throws -> String? {
        do {
            _ = try await client.forAccount(account).projects.create(
                req: CreateProjectRequest(name: "x"),
                requestOptions: RequestOptions(headers: ["Idempotency-Key": key]))
            return nil
        } catch let error as OutcomeUnknownError {
            _ = OutcomeUnknownError(idempotencyKey: key, httpStatus: 410)
            return "\(error.idempotencyKey) \(error.httpStatus) \(error.isRetryable) \(error.exitCode) \(error.code) \(error.hint) \(error.requestId ?? "")"
        }
    }
}
