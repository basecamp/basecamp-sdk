// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedFilingStatus
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct ListRecordingOptions: Sendable {
    public var bucket: String?
    /// active|archived|trashed
    public var status: String?
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        bucket: String? = nil,
        status: String? = nil,
        sort: String? = nil,
        direction: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.bucket = bucket
        self.status = status
        self.sort = sort
        self.direction = direction
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageRecordingOptions: Sendable {
    public var bucket: String?
    /// active|archived|trashed
    public var status: String?
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(
        bucket: String? = nil,
        status: String? = nil,
        sort: String? = nil,
        direction: String? = nil,
        page: Int? = nil
    ) {
        self.bucket = bucket
        self.status = status
        self.sort = sort
        self.direction = direction
        self.page = page
    }
}


/// The `RecordingsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any RecordingsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.recordings` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol RecordingsServiceProtocol: Sendable {
    func archive(recordingId: Int, requestOptions: RequestOptions) async throws
    func copy(recordingId: Int, req: CopyRecordingRequest, requestOptions: RequestOptions) async throws -> Filing
    func getFiling(filingId: Int, requestOptions: RequestOptions) async throws -> Filing
    func get(recordingId: Int, requestOptions: RequestOptions) async throws -> Recording
    func listBacklinks(recordingId: Int, requestOptions: RequestOptions) async throws -> [Recording]
    func list(type: String, options: ListRecordingOptions?, requestOptions: RequestOptions) async throws -> ListResult<Recording>
    func listPage(type: String?, options: ListPageRecordingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording>
    func move(recordingId: Int, req: MoveRecordingRequest, requestOptions: RequestOptions) async throws -> Filing
    func moveToVault(recordingId: Int, req: MoveRecordingToVaultRequest, requestOptions: RequestOptions) async throws
    func spotlight(recordingId: Int, requestOptions: RequestOptions) async throws -> Recording
    func trash(recordingId: Int, requestOptions: RequestOptions) async throws
    func unarchive(recordingId: Int, requestOptions: RequestOptions) async throws
    func unspotlight(recordingId: Int, requestOptions: RequestOptions) async throws
}

extension RecordingsServiceProtocol {
    @_alwaysEmitIntoClient public func archive(recordingId: Int) async throws {
        try await archive(recordingId: recordingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func copy(recordingId: Int, req: CopyRecordingRequest) async throws -> Filing {
        return try await copy(recordingId: recordingId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getFiling(filingId: Int) async throws -> Filing {
        return try await getFiling(filingId: filingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(recordingId: Int) async throws -> Recording {
        return try await get(recordingId: recordingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listBacklinks(recordingId: Int) async throws -> [Recording] {
        return try await listBacklinks(recordingId: recordingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(type: String) async throws -> ListResult<Recording> {
        return try await list(type: type, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(type: String, options: ListRecordingOptions?) async throws -> ListResult<Recording> {
        return try await list(type: type, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(type: String, requestOptions: RequestOptions) async throws -> ListResult<Recording> {
        return try await list(type: type, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage() async throws -> Page<Recording> {
        return try await listPage(type: nil, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(type: String?) async throws -> Page<Recording> {
        return try await listPage(type: type, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageRecordingOptions?) async throws -> Page<Recording> {
        return try await listPage(type: nil, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(type: String?, options: ListPageRecordingOptions?) async throws -> Page<Recording> {
        return try await listPage(type: type, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(continuation: String?) async throws -> Page<Recording> {
        return try await listPage(type: nil, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(type: String?, continuation: String?) async throws -> Page<Recording> {
        return try await listPage(type: type, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageRecordingOptions?, continuation: String?) async throws -> Page<Recording> {
        return try await listPage(type: nil, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(type: String?, options: ListPageRecordingOptions?, continuation: String?) async throws -> Page<Recording> {
        return try await listPage(type: type, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await listPage(type: nil, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(type: String?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await listPage(type: type, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageRecordingOptions?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await listPage(type: nil, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(type: String?, options: ListPageRecordingOptions?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await listPage(type: type, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await listPage(type: nil, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(type: String?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await listPage(type: type, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageRecordingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await listPage(type: nil, options: options, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func move(recordingId: Int, req: MoveRecordingRequest) async throws -> Filing {
        return try await move(recordingId: recordingId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func moveToVault(recordingId: Int, req: MoveRecordingToVaultRequest) async throws {
        try await moveToVault(recordingId: recordingId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func spotlight(recordingId: Int) async throws -> Recording {
        return try await spotlight(recordingId: recordingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func trash(recordingId: Int) async throws {
        try await trash(recordingId: recordingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func unarchive(recordingId: Int) async throws {
        try await unarchive(recordingId: recordingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func unspotlight(recordingId: Int) async throws {
        try await unspotlight(recordingId: recordingId, requestOptions: .init())
    }
}

extension RecordingsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func archive(recordingId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "RecordingsService", method: "archive", requirement: "archive(recordingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func copy(recordingId: Int, req: CopyRecordingRequest, requestOptions: RequestOptions) async throws -> Filing {
        throw NotFakedError(service: "RecordingsService", method: "copy", requirement: "copy(recordingId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getFiling(filingId: Int, requestOptions: RequestOptions) async throws -> Filing {
        throw NotFakedError(service: "RecordingsService", method: "getFiling", requirement: "getFiling(filingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(recordingId: Int, requestOptions: RequestOptions) async throws -> Recording {
        throw NotFakedError(service: "RecordingsService", method: "get", requirement: "get(recordingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listBacklinks(recordingId: Int, requestOptions: RequestOptions) async throws -> [Recording] {
        throw NotFakedError(service: "RecordingsService", method: "listBacklinks", requirement: "listBacklinks(recordingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(type: String, options: ListRecordingOptions?, requestOptions: RequestOptions) async throws -> ListResult<Recording> {
        throw NotFakedError(service: "RecordingsService", method: "list", requirement: "list(type:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(type: String?, options: ListPageRecordingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        throw NotFakedError(service: "RecordingsService", method: "listPage", requirement: "listPage(type:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func move(recordingId: Int, req: MoveRecordingRequest, requestOptions: RequestOptions) async throws -> Filing {
        throw NotFakedError(service: "RecordingsService", method: "move", requirement: "move(recordingId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func moveToVault(recordingId: Int, req: MoveRecordingToVaultRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "RecordingsService", method: "moveToVault", requirement: "moveToVault(recordingId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func spotlight(recordingId: Int, requestOptions: RequestOptions) async throws -> Recording {
        throw NotFakedError(service: "RecordingsService", method: "spotlight", requirement: "spotlight(recordingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func trash(recordingId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "RecordingsService", method: "trash", requirement: "trash(recordingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func unarchive(recordingId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "RecordingsService", method: "unarchive", requirement: "unarchive(recordingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func unspotlight(recordingId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "RecordingsService", method: "unspotlight", requirement: "unspotlight(recordingId:requestOptions:)")
    }
}

public final class RecordingsService: BaseService, @unchecked Sendable {
    /// Archive a recording; bc3 answers 403 for types it never lets be archived, timesheet entries among them
    public func archive(recordingId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Recordings", operation: "ArchiveRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "PUT",
            path: "/recordings/\(recordingId)/status/archived.json",
            retryConfig: Metadata.retryConfig(for: "ArchiveRecording"),
            requestOptions: requestOptions
        )
    }

    /// Start copying a recording into another project; poll GetFiling for the result.
    public func copy(recordingId: Int, req: CopyRecordingRequest, requestOptions: RequestOptions = .init()) async throws -> Filing {
        return try await request(
            OperationInfo(service: "Recordings", operation: "CopyRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/copies.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CopyRecording"),
            requestOptions: requestOptions
        )
    }

    /// Get the state of a move or copy started by MoveRecording or CopyRecording.
    public func getFiling(filingId: Int, requestOptions: RequestOptions = .init()) async throws -> Filing {
        return try await request(
            OperationInfo(service: "Recordings", operation: "GetFiling", resourceType: "filing", isMutation: false, resourceId: filingId),
            method: "GET",
            path: "/filings/\(filingId).json",
            retryConfig: Metadata.retryConfig(for: "GetFiling"),
            requestOptions: requestOptions
        )
    }

    /// Get any recording by its id, without knowing its type.
    public func get(recordingId: Int, requestOptions: RequestOptions = .init()) async throws -> Recording {
        return try await request(
            OperationInfo(service: "Recordings", operation: "GetRecording", resourceType: "recording", isMutation: false, resourceId: recordingId),
            method: "GET",
            path: "/recordings/\(recordingId).json",
            retryConfig: Metadata.retryConfig(for: "GetRecording"),
            requestOptions: requestOptions
        )
    }

    /// List the recordings that link to a recording, newest first, up to 20.
    public func listBacklinks(recordingId: Int, requestOptions: RequestOptions = .init()) async throws -> [Recording] {
        return try await request(
            OperationInfo(service: "Recordings", operation: "ListBacklinks", resourceType: "backlink", isMutation: false, resourceId: recordingId),
            method: "GET",
            path: "/recordings/\(recordingId)/backlinks.json",
            retryConfig: Metadata.retryConfig(for: "ListBacklinks"),
            requestOptions: requestOptions
        )
    }

    /// List recordings of a given type across projects
    public func list(type: String, options: ListRecordingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Recording> {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "type", value: type))
        if let bucket = options?.bucket {
            queryItems.append(URLQueryItem(name: "bucket", value: bucket))
        }
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Recordings", operation: "ListRecordings", resourceType: "recording", isMutation: false),
            path: "/projects/recordings.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListRecordings"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    /// `type` may be nil when a continuation is given: it carries the
    /// query. Nil with no continuation throws a usage error before any request.
    public func listPage(type: String? = nil, options: ListPageRecordingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Recording> {
        var queryItems: [URLQueryItem] = []
        if let type {
            queryItems.append(URLQueryItem(name: "type", value: type))
        } else if continuation?.isEmpty ?? true {
            throw BasecampError.usage(message: "type is required unless a continuation is given", hint: nil)
        }
        if let bucket = options?.bucket {
            queryItems.append(URLQueryItem(name: "bucket", value: bucket))
        }
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Recordings", operation: "ListRecordings", resourceType: "recording", isMutation: false),
            path: "/projects/recordings.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListRecordings"),
            requestOptions: requestOptions
        )
    }

    /// Start moving a recording into another project; poll GetFiling for the result.
    public func move(recordingId: Int, req: MoveRecordingRequest, requestOptions: RequestOptions = .init()) async throws -> Filing {
        return try await request(
            OperationInfo(service: "Recordings", operation: "MoveRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/moves.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "MoveRecording"),
            requestOptions: requestOptions
        )
    }

    /// Move a document, upload or vault into another vault in its project, or reorder it in its own vault.
    public func moveToVault(recordingId: Int, req: MoveRecordingToVaultRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Recordings", operation: "MoveRecordingToVault", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/filing.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "MoveRecordingToVault"),
            requestOptions: requestOptions
        )
    }

    /// Put a recording's card in the spotlight area on its project or template home page.
    public func spotlight(recordingId: Int, requestOptions: RequestOptions = .init()) async throws -> Recording {
        return try await request(
            OperationInfo(service: "Recordings", operation: "SpotlightRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/spotlight.json",
            retryConfig: Metadata.retryConfig(for: "SpotlightRecording"),
            requestOptions: requestOptions
        )
    }

    /// Trash a recording; bc3 answers 403 for types it never lets be trashed, timesheet entries among them (DestroyTimesheetEntry removes those, permanently)
    public func trash(recordingId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Recordings", operation: "TrashRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "PUT",
            path: "/recordings/\(recordingId)/status/trashed.json",
            retryConfig: Metadata.retryConfig(for: "TrashRecording"),
            requestOptions: requestOptions
        )
    }

    /// Unarchive a recording (restore to active status)
    public func unarchive(recordingId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Recordings", operation: "UnarchiveRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "PUT",
            path: "/recordings/\(recordingId)/status/active.json",
            retryConfig: Metadata.retryConfig(for: "UnarchiveRecording"),
            requestOptions: requestOptions
        )
    }

    /// Remove a recording from the spotlight area.
    public func unspotlight(recordingId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Recordings", operation: "UnspotlightRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "DELETE",
            path: "/recordings/\(recordingId)/spotlight.json",
            retryConfig: Metadata.retryConfig(for: "UnspotlightRecording"),
            requestOptions: requestOptions
        )
    }
}

extension RecordingsService: RecordingsServiceProtocol {}
