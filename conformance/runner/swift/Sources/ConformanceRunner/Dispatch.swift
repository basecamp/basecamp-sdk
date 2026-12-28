import Basecamp
import ConformanceSupport
import Foundation

enum RunnerError: Error, CustomStringConvertible {
    case unknownOperation(String)
    /// A fixture parameter the dispatch table cannot use as written.
    case badParameter(String)
    /// A decoded response the dispatch table cannot reduce to a case result —
    /// an empty collection where the fixture's responseBody assertions read a
    /// specific element. Reporting nothing would make those assertions vacuous.
    case emptyResult(String)

    var description: String {
        switch self {
        case .unknownOperation(let op): "Unknown operation: \(op)"
        case .badParameter(let detail): "Fixture parameter: \(detail)"
        case .emptyResult(let detail): "Empty result: \(detail)"
        }
    }
}

// MARK: - Fixture parameter helpers

/// These throw rather than substituting a default. A missing or non-integral
/// `projectId` that quietly became `0` still produced a request the scripted
/// transport answered from the queue — a green test for a call to the wrong
/// resource, which is the exact false-green class this runner exists to catch.
/// A wrong-typed optional is the same fault one step quieter: it drops the
/// field and the requestBody assertion never sees what it was meant to pin.
extension Optional where Wrapped == [String: JSON] {
    func longParam(_ key: String) throws -> Int {
        guard let value = self?[key] else {
            throw RunnerError.badParameter("missing integer parameter \"\(key)\"")
        }
        guard let int = value.intValue, let narrowed = Int(exactly: int) else {
            throw RunnerError.badParameter(
                "parameter \"\(key)\" must be an integer, got \(value.display)")
        }
        return narrowed
    }

    /// Reads the first key that is present, for the operations whose fixtures
    /// spell one path parameter two ways. Replaces a `== 0` sentinel that could
    /// not tell an absent key from an id that legitimately read zero.
    func longParam(anyOf keys: [String]) throws -> Int {
        for key in keys where self?[key] != nil {
            return try longParam(key)
        }
        let tried = keys.map { "\"\($0)\"" }.joined(separator: " or ")
        throw RunnerError.badParameter("missing integer parameter \(tried)")
    }

    func stringParam(_ key: String) throws -> String {
        guard let value = self?[key] else {
            throw RunnerError.badParameter("missing string parameter \"\(key)\"")
        }
        guard let string = value.stringValue else {
            throw RunnerError.badParameter(
                "parameter \"\(key)\" must be a string, got \(value.display)")
        }
        return string
    }

    func optString(_ key: String) throws -> String? {
        guard let value = self?[key] else { return nil }
        guard let string = value.stringValue else {
            throw RunnerError.badParameter(
                "parameter \"\(key)\" must be a string, got \(value.display)")
        }
        return string
    }

    func optLong(_ key: String) throws -> Int? {
        guard let value = self?[key] else { return nil }
        guard let int = value.intValue, let narrowed = Int(exactly: int) else {
            throw RunnerError.badParameter(
                "parameter \"\(key)\" must be an integer, got \(value.display)")
        }
        return narrowed
    }

    /// A clearable id: `""` clears it, an integer sets it.
    func optIdChange(_ key: String) throws -> IdChange? {
        if self?[key]?.stringValue == "" { return .clear }
        return try optLong(key).map(IdChange.to)
    }

    /// A to-do's `repetition_schedule_attributes`, decoded into the SDK's typed
    /// value through its own decoder. The typed value must re-encode to exactly
    /// what the fixture wrote: a key the type doesn't carry would otherwise be
    /// dropped here, and the requestBody assertion would pin a body the fixture
    /// never asked the SDK to send.
    func optRepetitionSchedule(_ key: String) throws -> TodoRepetitionScheduleAttributes? {
        guard let value = self?[key] else { return nil }
        guard case .object = value else {
            throw RunnerError.badParameter(
                "parameter \"\(key)\" must be an object, got \(value.display)")
        }
        let decoded = try BaseService.decoder.decode(
            TodoRepetitionScheduleAttributes.self, from: JSONEncoder().encode(value))
        guard JSON.parse(try BaseService.encoder.encode(decoded)) == value else {
            throw RunnerError.badParameter(
                "parameter \"\(key)\" does not round-trip through TodoRepetitionScheduleAttributes: \(value.display)")
        }
        return decoded
    }

    func optBool(_ key: String) throws -> Bool? {
        guard let value = self?[key] else { return nil }
        guard let bool = value.boolValue else {
            throw RunnerError.badParameter(
                "parameter \"\(key)\" must be a boolean, got \(value.display)")
        }
        return bool
    }

    func intArray(_ key: String) throws -> [Int]? {
        guard let value = self?[key] else { return nil }
        guard let array = value.arrayValue else {
            throw RunnerError.badParameter(
                "parameter \"\(key)\" must be an array, got \(value.display)")
        }
        return try array.map { element in
            guard let int = element.intValue, let narrowed = Int(exactly: int) else {
                throw RunnerError.badParameter(
                    "parameter \"\(key)\" must contain only integers, got \(element.display)")
            }
            return narrowed
        }
    }
}

extension TestCase {
    /// The case's `link`, its leading `{origin}` replaced by the origin of the
    /// client's configured base URL. Missing is a malformed fixture, not an
    /// empty link: an empty one would be refused and read as a passing refusal.
    func linkParam(_ account: AccountClient) throws -> String {
        guard let link else { throw RunnerError.badParameter("missing \"link\"") }
        // Anywhere in the link, so a case can put characters before the origin.
        // `{{foreignOrigin}}` is the second mock origin, as in a mock's headers.
        let baseURL = account.client.config.baseURL
        return link.replacingOccurrences(of: "{origin}", with: baseURL)
            .replacingOccurrences(of: "{{foreignOrigin}}", with: foreignOrigin(for: baseURL))
    }
}

/// Re-serializes a decoded SDK model through the SDK's own encoder (snake_case
/// keys) so responseBody assertions see wire-shaped field names.
private func resultJSON<T: Encodable>(_ value: T) throws -> JSON? {
    JSON.parse(try BaseService.encoder.encode(value))
}

/// The date window every GetUpcomingSchedule case is dispatched with. Fixed in
/// the runner rather than read from the case: the cases predate the
/// requestQueryParam assertion, which could now pin it.
private let upcomingWindowStart = "2026-06-01"
private let upcomingWindowEnd = "2026-06-30"

/// The query every Search case is dispatched with, fixed for the same reason. It
/// is required, and the mock returns its queued body regardless of what is asked
/// for.
private let searchQuery = "Leto"

/// Flattens a search result list into top-level scalars, one group per branch of
/// BC3's polymorphic search projection.
///
/// Flat and scalar for the reason summarizeProjects gives. Boolean for a second
/// reason: the response is an ARRAY and no assertion type expresses absence
/// inside one — there is headerAbsent and requestBodyAbsent, but no
/// responseBodyAbsent — and the file-attachment branch is recognized precisely BY
/// the absence of the five envelope keys. Encoding that as a boolean is the
/// established idiom (last_has_upload).
///
/// Each hit is selected by predicate rather than by index, so a fixture can
/// present one branch alone and still assert the others report honestly.
///
/// Every value comes off the DECODED model, which is what makes this a decode
/// test of the #651 modelling rather than a transport test: Swift has no
/// wire-replay runner, so before this fixture nothing offline reached the
/// special branches here at all.
private func summarizeSearch(_ results: [SearchResult]) -> JSON {
    let generic = results.first { $0.type != nil }
    let attachment = results.first { $0.type == nil }
    let uploadLine = results.first { $0.type == "Chat::Lines::Upload" }
    let needle = results.first { $0.type == "Gauge::Needle" }
    let kanban = results.first { $0.type == "Kanban::Column" }
    let uploadAttachment = uploadLine?.attachments?.first
    let needleAttachment = needle?.attachments?.first

    return .object([
        "result_count": .int(Int64(results.count)),
        "bubble_up_url_count": .int(Int64(results.filter { $0.bubbleUpUrl != nil }.count)),

        // The generic recording envelope — the control group.
        "generic_type": .string(generic?.type ?? ""),
        "generic_has_id": .bool(generic?.id != nil),
        "generic_has_title": .bool(generic?.title != nil),
        "generic_has_type": .bool(generic?.type != nil),
        "generic_has_url": .bool(generic?.url != nil),
        "generic_has_app_url": .bool(generic?.appUrl != nil),

        // The file-attachment branch: searches/_attachment.json.jbuilder writes
        // its own projection, so the absence of a type IS the discriminator.
        "attachment_has_id": .bool(attachment?.id != nil),
        "attachment_has_title": .bool(attachment?.title != nil),
        "attachment_has_type": .bool(attachment?.type != nil),
        "attachment_has_url": .bool(attachment?.url != nil),
        "attachment_has_app_url": .bool(attachment?.appUrl != nil),
        "attachment_has_content": .bool(attachment?.content != nil),
        "attachment_has_description": .bool(attachment?.description != nil),
        "attachment_filename": .string(attachment?.filename ?? ""),
        "attachment_content_type": .string(attachment?.contentType ?? ""),
        "attachment_byte_size": .int(Int64(attachment?.byteSize ?? 0)),
        "attachment_previewable": .bool(attachment?.previewable ?? false),
        // Float-spelled on the wire (1920.0). Foundation's JSONDecoder accepts
        // an integral-valued JSON float into an integer field, so `Int32?`
        // narrows it without a FlexibleInt wrapper — verified, not assumed.
        "attachment_width": .int(Int64(attachment?.width ?? 0)),
        "attachment_height": .int(Int64(attachment?.height ?? 0)),

        // The chat upload line: a bespoke six-key attachments aggregate carrying
        // title/url and NONE of the rich-text id/sgid/preview keys.
        "upload_line_type": .string(uploadLine?.type ?? ""),
        "upload_boosts_count": .int(Int64(uploadLine?.boostsCount ?? 0)),
        "upload_attachment_filename": .string(uploadAttachment?.filename ?? ""),
        "upload_attachment_has_title": .bool(uploadAttachment?.title != nil),
        "upload_attachment_has_id": .bool(uploadAttachment?.id != nil),
        "upload_attachment_has_sgid": .bool(uploadAttachment?.sgid != nil),

        // The gauge needle: the same attachments key carrying the OTHER variant
        // — the rich-text one, with id and sgid populated.
        "needle_type": .string(needle?.type ?? ""),
        "needle_color": .string(needle?.color ?? ""),
        "needle_position": .int(Int64(needle?.position ?? 0)),
        "needle_comments_count": .int(Int64(needle?.commentsCount ?? 0)),
        "needle_comment_count": .int(Int64(needle?.commentCount ?? 0)),
        "needle_boosts_count": .int(Int64(needle?.boostsCount ?? 0)),
        "needle_attachment_has_id": .bool(needleAttachment?.id != nil),
        "needle_attachment_has_sgid": .bool(needleAttachment?.sgid != nil),
        "needle_attachment_width": .int(Int64(needleAttachment?.width ?? 0)),

        // The kanban list: list-partial keys over the envelope, on_hold nested,
        // and a color emitted unconditionally with a null value.
        "kanban_type": .string(kanban?.type ?? ""),
        "kanban_position": .int(Int64(kanban?.position ?? 0)),
        "kanban_cards_count": .int(Int64(kanban?.cardsCount ?? 0)),
        "kanban_comment_count": .int(Int64(kanban?.commentCount ?? 0)),
        "kanban_subscriber_count": .int(Int64(kanban?.subscribers?.count ?? 0)),
        "kanban_has_color": .bool(kanban?.color != nil),
        "kanban_has_on_hold": .bool(kanban?.onHold != nil),
        "kanban_on_hold_cards_count": .int(Int64(kanban?.onHold?.cardsCount ?? 0)),
    ])
}

/// Flattens the upcoming-schedule envelope into top-level scalars.
///
/// Go and TypeScript resolve a responseBody path as a top-level key only, so the
/// assertions read scalars rather than walk into the arrays. Every value here
/// comes off the decoded model, which is what makes the case a decode test and
/// not a transport test.
private func summarizeUpcoming(_ envelope: GetUpcomingScheduleResponseContent) -> JSON {
    var summary: [String: JSON] = [
        "schedule_entries_count": .int(Int64(envelope.scheduleEntries.count)),
        "recurring_occurrences_count": .int(Int64(envelope.recurringScheduleEntryOccurrences.count)),
        "assignables_count": .int(Int64(envelope.assignables.count)),
    ]
    if let entry = envelope.scheduleEntries.first {
        summary["entry_summary"] = .string(entry.summary)
        summary["entry_recurring"] = .bool(entry.recurring)
        summary["entry_bucket_name"] = .string(entry.bucket.name)
        summary["entry_starts_at_form"] = .string(entry.startsAt.date == nil ? "date-time" : "date")
    }
    if let occurrence = envelope.recurringScheduleEntryOccurrences.first {
        summary["occurrence_recurring"] = .bool(occurrence.recurring)
        summary["occurrence_all_day"] = .bool(occurrence.allDay)
        summary["occurrence_starts_at"] = .string(occurrence.startsAt.wireValue)
        summary["occurrence_starts_at_form"] = .string(occurrence.startsAt.date == nil ? "date-time" : "date")
    }
    if let assignable = envelope.assignables.first {
        summary["assignable_content"] = .string(assignable.content)
        summary["assignable_type"] = .string(assignable.type)
        summary["assignable_parent_title"] = .string(assignable.parent.title)
        summary["assignable_completion_url"] = .string(assignable.completionUrl)
    }
    return .object(summary)
}

/// Flattens a merged upcoming schedule into top-level scalars, for the reason
/// summarizeUpcoming gives. `order` is each merged entry as
/// `<id>/<comments_count>`: comments_count tells apart two occurrences that
/// share an id. Every value is read off the SDK's own model.
private func summarizeMergedUpcoming(_ merged: MergedUpcomingSchedule) -> JSON {
    .object([
        "schedule_entries_count": .int(Int64(merged.scheduleEntries.count)),
        "order": .string(merged.scheduleEntries.map { "\($0.id)/\($0.commentsCount)" }.joined(separator: ",")),
        "assignables_count": .int(Int64(merged.assignables.count)),
        "assignable_ids": .string(merged.assignables.map { String($0.id) }.joined(separator: ",")),
    ])
}

/// Exposes representative decoded template-library fields as portable scalars.
private func summarizeTemplateLibraryTodolists(_ library: TemplateLibraryTodolists) -> JSON {
    .object([
        "bucket_id": .int(Int64(library.bucket.id)),
        "todoset_id": .int(Int64(library.todoset.id)),
        "first_todolist_id": .int(Int64(library.todolists.first?.id ?? 0)),
    ])
}

private func summarizeTemplateLibraryCardTables(_ library: TemplateLibraryCardTables) -> JSON {
    var summary: [String: JSON] = [
        "bucket_id": .int(Int64(library.bucket.id)),
        "has_kanban_boardset": .bool(library.kanbanBoardset != nil),
        "card_tables_count": .int(Int64(library.cardTables.count)),
    ]
    if let boardset = library.kanbanBoardset {
        summary["kanban_boardset_id"] = .int(Int64(boardset.id))
    }
    if let first = library.cardTables.first {
        summary["first_card_table_id"] = .int(Int64(first.id))
    }
    return .object(summary)
}

private func summarizeCardTable(_ cardTable: CardTable) -> JSON {
    var summary: [String: JSON] = [
        "id": .int(Int64(cardTable.id)),
        "title": .string(cardTable.title),
        "lists_count": .int(Int64(cardTable.lists?.count ?? 0)),
    ]
    if let parent = cardTable.parent {
        summary["parent_id"] = .int(Int64(parent.id))
    }
    if let position = cardTable.position {
        summary["position"] = .int(Int64(position))
    }
    return .object(summary)
}

private func summarizeTemplateLibraryCopy(_ copy: TemplateLibraryCopy) -> JSON {
    var summary: [String: JSON] = [
        "id": .int(Int64(copy.id)),
        "status": .string(copy.status.rawValue),
    ]
    if let destination = copy.destinationTodolist {
        summary["destination_todolist_id"] = .int(Int64(destination.id))
    }
    if let cardTable = copy.destinationCardTable {
        summary["destination_card_table_id"] = .int(Int64(cardTable.id))
    }
    return .object(summary)
}

private func summarizeTemplatification(_ templatification: Templatification) -> JSON {
    var summary: [String: JSON] = [
        "id": .int(Int64(templatification.id)),
        "status": .string(templatification.status.rawValue),
    ]
    if let destination = templatification.destinationTodolist {
        summary["destination_todolist_id"] = .int(Int64(destination.id))
    }
    if let cardTable = templatification.destinationCardTable {
        summary["destination_card_table_id"] = .int(Int64(cardTable.id))
    }
    return .object(summary)
}

private func summarizeTodolist(_ todolist: Todolist) -> JSON {
    .object([
        "id": .int(Int64(todolist.id)),
        "title": .string(todolist.title),
    ])
}

/// Flattens a poll page into top-level scalars; null and absence become boolean
/// predicates because a responseBody path is a top-level key only.
private func summarizeEventFeedPage(_ page: PollEventsResponseContent) -> JSON {
    var result: [String: JSON] = [
        "event_count": .int(Int64(page.events.count)),
        "position": .string(page.position),
        "has_next": .bool(!(page.next ?? "").isEmpty),
    ]
    guard let first = page.events.first else { return .object(result) }
    result["first_event_id"] = .int(Int64(first.id))
    result["first_event_type"] = .string(first.eventType)
    result["first_recording_id"] = .int(Int64(first.recordingId))
    result["first_performed_by_null"] = .bool(first.performedById == nil)
    result["first_has_details"] = .bool(first.details != nil)
    for event in page.events {
        // `details` is a verbatim document (JSONValue); read the members the fixture pins.
        guard case .object(let details)? = event.details else { continue }
        func int(_ key: String) -> Int64? {
            if case .number(let n)? = details[key] { return Int64(n) }
            return nil
        }
        func string(_ key: String) -> String? {
            if case .string(let s)? = details[key] { return s }
            return nil
        }
        let explicitNull = { (key: String) -> Bool in
            if case .null? = details[key] { return true }
            return false
        }
        if let boostId = int("boost_id") {
            if explicitNull("boosted_event_id") && explicitNull("boosted_event_type") {
                // A boost on the recording itself: both boosted_* members are explicit nulls.
                result["recording_boost_id"] = .int(boostId)
                result["recording_boost_nulls"] = .bool(true)
            } else {
                result["boost_id"] = .int(boostId)
                if let performer = event.performedById { result["boost_performed_by_id"] = .int(Int64(performer)) }
                if let boosted = int("boosted_event_id") { result["boosted_event_id"] = .int(boosted) }
                if let boostedType = string("boosted_event_type") { result["boosted_event_type"] = .string(boostedType) }
            }
        }
        if let column = int("column_id") { result["moved_column_id"] = .int(column) }
        if let previous = int("previous_column_id") { result["moved_previous_column_id"] = .int(previous) }
    }
    return .object(result)
}

private func summarizeInboxPage(_ page: PollInboxResponseContent) -> JSON {
    var result: [String: JSON] = [
        "item_count": .int(Int64(page.items.count)),
        "position": .string(page.position),
        "has_next": .bool(!(page.next ?? "").isEmpty),
    ]
    guard let first = page.items.first, let last = page.items.last else { return .object(result) }
    result["first_addressing_id"] = .int(Int64(first.addressingId))
    result["first_reason"] = .string(first.reason)
    result["first_event_id"] = .int(Int64(first.event.id))
    result["first_event_type"] = .string(first.event.eventType)
    result["last_addressing_id"] = .int(Int64(last.addressingId))
    result["last_reason"] = .string(last.reason)
    return .object(result)
}

/// Flattens an accumulated project list into top-level scalars.
///
/// Flat and scalar because that is the only path form every runner can resolve:
/// Go and TypeScript read a responseBody path as a top-level key with no dot
/// splitting, and this runner's navigator (like Kotlin's) descends through
/// objects only, so neither a dotted path nor an array index is portable.
///
/// It exists so a fixture can prove the items of a followed page were
/// ACCUMULATED, not merely fetched. requestCount only sees that the second
/// request happened, and meta.totalCount is the X-Total-Count header rather than
/// the item count, so an SDK that fetched page 2 and discarded its body
/// satisfies both.
private func summarizeProjects(_ projects: [Project]) -> JSON {
    .object([
        "project_count": .int(Int64(projects.count)),
        "first_project_id": .int(Int64(projects.first?.id ?? 0)),
        "last_project_id": .int(Int64(projects.last?.id ?? 0)),
    ])
}

/// Flattens a Ping list into top-level scalars, for the reason summarizeProjects
/// gives. The ids and the first room_url show the array was decoded in the
/// order served, not merely received.
private func summarizePings(_ pings: [Ping]) -> JSON {
    .object([
        "ping_count": .int(Int64(pings.count)),
        "first_ping_id": .int(Int64(pings.first?.id ?? 0)),
        "last_ping_id": .int(Int64(pings.last?.id ?? 0)),
        "first_ping_room_url": .string(pings.first?.roomUrl ?? ""),
    ])
}

/// Flattens the versions array into top-level scalars.
///
/// GET /uploads/{id}/versions.json returns an ARRAY and a responseBody path
/// resolves as a top-level key only. Every value comes off the DECODED model,
/// which is what makes this a decode test of the retype that closes #649 rather
/// than a transport test.
private func summarizeUploadVersions(_ versions: [UploadVersion]) -> JSON {
    var summary: [String: JSON] = [
        "versions_count": .int(Int64(versions.count)),
        "current_count": .int(Int64(versions.filter { $0.upload?.current == true }.count)),
    ]
    if let first = versions.first {
        summary["first_action"] = .string(first.action)
        if let file = first.upload {
            summary["first_filename"] = .string(file.filename)
            if let contentType = file.contentType { summary["first_content_type"] = .string(contentType) }
            if let byteSize = file.byteSize { summary["first_byte_size"] = .int(Int64(byteSize)) }
            summary["first_current"] = .bool(file.current)
        }
    }
    if let last = versions.last {
        summary["last_action"] = .string(last.action)
        // A version whose recordable no longer resolves omits the upload object
        // entirely — the optionality UploadVersion.upload declares.
        summary["last_has_upload"] = .bool(last.upload != nil)
    }
    return .object(summary)
}

/// Reduces a page to what the page-read fixtures assert on. `next` has the
/// mock server's origin (scheme://host[:port] of the configured base URL)
/// replaced by the literal `{origin}` when it starts with it, so the fixture
/// can pin the resolved continuation without naming the runner's port.
private func pageMeta<Item>(_ page: Page<Item>, account: AccountClient) -> PageMeta {
    PageMeta(
        itemCount: page.items.count,
        hasNext: page.hasNext,
        next: page.next.map { originTemplated($0, baseURL: account.baseURL) },
        totalCount: page.totalCount)
}

private func originTemplated(_ url: String, baseURL: String) -> String {
    guard let origin = mockOrigin(baseURL) else { return url }
    return url.hasPrefix(origin) ? "{origin}" + url.dropFirst(origin.count) : url
}

/// A case's literal continuation with its leading `{origin}` written as the
/// mock server's origin: the inverse of `originTemplated`.
private func originFilled(_ continuation: String, baseURL: String) -> String {
    guard continuation.hasPrefix("{origin}"), let origin = mockOrigin(baseURL) else { return continuation }
    return origin + continuation.dropFirst("{origin}".count)
}

private func mockOrigin(_ baseURL: String) -> String? {
    guard let base = URL(string: baseURL), let scheme = base.scheme, let host = base.host else {
        return nil
    }
    return "\(scheme)://\(host)" + (base.port.map { ":\($0)" } ?? "")
}

/// Dispatches the test operation against the SDK and returns observed metadata.
/// Direct port of the Kotlin dispatch table.
func dispatchOperation(_ tc: TestCase, _ account: AccountClient) async throws -> DispatchResult {
    let pathParams = tc.pathParams
    let rb = tc.requestBody

    switch tc.operation {
    case "ListProjects":
        let maxItems = tc.configOverrides?.maxItems
        let page = tc.configOverrides?.page
        // A page of 0 or less is forwarded too: the SDK, not the runner, must
        // leave it off the walk's first request (SPEC §8).
        let options = (maxItems ?? 0) > 0 || page != nil
            ? ListProjectOptions(page: page, maxItems: maxItems)
            : nil
        let result = try await account.projects.list(
            options: options, requestOptions: tc.sdkRequestOptions)
        return DispatchResult(
            totalCount: result.meta.totalCount,
            truncated: result.meta.truncated,
            resultJSON: summarizeProjects(result.items))

    // SPEC section 8, Single-Page Reads. The first call takes the fixture's
    // literal continuation; each `followNext` call passes the previous page's
    // `next` back through its string form, stopping at the last page.
    // Assertions read the last page.
    //
    // A positive configOverrides.page rides on the FIRST call only, as the
    // options a caller would pass; the followed calls carry the continuation,
    // which wins over any page.
    case "ListProjectsPage":
        let firstPage = tc.configOverrides?.page ?? 0
        var page = try await account.projects.listPage(
            options: firstPage > 0 ? ListPageProjectOptions(page: firstPage) : nil,
            continuation: tc.continuation.map { originFilled($0, baseURL: account.baseURL) })
        for _ in 0..<(tc.followNext ?? 0) {
            guard let next = page.next else { break }
            page = try await account.projects.listPage(continuation: String(next))
        }
        return DispatchResult(page: pageMeta(page, account: account))

    case "GetPersonProgressPage":
        let personId = try pathParams.longParam("personId")
        let firstPage = tc.configOverrides?.page ?? 0
        var result = try await account.reports.personProgressPage(
            personId: personId,
            options: firstPage > 0 ? PersonProgressPageReportOptions(page: firstPage) : nil,
            continuation: tc.continuation.map { originFilled($0, baseURL: account.baseURL) })
        for _ in 0..<(tc.followNext ?? 0) {
            guard let next = result.events.next else { break }
            result = try await account.reports.personProgressPage(
                personId: personId, continuation: String(next))
        }
        var meta = pageMeta(result.events, account: account)
        meta.personId = result.person.id.value
        return DispatchResult(page: meta)

    // q comes from the case's queryParams when it names one, else nil: given a
    // continuation, a page read needs no q (the continuation carries it); with
    // neither, the SDK throws a usage error before any request.
    case "SearchPage":
        let firstPage = tc.configOverrides?.page ?? 0
        var page = try await account.search.searchPage(
            q: (tc.queryParams?["q"]).map(\.queryText),
            options: firstPage > 0 ? SearchPageSearchOptions(page: firstPage) : nil,
            continuation: tc.continuation.map { originFilled($0, baseURL: account.baseURL) })
        for _ in 0..<(tc.followNext ?? 0) {
            guard let next = page.next else { break }
            page = try await account.search.searchPage(continuation: String(next))
        }
        return DispatchResult(page: pageMeta(page, account: account))

    case "Search":
        let results = try await account.search.search(q: searchQuery)
        return DispatchResult(resultJSON: summarizeSearch(results.items))

    case "GetProject":
        let project = try await account.projects.get(
            projectId: pathParams.longParam("projectId"), requestOptions: tc.sdkRequestOptions)
        return DispatchResult(resultJSON: try resultJSON(project))

    case "ListRecentProjects":
        let recentProjects = try await account.projects.listRecentProjects()
        return DispatchResult(resultJSON: summarizeProjects(recentProjects))

    case "JoinProject":
        try await account.projects.joinProject(projectId: pathParams.longParam("projectId"))
        return DispatchResult()

    case "RecordProjectVisit":
        try await account.projects.recordProjectVisit(projectId: pathParams.longParam("projectId"))
        return DispatchResult()

    case "ListPings":
        let pings = try await account.pings.list()
        return DispatchResult(resultJSON: summarizePings(pings))

    case "CreatePing":
        let ping = try await account.pings.create(
            req: CreatePingRequest(
                newGroup: rb.optBool("new_group"),
                userIds: rb.intArray("user_ids") ?? []))
        return DispatchResult(resultJSON: try resultJSON(ping))

    case "CreateEmbed":
        let embed = try await account.embeds.create(req: CreateEmbedRequest(url: rb.stringParam("url")))
        return DispatchResult(resultJSON: try resultJSON(embed))

    case "ListHillChartVersions":
        let versions = try await account.hillCharts.listVersions(todosetId: pathParams.longParam("todosetId"))
        return DispatchResult(totalCount: versions.meta.totalCount, truncated: versions.meta.truncated)

    case "CreateHillChartVersion":
        var dots: [HillChartDotPosition]?
        if let raw = rb?["dots"] {
            guard let array = raw.arrayValue else {
                throw RunnerError.badParameter("parameter \"dots\" must be an array, got \(raw.display)")
            }
            dots = try array.map { element in
                let dot = element.objectValue
                guard let position = Int32(exactly: try dot.longParam("position")) else {
                    throw RunnerError.badParameter("dot position out of range: \(element.display)")
                }
                return HillChartDotPosition(id: try dot.longParam("id"), position: position)
            }
        }
        let version = try await account.hillCharts.createVersion(
            todosetId: pathParams.longParam("todosetId"),
            req: CreateHillChartVersionRequest(
                description: rb.optString("description"),
                dots: dots,
                subscriptions: rb.intArray("subscriptions")))
        return DispatchResult(resultJSON: try resultJSON(version))

    case "GetHillChartVersion":
        let version = try await account.hillCharts.getVersion(
            todosetId: pathParams.longParam("todosetId"), versionId: pathParams.longParam("versionId"))
        return DispatchResult(resultJSON: try resultJSON(version))

    case "ListDoors":
        let doors = try await account.doors.list(bucketId: pathParams.longParam("bucketId"))
        return DispatchResult(resultJSON: try resultJSON(doors))

    case "GetDoor":
        let door = try await account.doors.get(doorId: pathParams.longParam("doorId"))
        return DispatchResult(resultJSON: try resultJSON(door))

    case "CreateDoor":
        guard let object = rb?["door"]?.objectValue else {
            throw RunnerError.badParameter(
                "parameter \"door\" must be an object, got \(rb?["door"]?.display ?? "nothing")")
        }
        let fields: [String: JSON]? = object
        let door = try await account.doors.create(
            bucketId: pathParams.longParam("bucketId"),
            req: CreateDoorRequest(
                door: CreateDoorPayload(
                    service: fields.stringParam("service"),
                    url: fields.stringParam("url"),
                    description: fields.optString("description"),
                    title: fields.optString("title")),
                visibleToClients: rb.optBool("visible_to_clients")))
        return DispatchResult(resultJSON: try resultJSON(door))

    case "UpdateDoor":
        var payload: UpdateDoorPayload?
        if let raw = rb?["door"] {
            guard let fields = raw.objectValue else {
                throw RunnerError.badParameter("parameter \"door\" must be an object, got \(raw.display)")
            }
            let door: [String: JSON]? = fields
            payload = UpdateDoorPayload(
                description: try door.optString("description"),
                service: try door.optString("service"),
                title: try door.optString("title"),
                url: try door.optString("url"))
        }
        let door = try await account.doors.update(
            doorId: pathParams.longParam("doorId"),
            req: UpdateDoorRequest(door: payload, visibleToClients: rb.optBool("visible_to_clients")))
        return DispatchResult(resultJSON: try resultJSON(door))

    case "DeleteDoor":
        try await account.doors.delete(doorId: pathParams.longParam("doorId"))
        return DispatchResult()

    case "GetRecording":
        let recording = try await account.recordings.get(recordingId: pathParams.longParam("recordingId"))
        return DispatchResult(resultJSON: try resultJSON(recording))

    case "GetEmbed":
        let embed = try await account.embeds.get(sgid: pathParams.stringParam("sgid"))
        return DispatchResult(resultJSON: try resultJSON(embed))

    case "GetTemplateLibraryTodolists":
        let library = try await account.templates.getLibraryTodolists()
        return DispatchResult(resultJSON: summarizeTemplateLibraryTodolists(library))

    case "GetTemplateLibraryCardTables":
        let library = try await account.templates.getLibraryCardTables()
        return DispatchResult(resultJSON: summarizeTemplateLibraryCardTables(library))

    case "CreateTemplateLibraryCardTable":
        let cardTable = try await account.templates.createLibraryCardTable(
            req: CreateTemplateLibraryCardTableRequest(name: rb.stringParam("name")))
        return DispatchResult(resultJSON: summarizeCardTable(cardTable))

    case "CreateTemplateLibraryTodolist":
        let todolist = try await account.templates.createLibraryTodolist(
            req: CreateTemplateLibraryTodolistRequest(
                description: rb.optString("description"),
                name: rb.stringParam("name")))
        return DispatchResult(resultJSON: summarizeTodolist(todolist))

    case "CreateTemplatification":
        let templatification = try await account.templates.createTemplatification(
            bucketId: pathParams.longParam("bucketId"),
            recordingId: pathParams.longParam("recordingId"),
            req: CreateTemplatificationRequest(
                copyAssignments: rb.optBool("copy_assignments"),
                copyComments: rb.optBool("copy_comments"),
                moveCardsToTriage: rb.optBool("move_cards_to_triage"),
                templateName: rb.optString("template_name")))
        return DispatchResult(resultJSON: summarizeTemplatification(templatification))

    case "GetTemplatification":
        let templatification = try await account.templates.getTemplatification(
            bucketId: pathParams.longParam("bucketId"),
            recordingId: pathParams.longParam("recordingId"),
            templatificationId: pathParams.longParam("templatificationId"))
        return DispatchResult(resultJSON: summarizeTemplatification(templatification))

    case "CreateTemplateLibraryCopy":
        let libraryCopy = try await account.templates.createLibraryCopy(
            req: CreateTemplateLibraryCopyRequest(
                addingPeopleConfirmed: rb.optBool("adding_people_confirmed"),
                destinationParentId: rb.optLong("destination_parent_id"),
                destinationProjectId: rb.optLong("destination_project_id"),
                templateRecordingId: rb.longParam("template_recording_id")))
        return DispatchResult(resultJSON: summarizeTemplateLibraryCopy(libraryCopy))

    case "CreateProjectFromTemplate":
        let construction = try await account.templates.createProject(
            templateId: pathParams.longParam("templateId"),
            req: CreateProjectFromTemplateRequest(
                project: ProjectConstructionAttributes(
                    name: rb.stringParam("name"),
                    description: rb.optString("description"),
                    startDate: rb.optString("start_date"))))
        return DispatchResult(resultJSON: .object([
            "id": .int(Int64(construction.id)),
            "status": .string(construction.status.rawValue),
        ]))

    case "GetTemplateLibraryCopy":
        let libraryCopy = try await account.templates.getLibraryCopy(copyId: pathParams.longParam("copyId"))
        return DispatchResult(resultJSON: summarizeTemplateLibraryCopy(libraryCopy))

    case "PollEvents":
        let page = try await account.eventFeed.pollEvents(options: PollEventsEventFeedOptions(since: "now"))
        return DispatchResult(resultJSON: summarizeEventFeedPage(page))

    case "PollInbox":
        let page = try await account.eventFeed.pollInbox(options: PollInboxEventFeedOptions(since: "now"))
        return DispatchResult(resultJSON: summarizeInboxPage(page))

    case "CreateStreamTicket":
        let ticket = try await account.eventFeed.createStreamTicket()
        return DispatchResult(resultJSON: .object([
            "ticket": .string(ticket.ticket),
            "expires_in": .int(Int64(ticket.expiresIn)),
            "url": .string(ticket.url),
        ]))

    case "CreateProject":
        _ = try await account.projects.create(
            req: CreateProjectRequest(name: rb.stringParam("name")), requestOptions: tc.sdkRequestOptions)
        return DispatchResult()

    case "UpdateProject":
        _ = try await account.projects.update(
            projectId: pathParams.longParam("projectId"),
            req: UpdateProjectRequest(name: rb.stringParam("name")), requestOptions: tc.sdkRequestOptions)
        return DispatchResult()

    case "TrashProject":
        try await account.projects.trash(
            projectId: pathParams.longParam("projectId"), requestOptions: tc.sdkRequestOptions)
        return DispatchResult()

    case "ListTodos":
        let result = try await account.todos.list(todolistId: pathParams.longParam("todolistId"))
        return DispatchResult(totalCount: result.meta.totalCount, truncated: result.meta.truncated)

    case "UpdateTodo":
        _ = try await account.todos.update(
            todoId: pathParams.longParam("todoId"),
            req: UpdateTodoRequest(
                assigneeIds: rb.intArray("assignee_ids"),
                completionSubscriberIds: rb.intArray("completion_subscriber_ids"),
                content: rb.optString("content"),
                description: rb.optString("description"),
                dueOn: rb.optString("due_on"),
                notify: rb.optBool("notify"),
                repetitionScheduleAttributes: rb.optRepetitionSchedule("repetition_schedule_attributes"),
                startsOn: rb.optString("starts_on")),
            requestOptions: tc.sdkRequestOptions)
        return DispatchResult()

    // The raw read. BC3 renders a to-do list and a group through the same
    // `todolists/_todolist.json.jbuilder` partial, so both answer with the one
    // flat Todolist shape — nothing here sniffs which came back. The decoded
    // value is returned as the case result so the fixture's responseBody
    // assertions read it back through the SDK's own encoder (snake_case keys,
    // see `resultJSON`): a decoder that yields an empty value fails those
    // assertions instead of silently reporting success (#544).
    case "GetTodolistOrGroup":
        let todolist = try await account.todolists.get(id: pathParams.longParam("id"))
        return DispatchResult(resultJSON: try resultJSON(todolist))

    // The group list answers with an array of that same flat shape. Convention
    // documented in the fixture: the FIRST decoded element is the case result,
    // so the responseBody assertions read element 0. An empty list is a failure
    // rather than a silently absent result — that would make them vacuous.
    case "ListTodolistGroups":
        let groups = try await account.todolistGroups.list(
            todolistId: pathParams.longParam("todolistId"))
        guard let firstGroup = groups.items.first else {
            throw RunnerError.emptyResult(
                "ListTodolistGroups decoded 0 groups; the responseBody assertions read element 0")
        }
        return DispatchResult(
            totalCount: groups.meta.totalCount,
            truncated: groups.meta.truncated,
            resultJSON: try resultJSON(firstGroup))

    // Synthetic scenario key (not a wire operation): the update composite
    // over `PUT /todolists/{id}`, one PUT of exactly the fields the fixture
    // sets; Basecamp keeps the rest. Deliberately variant-agnostic: a group is
    // the same endpoint, so nothing here sniffs which one it is.
    case "UpdateTodolist":
        _ = try await account.todolists.update(
            id: pathParams.longParam("id"),
            req: UpdateTodolistRequest(
                description: rb.optString("description"),
                name: rb.optString("name"),
                trackTodolist: rb.optBool("track_todolist")))
        return DispatchResult()

    // Synthetic scenario key (not a wire operation): exercises the edit
    // closure by assigning each fixture key onto the corresponding
    // TodolistFields member; only assigned fields reach the PUT. The value
    // returned (the PUT's, or the read's when nothing was assigned) is the
    // case result, for the responseBody assertions.
    case "EditTodolist":
        // Read every fixture key before the call: the edit closure is
        // non-throwing, and validating up front means a malformed parameter
        // fails the test instead of reaching the wire half-applied.
        let editTodolistName = try rb.optString("name")
        let editTodolistDescription = try rb.optString("description")
        let editTodolistTrack = try rb.optBool("track_todolist")
        let editedTodolist = try await account.todolists.edit(id: pathParams.longParam("id")) { fields in
            if let editTodolistName { fields.name = editTodolistName }
            if let editTodolistDescription { fields.description = editTodolistDescription }
            if let editTodolistTrack { fields.trackTodolist = editTodolistTrack }
        }
        return DispatchResult(resultJSON: try resultJSON(editedTodolist))

    // Raw single PUT, no read-before-write. `name` is required by the schema.
    case "ReplaceTodolist":
        _ = try await account.todolists.replace(
            id: pathParams.longParam("id"),
            req: UpdateTodolistOrGroupRequest(
                description: rb.optString("description"),
                name: rb.stringParam("name"),
                trackTodolist: rb.optBool("track_todolist")))
        return DispatchResult()

    // Synthetic scenario key (not a wire operation): the update composite,
    // one PUT of exactly the fields the fixture sets.
    case "UpdateDocument":
        _ = try await account.documents.update(
            documentId: pathParams.longParam("documentId"),
            req: UpdateDocumentRequest(
                content: rb.optString("content"),
                contentVersion: rb.optString("content_version"),
                title: rb.optString("title")))
        return DispatchResult()

    case "UpdateMessage":
        _ = try await account.messages.update(
            messageId: pathParams.longParam("messageId"),
            req: UpdateMessageRequest(
                categoryId: rb.optIdChange("category_id"),
                content: rb.optString("content"),
                contentVersion: rb.optString("content_version"),
                subject: rb.optString("subject")))
        return DispatchResult()

    // Synthetic scenario key (not a wire operation): exercises the edit
    // closure by assigning each fixture key onto the corresponding
    // DocumentFields member; only assigned fields reach the PUT.
    case "EditDocument":
        // Read every fixture key before the call: the edit closure is
        // non-throwing, and validating up front means a malformed parameter
        // fails the test instead of reaching the wire half-applied.
        let editDocumentTitle = try rb.optString("title")
        let editDocumentContent = try rb.optString("content")
        let editedDocument = try await account.documents.edit(documentId: pathParams.longParam("documentId")) {
            fields in
            if let editDocumentTitle { fields.title = editDocumentTitle }
            if let editDocumentContent { fields.content = editDocumentContent }
        }
        return DispatchResult(resultJSON: try resultJSON(editedDocument))

    // Raw single PUT, no read-before-write: the members the fixture gives go
    // out as given, and an unset one stays off the wire (Basecamp keeps it).
    case "UpdateCloudFile":
        _ = try await account.cloudFiles.updateCloudFile(
            cloudFileId: pathParams.longParam("cloudFileId"),
            req: UpdateCloudFileRequest(
                description: rb.optString("description"),
                service: rb.optString("service") ?? "",
                title: rb.optString("title"),
                url: rb.optString("url") ?? ""))
        return DispatchResult()

    case "UpdateGoogleDocument":
        _ = try await account.googleDocuments.updateGoogleDocument(
            googleDocumentId: pathParams.longParam("googleDocumentId"),
            req: UpdateGoogleDocumentRequest(
                description: rb.optString("description"),
                documentType: GoogleDocumentType(rawValue: rb.optString("document_type") ?? ""),
                title: rb.optString("title"),
                url: rb.optString("url") ?? ""))
        return DispatchResult()

    case "ReplaceDocument":
        _ = try await account.documents.replace(
            documentId: pathParams.longParam("documentId"),
            req: ReplaceDocumentRequest(
                content: rb.optString("content"),
                contentVersion: rb.optString("content_version"),
                title: rb.optString("title")))
        return DispatchResult()

    // Raw single PUT, no read-before-write. Presence-bearing throughout: only
    // the keys the fixture's requestBody carries may reach the wire, because
    // BC3 seeds participant_ids, url and highlighted from the existing
    // recordable whenever the request does not address them. An absent key that
    // became null, [] or false would clear what the server is holding.
    // `starts_at`/`ends_at` are required by the schema.
    // `url`, `highlighted` and `status` are the three #641 members. The write
    // spelling is `url`; `join_url` is read-only and BC3 drops it from a write
    // body without complaining.
    case "CreateScheduleEntry":
        _ = try await account.schedules.createEntry(
            scheduleId: pathParams.longParam("scheduleId"),
            req: CreateScheduleEntryRequest(
                allDay: rb.optBool("all_day"),
                description: rb.optString("description"),
                endsAt: rb.stringParam("ends_at"),
                highlighted: rb.optBool("highlighted"),
                notify: rb.optBool("notify"),
                participantIds: rb.intArray("participant_ids"),
                startsAt: rb.stringParam("starts_at"),
                status: rb.optString("status"),
                summary: rb.stringParam("summary"),
                url: rb.optString("url")))
        return DispatchResult()

    case "ReplaceScheduleEntry":
        _ = try await account.schedules.replaceEntry(
            entryId: pathParams.longParam("entryId"),
            req: ReplaceScheduleEntryRequest(
                allDay: rb.optBool("all_day"),
                description: rb.optString("description"),
                endsAt: rb.stringParam("ends_at"),
                highlighted: rb.optBool("highlighted"),
                notify: rb.optBool("notify"),
                participantIds: rb.intArray("participant_ids"),
                startsAt: rb.stringParam("starts_at"),
                summary: rb.optString("summary"),
                url: rb.optString("url")))
        return DispatchResult()

    // Synthetic scenario key (not a wire operation): the update composite.
    // It reads the entry only to refuse a recurring one, then sends one PUT
    // of exactly the fields the fixture sets.
    case "UpdateScheduleEntry":
        _ = try await account.schedules.updateEntry(
            entryId: pathParams.longParam("entryId"),
            req: UpdateScheduleEntryRequest(
                allDay: rb.optBool("all_day"),
                description: rb.optString("description"),
                endsAt: rb.optString("ends_at"),
                highlighted: rb.optBool("highlighted"),
                notify: rb.optBool("notify"),
                participantIds: rb.intArray("participant_ids"),
                startsAt: rb.optString("starts_at"),
                summary: rb.optString("summary"),
                url: rb.optString("url")))
        return DispatchResult()

    // Synthetic scenario key (not a wire operation): exercises the edit
    // closure by assigning each fixture key onto the corresponding
    // ScheduleEntryFields member. The assignment is what puts a field on the
    // wire — tracking is by setter invocation, so a fixture that assigns
    // exactly the value the GET returned still sends it.
    case "EditScheduleEntry":
        // Read every fixture key before the call: the edit closure is
        // non-throwing, and validating up front means a malformed parameter
        // fails the test instead of reaching the wire half-applied.
        let editEntrySummary = try rb.optString("summary")
        let editEntryStartsAt = try rb.optString("starts_at")
        let editEntryEndsAt = try rb.optString("ends_at")
        let editEntryDescription = try rb.optString("description")
        let editEntryAllDay = try rb.optBool("all_day")
        let editEntryParticipantIds = try rb.intArray("participant_ids")
        let editEntryNotify = try rb.optBool("notify")
        let editEntryURL = try rb.optString("url")
        let editEntryHighlighted = try rb.optBool("highlighted")
        let editedEntry = try await account.schedules.editEntry(entryId: pathParams.longParam("entryId")) {
            fields in
            if let editEntrySummary { fields.summary = editEntrySummary }
            if let editEntryStartsAt { fields.startsAt = editEntryStartsAt }
            if let editEntryEndsAt { fields.endsAt = editEntryEndsAt }
            if let editEntryDescription { fields.description = editEntryDescription }
            if let editEntryAllDay { fields.allDay = editEntryAllDay }
            if let editEntryParticipantIds { fields.participantIds = editEntryParticipantIds }
            if let editEntryNotify { fields.notify = editEntryNotify }
            if let editEntryURL { fields.url = editEntryURL }
            if let editEntryHighlighted { fields.highlighted = editEntryHighlighted }
        }
        return DispatchResult(resultJSON: try resultJSON(editedEntry))

    // The update composite: one PUT of what the fixture addresses. An
    // explicit empty due_on means clear; an absent key leaves it off the wire.
    case "UpdateCard":
        let dueOn: CardsService.DueDate = if let raw = try rb.optString("due_on") {
            raw.isEmpty ? .clear : .on(raw)
        } else {
            .preserve
        }
        _ = try await account.cards.update(
            cardId: pathParams.longParam("cardId"),
            title: rb.optString("title"),
            content: rb.optString("content"),
            dueOn: dueOn,
            assigneeIds: rb.intArray("assignee_ids"),
            notify: rb.optBool("notify") ?? false)
        return DispatchResult()

    // Raw single PUT, no read-before-write.
    case "UpdateCardVerbatim":
        _ = try await account.cards.updateVerbatim(
            cardId: pathParams.longParam("cardId"),
            req: UpdateCardRequest(
                assigneeIds: rb.intArray("assignee_ids"),
                content: rb.optString("content"),
                dueOn: rb.optString("due_on"),
                notify: rb.optBool("notify"),
                title: rb.optString("title")))
        return DispatchResult()

    case "CreateCard":
        _ = try await account.cards.create(
            columnId: pathParams.longParam("columnId"),
            req: CreateCardRequest(
                assigneeIds: rb.intArray("assignee_ids"),
                content: rb.optString("content"),
                dueOn: rb.optString("due_on"),
                notify: rb.optBool("notify"),
                title: rb.stringParam("title")))
        return DispatchResult()

    // Synthetic scenario key (not a wire operation): exercises the edit
    // closure by assigning each fixture key onto the corresponding TodoFields
    // member; only assigned fields reach the PUT.
    case "EditTodo":
        // Read every fixture key before the call: the edit closure is
        // non-throwing, and validating up front means a malformed parameter
        // fails the test instead of reaching the wire half-applied.
        let editContent = try rb.optString("content")
        let editDescription = try rb.optString("description")
        let editAssigneeIds = try rb.intArray("assignee_ids")
        let editSubscriberIds = try rb.intArray("completion_subscriber_ids")
        let editDueOn = try rb.optString("due_on")
        let editStartsOn = try rb.optString("starts_on")
        let editNotify = try rb.optBool("notify")
        let editSchedule = try rb.optRepetitionSchedule("repetition_schedule_attributes")
        let editedTodo = try await account.todos.edit(
            todoId: pathParams.longParam("todoId"), requestOptions: tc.sdkRequestOptions
        ) { fields in
            if let editContent { fields.content = editContent }
            if let editDescription { fields.description = editDescription }
            if let editAssigneeIds { fields.assigneeIds = editAssigneeIds }
            if let editSubscriberIds { fields.completionSubscriberIds = editSubscriberIds }
            if let editDueOn { fields.dueOn = editDueOn }
            if let editStartsOn { fields.startsOn = editStartsOn }
            if let editNotify { fields.notify = editNotify }
            if let editSchedule { fields.repetitionScheduleAttributes = editSchedule }
        }
        return DispatchResult(resultJSON: try resultJSON(editedTodo))

    // Appends each fixture id to the seeded assignee list in place, never
    // assigning it.
    case "EditTodoInPlace":
        let appendedIds = try rb.intArray("assignee_ids") ?? []
        let editedInPlace = try await account.todos.edit(todoId: pathParams.longParam("todoId")) { fields in
            fields.assigneeIds.append(contentsOf: appendedIds)
        }
        return DispatchResult(resultJSON: try resultJSON(editedInPlace))

    case "ReplaceTodo":
        _ = try await account.todos.replace(
            todoId: pathParams.longParam("todoId"),
            req: ReplaceTodoRequest(
                assigneeIds: rb.intArray("assignee_ids"),
                completionSubscriberIds: rb.intArray("completion_subscriber_ids"),
                content: rb.stringParam("content"),
                description: rb.optString("description"),
                dueOn: rb.optString("due_on"),
                notify: rb.optBool("notify"),
                repetitionScheduleAttributes: rb.optRepetitionSchedule("repetition_schedule_attributes"),
                startsOn: rb.optString("starts_on")))
        return DispatchResult()

    case "CreateTodo":
        _ = try await account.todos.create(
            todolistId: pathParams.longParam("todolistId"),
            req: CreateTodoRequest(content: rb.stringParam("content")), requestOptions: tc.sdkRequestOptions)
        return DispatchResult()

    case "ListTodosetTodos":
        _ = try await account.todos.listTodosetTodos(
            bucketId: pathParams.longParam("bucketId"),
            todosetId: pathParams.longParam("todosetId"))
        return DispatchResult()

    case "CreateTodosetTodo":
        _ = try await account.todos.createTodosetTodo(
            bucketId: pathParams.longParam("bucketId"),
            todosetId: pathParams.longParam("todosetId"),
            req: CreateTodosetTodoRequest(content: rb.stringParam("content")))
        return DispatchResult()

    case "CompleteTodo":
        try await account.todos.complete(todoId: pathParams.longParam("todoId"))
        return DispatchResult()

    case "Subscribe":
        _ = try await account.subscriptions.subscribe(recordingId: pathParams.longParam("recordingId"))
        return DispatchResult()

    case "ListMyBookmarks":
        _ = try await account.bookmarks.listMyBookmarks()
        return DispatchResult()

    case "ListMyAssignmentsByProject":
        _ = try await account.myAssignments.listMyAssignmentsByProject()
        return DispatchResult()

    case "ListMyAssigningsByProject":
        _ = try await account.myAssignments.listMyAssigningsByProject()
        return DispatchResult()

    case "ListMyOverdueAssignings":
        _ = try await account.myAssignments.listMyOverdueAssignings()
        return DispatchResult()

    case "ListMyCompletedAssignings":
        _ = try await account.myAssignments.listMyCompletedAssignings()
        return DispatchResult()

    case "ListMyCompletedAssignments":
        _ = try await account.myAssignments.listMyCompletedAssignments()
        return DispatchResult()

    // By-project lists page by an opaque cursor, so there is no first page to pin.
    case "ListMyAssignmentsByProjectPage":
        var page = try await account.myAssignments.listMyAssignmentsByProjectPage(
            continuation: tc.continuation.map { originFilled($0, baseURL: account.baseURL) })
        for _ in 0..<(tc.followNext ?? 0) {
            guard let next = page.next else { break }
            page = try await account.myAssignments.listMyAssignmentsByProjectPage(continuation: String(next))
        }
        return DispatchResult(page: pageMeta(page, account: account))

    case "ListMyDrafts":
        _ = try await account.drafts.listMyDrafts()
        return DispatchResult()

    case "GetMyNote":
        _ = try await account.myNotes.getMyNote()
        return DispatchResult()

    case "PrioritizeAssignment":
        try await account.myAssignments.prioritizeAssignment(
            req: PrioritizeAssignmentRequest(id: rb.longParam("id")))
        return DispatchResult()

    case "DeprioritizeAssignment":
        try await account.myAssignments.deprioritizeAssignment(recordingId: pathParams.longParam("recordingId"))
        return DispatchResult()

    case "ReorderUpNext":
        try await account.myAssignments.reorderUpNext(
            req: ReorderUpNextRequest(
                position: Int32(rb.longParam("position")),
                sourceId: rb.longParam("source_id")))
        return DispatchResult()

    case "GetCalendar":
        _ = try await account.calendars.getCalendar(calendarId: pathParams.longParam("calendarId"))
        return DispatchResult()

    case "UpdateBoost":
        _ = try await account.boosts.update(
            boostId: pathParams.longParam("boostId"),
            req: UpdateBoostRequest(content: rb.stringParam("content")))
        return DispatchResult()

    case "UpdateCalendar":
        let calendar = rb?["calendar"]?.objectValue
        _ = try await account.calendars.updateCalendar(
            calendarId: pathParams.longParam("calendarId"),
            req: UpdateCalendarRequest(calendar: CalendarAttributes(color: calendar.stringParam("color"))))
        return DispatchResult()

    case "UpdateMyNote":
        let note = rb?["note"]?.objectValue
        _ = try await account.myNotes.updateMyNote(
            req: UpdateMyNoteRequest(note: MyNoteAttributes(content: note.stringParam("content"))))
        return DispatchResult()

    case "UpdateProjectClientAccess":
        let create = rb?["create"]?.arrayValue?.compactMap { row -> CreateClientRequest? in
            guard let row = row.objectValue, let email = row["email_address"]?.stringValue else { return nil }
            return CreateClientRequest(
                emailAddress: email,
                companyName: row["company_name"]?.stringValue,
                name: row["name"]?.stringValue,
                title: row["title"]?.stringValue)
        }
        let result = try await account.people.updateProjectClientAccess(
            projectId: pathParams.longParam("projectId"),
            req: UpdateProjectClientAccessRequest(
                create: create,
                grant: rb?["grant"]?.arrayValue?.compactMap { $0.intValue.map(Int.init) },
                revoke: rb?["revoke"]?.arrayValue?.compactMap { $0.intValue.map(Int.init) }))
        return DispatchResult(resultJSON: try resultJSON(result))

    case "EnableProjectClients":
        let result = try await account.people.enableProjectClients(projectId: pathParams.longParam("projectId"))
        return DispatchResult(resultJSON: try resultJSON(result))

    case "DisableProjectClients":
        let result = try await account.people.disableProjectClients(projectId: pathParams.longParam("projectId"))
        return DispatchResult(resultJSON: try resultJSON(result))

    case "GetBookmark":
        _ = try await account.bookmarks.getBookmark(recordingId: pathParams.longParam("recordingId"))
        return DispatchResult()

    case "CreateBookmark":
        _ = try await account.bookmarks.createBookmark(recordingId: pathParams.longParam("recordingId"))
        return DispatchResult()

    case "DeleteBookmark":
        try await account.bookmarks.deleteBookmark(recordingId: pathParams.longParam("recordingId"))
        return DispatchResult()

    case "GetBubbleUp":
        _ = try await account.bubbleUps.getBubbleUp(recordingId: pathParams.longParam("recordingId"))
        return DispatchResult()

    case "CreateBubbleUp":
        try await account.bubbleUps.createBubbleUp(
            recordingId: pathParams.longParam("recordingId"),
            req: CreateBubbleUpRequest(at: rb.optString("at")))
        return DispatchResult()

    // SPEC §24 link siblings: the typed link value is built from the case's
    // `link` string, exactly as a caller wraps one it persisted.
    case "GetBookmarkByLink":
        let status = try await account.bookmarks.getBookmarkByLink(BookmarkLink(tc.linkParam(account)), requestOptions: tc.sdkRequestOptions)
        return DispatchResult(resultJSON: try resultJSON(status))

    case "BookmarkReadableByLink":
        try await account.bookmarks.bookmarkReadableByLink(BookmarkLink(tc.linkParam(account)), requestOptions: tc.sdkRequestOptions)
        return DispatchResult()

    case "DeleteBookmarkByLink":
        try await account.bookmarks.deleteBookmarkByLink(BookmarkLink(tc.linkParam(account)), requestOptions: tc.sdkRequestOptions)
        return DispatchResult()

    case "CreateBubbleUpByLink":
        try await account.bubbleUps.createBubbleUpByLink(
            BubbleUpLink(tc.linkParam(account)), req: CreateBubbleUpRequest(at: rb.optString("at")),
            requestOptions: tc.sdkRequestOptions)
        return DispatchResult()

    case "MarkReadableReadByLink":
        try await account.myNotifications.markReadableReadByLink(UnreadLink(tc.linkParam(account)), requestOptions: tc.sdkRequestOptions)
        return DispatchResult()

    case "UnsubscribeByLink":
        try await account.subscriptions.unsubscribeByLink(SubscriptionLink(tc.linkParam(account)), requestOptions: tc.sdkRequestOptions)
        return DispatchResult()

    case "CompleteTodoByLink":
        try await account.todos.completeByLink(TodoCompletionLink(tc.linkParam(account)), requestOptions: tc.sdkRequestOptions)
        return DispatchResult()

    case "DeleteBubbleUp":
        try await account.bubbleUps.deleteBubbleUp(recordingId: pathParams.longParam("recordingId"))
        return DispatchResult()

    case "SpotlightRecording":
        _ = try await account.recordings.spotlight(recordingId: pathParams.longParam("recordingId"))
        return DispatchResult()

    case "UnspotlightRecording":
        try await account.recordings.unspotlight(recordingId: pathParams.longParam("recordingId"))
        return DispatchResult()

    case "ListFolders":
        _ = try await account.folders.listFolders()
        return DispatchResult()

    case "GetFolder":
        _ = try await account.folders.getFolder(folderId: pathParams.longParam("folderId"))
        return DispatchResult()

    case "CreateFolder":
        _ = try await account.folders.createFolder(
            req: CreateFolderRequest(
                name: try rb.optString("name"),
                projectIds: try rb.intArray("project_ids")))
        return DispatchResult()

    case "UpdateFolder":
        _ = try await account.folders.updateFolder(
            folderId: pathParams.longParam("folderId"),
            req: UpdateFolderRequest(name: try rb.stringParam("name")))
        return DispatchResult()

    case "DeleteFolder":
        try await account.folders.deleteFolder(folderId: pathParams.longParam("folderId"))
        return DispatchResult()

    case "GetTimesheetEntry":
        _ = try await account.timesheets.get(
            entryId: pathParams.longParam(anyOf: ["timesheetEntryId", "entryId"]))
        return DispatchResult()

    case "DestroyTimesheetEntry":
        try await account.timesheets.destroy(
            entryId: pathParams.longParam(anyOf: ["timesheetEntryId", "entryId"]))
        return DispatchResult()

    case "CreateTimesheetEntry":
        _ = try await account.timesheets.create(
            recordingId: pathParams.longParam("recordingId"),
            req: CreateTimesheetEntryRequest(
                date: rb.stringParam("date"),
                description: rb.optString("description"),
                hours: rb.stringParam("hours")))
        return DispatchResult()

    case "UpdateTimesheetEntry":
        _ = try await account.timesheets.update(
            entryId: pathParams.longParam(anyOf: ["entryId", "timesheetEntryId"]),
            req: UpdateTimesheetEntryRequest(
                date: rb.optString("date"),
                description: rb.optString("description"),
                hours: rb.optString("hours")))
        return DispatchResult()

    case "GetProjectTimeline":
        _ = try await account.timeline.projectTimeline(projectId: pathParams.longParam("projectId"))
        return DispatchResult()

    case "GetProgressReport":
        _ = try await account.reports.progress(options: ProgressReportOptions(
            date: tc.queryParams.optString("date"),
            since: tc.queryParams.optString("since"),
            until: tc.queryParams.optString("until")))
        return DispatchResult()

    case "GetPersonProgress":
        _ = try await account.reports.personProgress(personId: pathParams.longParam("personId"))
        return DispatchResult()

    // The window is fixed here rather than read from the case, which predates
    // the requestQueryParam assertion. Both bounds are required, so the call
    // cannot be made without them.
    //
    // Swift is the tier where the pre-#635 contract actually threw: this returns
    // the typed content and BaseService decodes it strictly, so every value in
    // the summary below is read back off a decoded model.
    case "GetUpcomingSchedule":
        let upcoming = try await account.reports.upcoming(
            windowStartsOn: upcomingWindowStart,
            windowEndsOn: upcomingWindowEnd)
        return DispatchResult(resultJSON: summarizeUpcoming(upcoming))

    case "GetProjectTimesheet":
        _ = try await account.timesheets.forProject(projectId: pathParams.longParam("projectId"))
        return DispatchResult()

    case "ListWebhooks":
        _ = try await account.webhooks.list(bucketId: pathParams.longParam("bucketId"))
        return DispatchResult()

    case "CreateWebhook":
        let types = rb?["types"]?.arrayValue?.compactMap(\.stringValue) ?? []
        _ = try await account.webhooks.create(
            bucketId: pathParams.longParam("bucketId"),
            req: CreateWebhookRequest(payloadUrl: rb.stringParam("payload_url"), types: types))
        return DispatchResult()

    case "GetTool":
        _ = try await account.tools.get(toolId: pathParams.longParam("toolId"))
        return DispatchResult()

    case "CreateTool":
        _ = try await account.tools.create(
            bucketId: pathParams.longParam("bucketId"),
            req: CreateToolRequest(title: rb.optString("title"), toolType: rb.stringParam("tool_type")))
        return DispatchResult()

    case "EnableTool":
        try await account.tools.enable(toolId: pathParams.longParam("toolId"))
        return DispatchResult()

    case "GetEverythingMessages":
        _ = try await account.everything.everythingMessages()
        return DispatchResult()

    case "GetEverythingComments":
        _ = try await account.everything.everythingComments()
        return DispatchResult()

    case "GetEverythingCheckins":
        _ = try await account.everything.everythingCheckins()
        return DispatchResult()

    case "GetEverythingForwards":
        _ = try await account.everything.everythingForwards()
        return DispatchResult()

    case "GetEverythingFiles":
        _ = try await account.everything.everythingFiles()
        return DispatchResult()

    case "GetEverythingOverdueTodos":
        _ = try await account.everything.everythingOverdueTodos()
        return DispatchResult()

    case "GetEverythingOverdueCards":
        _ = try await account.everything.everythingOverdueCards()
        return DispatchResult()

    case "GetEverythingOpenTodos":
        _ = try await account.everything.everythingOpenTodos()
        return DispatchResult()

    case "GetEverythingCompletedTodos":
        _ = try await account.everything.everythingCompletedTodos()
        return DispatchResult()

    case "GetEverythingUnassignedTodos":
        _ = try await account.everything.everythingUnassignedTodos()
        return DispatchResult()

    case "GetEverythingNoDueDateTodos":
        _ = try await account.everything.everythingNoDueDateTodos()
        return DispatchResult()

    case "GetEverythingOpenCards":
        _ = try await account.everything.everythingOpenCards()
        return DispatchResult()

    case "GetEverythingCompletedCards":
        _ = try await account.everything.everythingCompletedCards()
        return DispatchResult()

    case "GetEverythingUnassignedCards":
        _ = try await account.everything.everythingUnassignedCards()
        return DispatchResult()

    case "GetEverythingNoDueDateCards":
        _ = try await account.everything.everythingNoDueDateCards()
        return DispatchResult()

    case "GetEverythingNotNowCards":
        _ = try await account.everything.everythingNotNowCards()
        return DispatchResult()

    case "DownloadURL":
        // Construct an absolute URL the SDK will accept. downloadURL rewrites
        // the scheme+host to the configured baseURL, so the synthetic host here
        // is never actually hit — only tc.path matters for mock routing. Same
        // shape as the Go and Kotlin runners.
        _ = try await account.downloadURL("https://storage.3.basecamp.com" + tc.fixturePath)
        return DispatchResult()

    case "UploadsDownload":
        _ = try await account.uploads.download(uploadId: pathParams.longParam("uploadId"))
        return DispatchResult()

    // Presence-bearing, like ReplaceScheduleEntry: optString yields nil for a
    // key the fixture omits, and encodeIfPresent then keeps it off the wire, so
    // an unaddressed description carries forward while an explicit "" clears.
    case "AttachmentsUpload":
        let attachment = try await account.attachments.upload(
            .data(Data(try rb.stringParam("data").utf8)),
            filename: try rb.stringParam("filename"),
            contentType: try rb.optString("contentType"),
            requestOptions: tc.sdkRequestOptions)
        return DispatchResult(resultJSON: try resultJSON(attachment))

    case "UploadDirectUpload":
        try await account.attachments.uploadDirectUpload(
            attachableSgid: try pathParams.stringParam("attachableSgid"),
            data: Data(try rb.stringParam("data").utf8),
            contentType: try rb.stringParam("contentType"),
            requestOptions: tc.sdkRequestOptions)
        return DispatchResult()

    case "CreateDirectUpload":
        let blob: [String: JSON]? = rb?["blob"]?.objectValue
        let created = try await account.attachments.createDirectUpload(
            req: CreateDirectUploadRequest(blob: DirectUploadBlob(
                byteSize: Int(try blob.longParam("byte_size")),
                contentType: try blob.stringParam("content_type"),
                filename: try blob.stringParam("filename"))),
            requestOptions: tc.sdkRequestOptions)
        return DispatchResult(resultJSON: try resultJSON(created))

    case "CreateUpload":
        let upload = try await account.uploads.create(
            vaultId: pathParams.longParam("vaultId"),
            req: CreateUploadRequest(
                attachableSgid: rb.stringParam("attachable_sgid"),
                baseName: rb.optString("base_name"),
                description: rb.optString("description"),
                subscriptions: rb.intArray("subscriptions"),
                visibleToClients: rb.optBool("visible_to_clients")))
        return DispatchResult(resultJSON: try resultJSON(upload))

    case "CreateUploadVersion":
        _ = try await account.uploads.createVersion(
            uploadId: pathParams.longParam("uploadId"),
            req: CreateUploadVersionRequest(
                attachableSgid: rb.stringParam("attachable_sgid"),
                baseName: rb.optString("base_name"),
                description: rb.optString("description"),
                notify: rb.optString("notify"),
                subscriptions: rb.intArray("subscriptions")))
        return DispatchResult()

    case "UpdateUpload":
        _ = try await account.uploads.update(
            uploadId: pathParams.longParam("uploadId"),
            req: UpdateUploadRequest(
                baseName: rb.optString("base_name"),
                description: rb.optString("description")))
        return DispatchResult()

    case "ListUploadVersions":
        let versions = try await account.uploads.listVersions(
            uploadId: pathParams.longParam("uploadId"))
        return DispatchResult(resultJSON: summarizeUploadVersions(versions.items))

    // Pins the `inbox_forwards` collection segment. The shipped path said
    // `forwards`, which bc3 does not route, so the fixture is a wire assertion
    // on the segment rather than on any response shape.
    case "ListForwards":
        let forwards = try await account.forwards.list(inboxId: pathParams.longParam("inboxId"))
        return DispatchResult(totalCount: forwards.meta.totalCount, truncated: forwards.meta.truncated)

    // #588: nine flat spellings bc3 only draws bucket-scoped. Each of the
    // following pins the bucketId segment on the wire — the segment whose
    // absence made every one of them a live 404.
    case "ListChatbots":
        let chatbots = try await account.campfires.listChatbots(
            bucketId: pathParams.longParam("bucketId"),
            campfireId: pathParams.longParam("campfireId"))
        return DispatchResult(totalCount: chatbots.meta.totalCount, truncated: chatbots.meta.truncated)

    case "GetChatbot":
        _ = try await account.campfires.getChatbot(
            bucketId: pathParams.longParam("bucketId"),
            campfireId: pathParams.longParam("campfireId"),
            chatbotId: pathParams.longParam("chatbotId"))
        return DispatchResult()

    case "CreateChatbot":
        _ = try await account.campfires.createChatbot(
            bucketId: pathParams.longParam("bucketId"),
            campfireId: pathParams.longParam("campfireId"),
            req: CreateChatbotRequest(
                commandUrl: try rb.stringParam("command_url"),
                serviceName: try rb.stringParam("service_name")))
        return DispatchResult()

    case "UpdateChatbot":
        _ = try await account.campfires.updateChatbot(
            bucketId: pathParams.longParam("bucketId"),
            campfireId: pathParams.longParam("campfireId"),
            chatbotId: pathParams.longParam("chatbotId"),
            req: UpdateChatbotRequest(
                commandUrl: try rb.stringParam("command_url"),
                serviceName: try rb.stringParam("service_name")))
        return DispatchResult()

    case "DeleteChatbot":
        try await account.campfires.deleteChatbot(
            bucketId: pathParams.longParam("bucketId"),
            campfireId: pathParams.longParam("campfireId"),
            chatbotId: pathParams.longParam("chatbotId"))
        return DispatchResult()

    case "ListClientApprovals":
        let approvals = try await account.clientApprovals.list(
            bucketId: pathParams.longParam("bucketId"))
        return DispatchResult(totalCount: approvals.meta.totalCount, truncated: approvals.meta.truncated)

    case "ListClientCorrespondences":
        let correspondences = try await account.clientCorrespondences.list(
            bucketId: pathParams.longParam("bucketId"))
        return DispatchResult(totalCount: correspondences.meta.totalCount, truncated: correspondences.meta.truncated)

    case "ListClientReplies":
        let replies = try await account.clientReplies.list(
            bucketId: pathParams.longParam("bucketId"),
            recordingId: pathParams.longParam("recordingId"))
        return DispatchResult(totalCount: replies.meta.totalCount, truncated: replies.meta.truncated)

    case "GetClientReply":
        _ = try await account.clientReplies.get(
            bucketId: pathParams.longParam("bucketId"),
            recordingId: pathParams.longParam("recordingId"),
            replyId: pathParams.longParam("replyId"))
        return DispatchResult()

    // The §18 composites from SPEC Appendix F ("Recording Summaries and Mention
    // Helpers"). Both are synthetic scenario keys, not wire operations: each is
    // a multi-call orchestration over generated reads, and what the fixture pins
    // is the request SEQUENCE and the projection, not one endpoint.
    //
    // `eventType` and `recordingType` are optional by contract — a pointer
    // carries one or the other — so they read through `optString`, which still
    // refuses a wrong-typed value. The two ids stay required.
    case "RecordingsSummarize":
        let summary = try await account.recordings.summarize(
            RecordingRef(
                bucketId: pathParams.longParam("bucketId"),
                recordingId: pathParams.longParam("recordingId"),
                eventType: pathParams.optString("eventType"),
                recordingType: pathParams.optString("recordingType")))
        return DispatchResult(resultJSON: try resultJSON(summary))

    case "RecordingsMoveAndWait":
        let filing = try await account.recordings.moveAndWait(
            recordingId: pathParams.longParam("recordingId"),
            req: MoveRecordingRequest(filingDestinationId: rb.longParam("filing_destination_id")))
        return DispatchResult(resultJSON: try resultJSON(filing))

    case "RecordingsCopyAndWait":
        let filing = try await account.recordings.copyAndWait(
            recordingId: pathParams.longParam("recordingId"),
            req: CopyRecordingRequest(filingDestinationId: rb.longParam("filing_destination_id")))
        return DispatchResult(resultJSON: try resultJSON(filing))

    // `mentions` defaults to empty rather than throwing when absent: the
    // composite is defined for a comment with no mentions, and the fixture that
    // exercises it names the key.
    case "CommentsCreateWithMentions":
        let comment = try await account.comments.createWithMentions(
            recordingId: pathParams.longParam("recordingId"),
            content: rb.stringParam("content"),
            mentions: rb.intArray("mentions") ?? [])
        return DispatchResult(resultJSON: try resultJSON(comment))

    // Pins the `todolists/groups` segment: a group repositions through its own
    // collection, not through `/todolists/{id}`. 204-shaped (requestVoid), so
    // there is no result to report.
    case "RepositionTodolistGroup":
        try await account.todolistGroups.reposition(
            groupId: pathParams.longParam("groupId"),
            req: RepositionTodolistGroupRequest(
                parentId: rb.optLong("parent_id"),
                position: Int32(rb.longParam("position"))))
        return DispatchResult()

    case "CreateTodolistGroup":
        _ = try await account.todolistGroups.create(
            todolistId: pathParams.longParam("todolistId"),
            req: CreateTodolistGroupRequest(
                color: rb.optString("color"),
                name: rb.stringParam("name")))
        return DispatchResult()

    case "UpdateTodolistGroup":
        _ = try await account.todolistGroups.update(
            bucketId: pathParams.longParam("bucketId"),
            todolistId: pathParams.longParam("todolistId"),
            groupId: pathParams.longParam("groupId"),
            req: UpdateTodolistGroupRequest(
                color: rb.stringParam("color"),
                name: rb.optString("name")))
        return DispatchResult()

    case "CreateTodolist":
        _ = try await account.todolists.create(
            todosetId: pathParams.longParam("todosetId"),
            req: CreateTodolistRequest(
                description: rb.optString("description"),
                name: rb.stringParam("name"),
                trackTodolist: rb.optBool("track_todolist")))
        return DispatchResult()

    case "RepositionTodolist":
        try await account.todolists.reposition(
            todolistId: pathParams.longParam("todolistId"),
            req: RepositionTodolistRequest(
                parentId: rb.optLong("parent_id"),
                position: Int32(rb.longParam("position")),
                showCompleted: rb.optBool("show_completed")))
        return DispatchResult()

    case "UncompleteTodo":
        try await account.todos.uncomplete(todoId: pathParams.longParam("todoId"))
        return DispatchResult()

    case "RepositionTodo":
        try await account.todos.reposition(
            todoId: pathParams.longParam("todoId"),
            req: RepositionTodoRequest(
                parentId: rb.optLong("parent_id"),
                position: Int32(rb.longParam("position"))))
        return DispatchResult()

    case "TrashRecording":
        try await account.recordings.trash(recordingId: pathParams.longParam("recordingId"))
        return DispatchResult()

    case "ArchiveRecording":
        try await account.recordings.archive(recordingId: pathParams.longParam("recordingId"))
        return DispatchResult()

    case "MarkAsRead":
        guard let readables = rb?["readables"]?.arrayValue?.compactMap(\.stringValue) else {
            throw RunnerError.badParameter("missing array parameter \"readables\"")
        }
        try await account.myNotifications.markAsRead(req: MarkAsReadRequest(readables: readables))
        return DispatchResult()

    case "UngroupTodolistGroup":
        let parentId = tc.queryParams?["parent_id"] == nil ? nil : try tc.queryParams.longParam("parent_id")
        try await account.todolistGroups.ungroupTodolistGroup(
            todolistId: pathParams.longParam("todolistId"),
            groupId: pathParams.longParam("groupId"),
            options: parentId.map { UngroupTodolistGroupTodolistGroupOptions(parentId: $0) })
        return DispatchResult()

    case "AssignCard":
        _ = try await account.cards.assign(
            cardId: pathParams.longParam("cardId"),
            req: AssignCardRequest(assigneeId: try rb.stringParam("assignee_id")))
        return DispatchResult()

    case "GetMyNotificationSettings":
        _ = try await account.myNotifications.myNotificationSettings()
        return DispatchResult()

    case "UpdateMyNotificationSettings":
        _ = try await account.myNotifications.updateMyNotificationSettings(
            req: UpdateMyNotificationSettingsRequest(sortPingsFirst: try rb.optBool("sort_pings_first") ?? true))
        return DispatchResult()

    case "EnableMyNotifications":
        _ = try await account.myNotifications.enableMyNotifications()
        return DispatchResult()

    case "DisableMyNotifications":
        _ = try await account.myNotifications.disableMyNotifications()
        return DispatchResult()

    case "SnoozeMyNotifications":
        _ = try await account.myNotifications.snoozeMyNotifications(
            req: SnoozeMyNotificationsRequest(duration: Int32(try rb.longParam("duration"))))
        return DispatchResult()

    case "GetNavigationPings":
        _ = try await account.internal.navigationPings()
        return DispatchResult()

    case "GetNavigationAssignments":
        _ = try await account.internal.navigationAssignments()
        return DispatchResult()

    case "CreateDevice":
        _ = try await account.internal.createDevice(req: CreateDeviceRequest(
            name: try rb.stringParam("name"),
            platform: DevicePlatform(rawValue: try rb.stringParam("platform")),
            token: try rb.stringParam("token"),
            uuid: try rb.stringParam("uuid")))
        return DispatchResult()

    case "GetDevice":
        _ = try await account.internal.device(deviceId: pathParams.longParam("deviceId"))
        return DispatchResult()

    case "UpdateDevice":
        try await account.internal.updateDevice(
            deviceId: pathParams.longParam("deviceId"),
            req: UpdateDeviceRequest(token: try rb.stringParam("token")))
        return DispatchResult()

    case "DeleteDevice":
        try await account.internal.deleteDevice(deviceId: pathParams.longParam("deviceId"))
        return DispatchResult()

    case "CreateReply":
        try await account.internal.createReply(
            recordingId: pathParams.longParam("recordingId"),
            req: CreateReplyRequest(content: try rb.stringParam("content")))
        return DispatchResult()

    case "ListProjectsDirectory":
        _ = try await account.projects.listProjectsDirectory()
        return DispatchResult()

    case "GetHome":
        _ = try await account.projects.home()
        return DispatchResult()

    case "GetMatchingPingGroups":
        let groups = try await account.pings.matchingPingGroups(personIds: [1049715915, 1049715916])
        return DispatchResult(resultJSON: try resultJSON(groups))

    case "ListProjectAutocompletables":
        _ = try await account.people.listProjectAutocompletables(
            projectId: pathParams.longParam("projectId"),
            options: ListProjectAutocompletablesPeopleOptions(
                peopleScope: "team_users", includeGroups: true, excludeAgents: true, mentionable: true))
        return DispatchResult()

    case "ListPingAutocompletables":
        _ = try await account.pings.listPingAutocompletables()
        return DispatchResult()

    // The merged composites (SPEC §18 "Merged Upcoming Schedule") read their
    // window from the case's queryParams: the refusal case's bad window start
    // is the behaviour under test. A `time_zone` there is the method's
    // `timeZone` argument, which the composite sends on its read.
    case "ReportsUpcomingMerged":
        let merged = try await account.reports.upcomingMerged(
            windowStartsOn: tc.queryParams.stringParam("window_starts_on"),
            windowEndsOn: tc.queryParams.stringParam("window_ends_on"),
            timeZone: tc.queryParams.optString("time_zone"))
        return DispatchResult(resultJSON: summarizeMergedUpcoming(merged))

    case "ReportsMyUpcomingScheduleMerged":
        let merged = try await account.reports.myUpcomingScheduleMerged(
            windowStartsOn: tc.queryParams.stringParam("window_starts_on"),
            windowEndsOn: tc.queryParams.stringParam("window_ends_on"),
            timeZone: tc.queryParams.optString("time_zone"))
        return DispatchResult(resultJSON: summarizeMergedUpcoming(merged))

    // Same fixed window as GetUpcomingSchedule, for the same reason.
    case "GetMyUpcomingSchedule":
        _ = try await account.reports.myUpcomingSchedule(
            windowStartsOn: upcomingWindowStart,
            windowEndsOn: upcomingWindowEnd)
        return DispatchResult()

    default:
        throw RunnerError.unknownOperation(tc.operation)
    }
}
