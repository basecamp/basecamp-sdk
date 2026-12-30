// Hand-written update / edit surface for SchedulesService.
import Foundation
import BasecampSDKCore

/// Request parameters for ``SchedulesService/updateEntry(entryId:req:)``.
///
/// Every field is optional, and `nil` means "not addressed": it stays off the
/// PUT, and Basecamp keeps what a PUT leaves out.
///
/// An explicitly-passed empty value is an address, not an absence:
/// `description: ""` clears the description, `participantIds: []` removes
/// every participant, `url: ""` drops the join link and `highlighted: false`
/// stops highlighting. Swift's synthesized `Codable` encodes optionals with
/// `encodeIfPresent`, so `nil` is omitted while `[]`, `""` and `false` are all
/// non-`nil` and reach the body.
public struct UpdateScheduleEntryRequest: Codable, Sendable {
    /// All-day flag.
    public var allDay: Bool?
    /// Rich text description (HTML). `""` clears.
    public var description: String?
    /// End of the entry, in the API's own spelling — a bare date
    /// (`"2026-06-05"`) for an all-day entry, a timestamp otherwise.
    public var endsAt: String?
    /// Highlight flag. `false` stops highlighting.
    public var highlighted: Bool?
    /// Send directive, not entry state — asks BC3 to recompute a drafted
    /// entry's subscriber list. Sent only when `true`: BC3 acts on the key's
    /// presence, not its value, so `false` is the same as `nil`.
    public var notify: Bool?
    /// Complete list of participant person IDs. `[]` removes everyone.
    public var participantIds: [Int]?
    /// Start of the entry, same spelling rule as ``endsAt``.
    public var startsAt: String?
    /// One-line summary.
    public var summary: String?
    /// Join link (video call and the like). `""` drops the link. Note the
    /// response spells this `join_url`; the request spells it `url`.
    public var url: String?

    public init(
        allDay: Bool? = nil,
        description: String? = nil,
        endsAt: String? = nil,
        highlighted: Bool? = nil,
        notify: Bool? = nil,
        participantIds: [Int]? = nil,
        startsAt: String? = nil,
        summary: String? = nil,
        url: String? = nil
    ) {
        self.allDay = allDay
        self.description = description
        self.endsAt = endsAt
        self.highlighted = highlighted
        self.notify = notify
        self.participantIds = participantIds
        self.startsAt = startsAt
        self.summary = summary
        self.url = url
    }
}

/// A schedule entry's writable state as read, handed to the
/// ``SchedulesService/editEntry(entryId:_:)`` closure.
///
/// Every field is seeded from the read so the closure can read it, but only
/// the fields the closure **assigns** are sent; Basecamp keeps the rest.
/// Tracking is by setter invocation, not by comparing against the read:
/// `fields.url = fields.url` is a write, and this type sends it. Property
/// observers do not run during initialization, so seeding leaves every field
/// unassigned.
public struct ScheduleEntryFields: Sendable {
    /// One-line summary.
    public var summary: String { didSet { assigned.insert(.summary) } }
    /// Start of the entry, in the API's own spelling — a bare date
    /// (`"2026-06-05"`) when ``allDay`` is set, a timestamp otherwise. Carried
    /// verbatim: reformatting it would rewrite an all-day entry's bounds.
    public var startsAt: String { didSet { assigned.insert(.startsAt) } }
    /// End of the entry, same spelling rule as ``startsAt``.
    public var endsAt: String { didSet { assigned.insert(.endsAt) } }
    /// Rich text description (HTML). Set `""` to clear.
    public var description: String { didSet { assigned.insert(.description) } }
    /// All-day flag. Flipping it means restating ``startsAt``/``endsAt`` in the
    /// matching spelling — a bare date for all-day, a timestamp otherwise.
    public var allDay: Bool { didSet { assigned.insert(.allDay) } }

    /// Complete list of participant person IDs, seeded from the read's
    /// `participants`. Assign to send (`[]` removes everyone).
    public var participantIds: [Int] { didSet { addressedParticipantIds = true } }
    /// Join link, seeded from the read's `join_url` — NOT its `url`, which is
    /// the entry's own Basecamp API URL. Assign to send (`""` drops the link).
    public var url: String { didSet { addressedURL = true } }
    /// Highlight flag, seeded from the read. Assign to send (`false` stops
    /// highlighting).
    public var highlighted: Bool { didSet { addressedHighlighted = true } }
    /// Send directive, not entry state: never seeded from the entry, and sent
    /// only when `true` and beside a stored field the closure assigned; a
    /// closure that assigns only `notify` sends no PUT. Asks BC3 to recompute
    /// a drafted entry's subscriber list. BC3 acts on the key's presence, not
    /// its value, so `false` is never sent.
    public var notify: Bool { didSet { addressedNotify = true } }

    /// Whether the closure assigned each of the four fields above. `private(set)`
    /// so only their observers can raise one.
    public private(set) var addressedParticipantIds = false
    public private(set) var addressedURL = false
    public private(set) var addressedHighlighted = false
    public private(set) var addressedNotify = false

    /// The other fields the closure assigned.
    enum Field: Sendable { case summary, startsAt, endsAt, description, allDay }
    private(set) var assigned: Set<Field> = []

    /// Seeds the writable state from a read entry.
    init(from entry: ScheduleEntry) {
        summary = entry.summary
        // The bounds' wire strings go back as read.
        startsAt = entry.startsAt.wireValue
        endsAt = entry.endsAt.wireValue
        description = entry.description ?? ""
        allDay = entry.allDay
        participantIds = (entry.participants ?? []).map { $0.id.value }
        url = entry.joinUrl ?? ""
        highlighted = entry.highlighted ?? false
        notify = false
    }

    /// Whether the closure assigned no stored field. `notify` is a directive,
    /// not a field, so it alone doesn't make a PUT.
    var assignedNothing: Bool {
        assigned.isEmpty && !addressedParticipantIds && !addressedURL && !addressedHighlighted
    }

    /// The PUT body: each assigned field, and nothing else.
    var partialBody: PartialReplaceScheduleEntryRequest {
        PartialReplaceScheduleEntryRequest(
            allDay: assigned.contains(.allDay) ? allDay : nil,
            description: assigned.contains(.description) ? description : nil,
            endsAt: assigned.contains(.endsAt) ? endsAt : nil,
            highlighted: addressedHighlighted ? highlighted : nil,
            notify: notify ? true : nil,
            participantIds: addressedParticipantIds ? participantIds : nil,
            startsAt: assigned.contains(.startsAt) ? startsAt : nil,
            summary: assigned.contains(.summary) ? summary : nil,
            url: addressedURL ? url : nil)
    }
}

// `updateEntry` and `editEntry`, composed from the generated `getEntry` and the
// internal `replaceEntryPartial` — hooks observe the wire operations
// (`ReplaceScheduleEntry`, and `GetScheduleEntry` first for `editEntry`), not a
// synthetic composite.
//
// Basecamp keeps every field a PUT leaves out (basecamp/bc3#15113), so both
// send only what the caller set. Use `replaceEntry` to write the whole
// writable state; it sends an unset summary, description and all-day flag
// cleared.
//
// Recurring entries are out of reach here: `ensure_non_recurring_event`
// 302-redirects both `show` and `update` for a recurring entry. No SDK follows
// a write's redirect (SPEC §13 "Redirect Handling"), so a PUT to a recurring
// entry would fail as an unexplained `api_error` with status 302. Both
// composites therefore read the entry first and refuse a recurring one before
// any PUT: the GET follows that same-origin redirect with its credential, so
// what it reads for a recurring entry is the occurrence it lands on. Use
// `getEntryOccurrence` to read a single occurrence.
extension SchedulesService {
    /// Sets the given fields on a schedule entry in one PUT. A `nil` field is
    /// left off the PUT, so Basecamp keeps it; an explicitly-passed `""`, `[]`
    /// or `false` clears it. A request with nothing set is sent as an empty
    /// body.
    ///
    /// It reads the entry first only to refuse a recurring one (or a read that
    /// answers for another entry) before any PUT; nothing from the read is
    /// written. Non-recurring entries only — see the extension docs.
    public func updateEntry(
        entryId: Int, req: UpdateScheduleEntryRequest, requestOptions: RequestOptions = .init()
    ) async throws -> ScheduleEntry {
        _ = try await readEntryToWrite(entryId: entryId, composite: "updateEntry", requestOptions: requestOptions)
        return try await replaceEntryPartial(
            entryId: entryId,
            req: PartialReplaceScheduleEntryRequest(
                allDay: req.allDay,
                description: req.description,
                endsAt: req.endsAt,
                highlighted: req.highlighted,
                notify: req.notify == true ? true : nil,
                participantIds: req.participantIds,
                startsAt: req.startsAt,
                summary: req.summary,
                url: req.url),
            requestOptions: requestOptions)
    }

    /// GETs the entry, hands the closure its writable state
    /// (``ScheduleEntryFields``), and PUTs only the fields the closure
    /// assigned. Assigning exactly the value the GET returned still counts,
    /// because intent is not recoverable from the value; a field it never
    /// assigns is left off, so Basecamp keeps it.
    ///
    /// A closure that assigns nothing sends no PUT, and `editEntry` returns the
    /// entry it read. If the closure throws, nothing is written. A read of a
    /// recurring entry, or one answering for another entry, is refused before
    /// the closure runs.
    ///
    /// ```swift
    /// try await account.schedules.editEntry(entryId: 123) {
    ///     $0.summary = "🚨 " + $0.summary
    ///     $0.description = ""          // clears the description
    ///     $0.url = $0.url              // a write, even though nothing changed
    /// }
    /// ```
    ///
    /// The closure runs on the caller's actor: `isolation` defaults to
    /// `#isolation`, so a `@MainActor` caller's closure runs on the main actor
    /// and may touch its state, in Swift 5 and Swift 6 language modes alike.
    public func editEntry(
        entryId: Int, requestOptions: RequestOptions = .init(),
        isolation: isolated (any Actor)? = #isolation,
        _ mutate: (inout ScheduleEntryFields) throws -> Void
    ) async throws -> ScheduleEntry {
        let entry = try await readEntryToWrite(entryId: entryId, composite: "editEntry", requestOptions: requestOptions)
        var fields = ScheduleEntryFields(from: entry)
        try mutate(&fields)
        if fields.assignedNothing { return entry }
        return try await replaceEntryPartial(entryId: entryId, req: fields.partialBody, requestOptions: requestOptions)
    }

    /// The read both composites make before writing (SPEC §18 rule 7: it
    /// revalidates), refusing what they must not write.
    private func readEntryToWrite(
        entryId: Int, composite: String, requestOptions: RequestOptions
    ) async throws -> ScheduleEntry {
        let entry = try await getEntry(entryId: entryId, requestOptions: try requestOptions.forMergeRead())
        // A recurring entry's GET follows bc3's same-origin redirect to an
        // occurrence. Its fields are not this entry's, and its PUT would 302,
        // so stop here, before a closure runs or a PUT is sent. Recurrence
        // first: the occurrence renders its own id, so a recurring entry's read
        // fails both checks and is named for what it is.
        guard entry.recurrenceSchedule == nil else {
            throw BasecampError.usage(
                message: "Schedule entry \(entryId) recurs; \(composite) serves non-recurring entries only.",
                hint: "Read one occurrence with getEntryOccurrence(entryId:date:), and change it with replaceEntryOccurrence(entryId:date:req:).")
        }
        // A read answering for another id was not addressed by this call.
        guard entry.id == entryId else {
            throw BasecampError.usage(
                message: "The read of schedule entry \(entryId) answered for entry \(entry.id); "
                    + "\(composite) writes only the entry it read.",
                hint: "Use replaceEntry(entryId:req:) to write the entry deliberately.")
        }
        return entry
    }
}
