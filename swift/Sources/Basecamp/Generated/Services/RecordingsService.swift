// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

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


public final class RecordingsService: BaseService, @unchecked Sendable {
    public func archive(recordingId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Recordings", operation: "ArchiveRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "PUT",
            path: "/recordings/\(recordingId)/status/archived.json",
            retryConfig: Metadata.retryConfig(for: "ArchiveRecording"),
            requestOptions: requestOptions
        )
    }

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

    public func getFiling(filingId: Int, requestOptions: RequestOptions = .init()) async throws -> Filing {
        return try await request(
            OperationInfo(service: "Recordings", operation: "GetFiling", resourceType: "filing", isMutation: false, resourceId: filingId),
            method: "GET",
            path: "/filings/\(filingId)",
            retryConfig: Metadata.retryConfig(for: "GetFiling"),
            requestOptions: requestOptions
        )
    }

    public func get(recordingId: Int, requestOptions: RequestOptions = .init()) async throws -> Recording {
        return try await request(
            OperationInfo(service: "Recordings", operation: "GetRecording", resourceType: "recording", isMutation: false, resourceId: recordingId),
            method: "GET",
            path: "/recordings/\(recordingId)",
            retryConfig: Metadata.retryConfig(for: "GetRecording"),
            requestOptions: requestOptions
        )
    }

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

    public func spotlight(recordingId: Int, requestOptions: RequestOptions = .init()) async throws -> Recording {
        return try await request(
            OperationInfo(service: "Recordings", operation: "SpotlightRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/spotlight.json",
            retryConfig: Metadata.retryConfig(for: "SpotlightRecording"),
            requestOptions: requestOptions
        )
    }

    public func trash(recordingId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Recordings", operation: "TrashRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "PUT",
            path: "/recordings/\(recordingId)/status/trashed.json",
            retryConfig: Metadata.retryConfig(for: "TrashRecording"),
            requestOptions: requestOptions
        )
    }

    public func unarchive(recordingId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Recordings", operation: "UnarchiveRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "PUT",
            path: "/recordings/\(recordingId)/status/active.json",
            retryConfig: Metadata.retryConfig(for: "UnarchiveRecording"),
            requestOptions: requestOptions
        )
    }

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
