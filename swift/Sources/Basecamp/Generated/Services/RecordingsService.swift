// @generated from OpenAPI spec — do not edit directly
import Foundation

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


/// The `RecordingsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any RecordingsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.recordings` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol RecordingsServiceProtocol: Sendable {
    func archive(recordingId: Int) async throws
    func copy(recordingId: Int, req: CopyRecordingRequest) async throws -> Filing
    func getFiling(filingId: Int) async throws -> Filing
    func get(recordingId: Int) async throws -> Recording
    func list(type: String, options: ListRecordingOptions?) async throws -> ListResult<Recording>
    func move(recordingId: Int, req: MoveRecordingRequest) async throws -> Filing
    func moveToVault(recordingId: Int, req: MoveRecordingToVaultRequest) async throws
    func spotlight(recordingId: Int) async throws -> Recording
    func trash(recordingId: Int) async throws
    func unarchive(recordingId: Int) async throws
    func unspotlight(recordingId: Int) async throws
}

extension RecordingsServiceProtocol {
    public func list(type: String) async throws -> ListResult<Recording> {
        return try await list(type: type, options: nil)
    }
}

extension RecordingsServiceProtocol where Self: BasecampFake {
    public func archive(recordingId: Int) async throws {
        throw NotFakedError(service: "RecordingsService", method: "archive")
    }
    public func copy(recordingId: Int, req: CopyRecordingRequest) async throws -> Filing {
        throw NotFakedError(service: "RecordingsService", method: "copy")
    }
    public func getFiling(filingId: Int) async throws -> Filing {
        throw NotFakedError(service: "RecordingsService", method: "getFiling")
    }
    public func get(recordingId: Int) async throws -> Recording {
        throw NotFakedError(service: "RecordingsService", method: "get")
    }
    public func list(type: String, options: ListRecordingOptions?) async throws -> ListResult<Recording> {
        throw NotFakedError(service: "RecordingsService", method: "list")
    }
    public func move(recordingId: Int, req: MoveRecordingRequest) async throws -> Filing {
        throw NotFakedError(service: "RecordingsService", method: "move")
    }
    public func moveToVault(recordingId: Int, req: MoveRecordingToVaultRequest) async throws {
        throw NotFakedError(service: "RecordingsService", method: "moveToVault")
    }
    public func spotlight(recordingId: Int) async throws -> Recording {
        throw NotFakedError(service: "RecordingsService", method: "spotlight")
    }
    public func trash(recordingId: Int) async throws {
        throw NotFakedError(service: "RecordingsService", method: "trash")
    }
    public func unarchive(recordingId: Int) async throws {
        throw NotFakedError(service: "RecordingsService", method: "unarchive")
    }
    public func unspotlight(recordingId: Int) async throws {
        throw NotFakedError(service: "RecordingsService", method: "unspotlight")
    }
}

public final class RecordingsService: BaseService, @unchecked Sendable {
    public func archive(recordingId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Recordings", operation: "ArchiveRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "PUT",
            path: "/recordings/\(recordingId)/status/archived.json",
            retryConfig: Metadata.retryConfig(for: "ArchiveRecording")
        )
    }

    public func copy(recordingId: Int, req: CopyRecordingRequest) async throws -> Filing {
        return try await request(
            OperationInfo(service: "Recordings", operation: "CopyRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/copies.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CopyRecording")
        )
    }

    public func getFiling(filingId: Int) async throws -> Filing {
        return try await request(
            OperationInfo(service: "Recordings", operation: "GetFiling", resourceType: "filing", isMutation: false, resourceId: filingId),
            method: "GET",
            path: "/filings/\(filingId)",
            retryConfig: Metadata.retryConfig(for: "GetFiling")
        )
    }

    public func get(recordingId: Int) async throws -> Recording {
        return try await request(
            OperationInfo(service: "Recordings", operation: "GetRecording", resourceType: "recording", isMutation: false, resourceId: recordingId),
            method: "GET",
            path: "/recordings/\(recordingId)",
            retryConfig: Metadata.retryConfig(for: "GetRecording")
        )
    }

    public func list(type: String, options: ListRecordingOptions? = nil) async throws -> ListResult<Recording> {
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
        if let page = options?.page {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Recordings", operation: "ListRecordings", resourceType: "recording", isMutation: false),
            path: "/projects/recordings.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListRecordings")
        )
    }

    public func move(recordingId: Int, req: MoveRecordingRequest) async throws -> Filing {
        return try await request(
            OperationInfo(service: "Recordings", operation: "MoveRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/moves.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "MoveRecording")
        )
    }

    public func moveToVault(recordingId: Int, req: MoveRecordingToVaultRequest) async throws {
        try await requestVoid(
            OperationInfo(service: "Recordings", operation: "MoveRecordingToVault", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/filing.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "MoveRecordingToVault")
        )
    }

    public func spotlight(recordingId: Int) async throws -> Recording {
        return try await request(
            OperationInfo(service: "Recordings", operation: "SpotlightRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/spotlight.json",
            retryConfig: Metadata.retryConfig(for: "SpotlightRecording")
        )
    }

    public func trash(recordingId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Recordings", operation: "TrashRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "PUT",
            path: "/recordings/\(recordingId)/status/trashed.json",
            retryConfig: Metadata.retryConfig(for: "TrashRecording")
        )
    }

    public func unarchive(recordingId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Recordings", operation: "UnarchiveRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "PUT",
            path: "/recordings/\(recordingId)/status/active.json",
            retryConfig: Metadata.retryConfig(for: "UnarchiveRecording")
        )
    }

    public func unspotlight(recordingId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Recordings", operation: "UnspotlightRecording", resourceType: "recording", isMutation: true, resourceId: recordingId),
            method: "DELETE",
            path: "/recordings/\(recordingId)/spotlight.json",
            retryConfig: Metadata.retryConfig(for: "UnspotlightRecording")
        )
    }
}

extension RecordingsService: RecordingsServiceProtocol {}
