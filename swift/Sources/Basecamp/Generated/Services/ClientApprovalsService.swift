// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct ListClientApprovalOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        sort: String? = nil,
        direction: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.sort = sort
        self.direction = direction
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageClientApprovalOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(sort: String? = nil, direction: String? = nil, page: Int? = nil) {
        self.sort = sort
        self.direction = direction
        self.page = page
    }
}


/// The `ClientApprovalsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any ClientApprovalsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.clientApprovals` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol ClientApprovalsServiceProtocol: Sendable {
    func get(approvalId: Int, requestOptions: RequestOptions) async throws -> ClientApproval
    func list(bucketId: Int, options: ListClientApprovalOptions?, requestOptions: RequestOptions) async throws -> ListResult<ClientApproval>
    func listPage(bucketId: Int, options: ListPageClientApprovalOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<ClientApproval>
}

extension ClientApprovalsServiceProtocol {
    @_alwaysEmitIntoClient public func get(approvalId: Int) async throws -> ClientApproval {
        return try await get(approvalId: approvalId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(bucketId: Int) async throws -> ListResult<ClientApproval> {
        return try await list(bucketId: bucketId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(bucketId: Int, options: ListClientApprovalOptions?) async throws -> ListResult<ClientApproval> {
        return try await list(bucketId: bucketId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(bucketId: Int, requestOptions: RequestOptions) async throws -> ListResult<ClientApproval> {
        return try await list(bucketId: bucketId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int) async throws -> Page<ClientApproval> {
        return try await listPage(bucketId: bucketId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, options: ListPageClientApprovalOptions?) async throws -> Page<ClientApproval> {
        return try await listPage(bucketId: bucketId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, continuation: String?) async throws -> Page<ClientApproval> {
        return try await listPage(bucketId: bucketId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, options: ListPageClientApprovalOptions?, continuation: String?) async throws -> Page<ClientApproval> {
        return try await listPage(bucketId: bucketId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, requestOptions: RequestOptions) async throws -> Page<ClientApproval> {
        return try await listPage(bucketId: bucketId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, options: ListPageClientApprovalOptions?, requestOptions: RequestOptions) async throws -> Page<ClientApproval> {
        return try await listPage(bucketId: bucketId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<ClientApproval> {
        return try await listPage(bucketId: bucketId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
}

extension ClientApprovalsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func get(approvalId: Int, requestOptions: RequestOptions) async throws -> ClientApproval {
        throw NotFakedError(service: "ClientApprovalsService", method: "get", requirement: "get(approvalId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(bucketId: Int, options: ListClientApprovalOptions?, requestOptions: RequestOptions) async throws -> ListResult<ClientApproval> {
        throw NotFakedError(service: "ClientApprovalsService", method: "list", requirement: "list(bucketId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, options: ListPageClientApprovalOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<ClientApproval> {
        throw NotFakedError(service: "ClientApprovalsService", method: "listPage", requirement: "listPage(bucketId:options:continuation:requestOptions:)")
    }
}

public final class ClientApprovalsService: BaseService, @unchecked Sendable {
    /// Get a single client approval by id
    public func get(approvalId: Int, requestOptions: RequestOptions = .init()) async throws -> ClientApproval {
        return try await request(
            OperationInfo(service: "ClientApprovals", operation: "GetClientApproval", resourceType: "client_approval", isMutation: false, resourceId: approvalId),
            method: "GET",
            path: "/client/approvals/\(approvalId).json",
            retryConfig: Metadata.retryConfig(for: "GetClientApproval"),
            requestOptions: requestOptions
        )
    }

    /// List all client approvals in a project
    public func list(bucketId: Int, options: ListClientApprovalOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<ClientApproval> {
        var queryItems: [URLQueryItem] = []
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
            OperationInfo(service: "ClientApprovals", operation: "ListClientApprovals", resourceType: "client_approval", isMutation: false, projectId: bucketId),
            path: "/buckets/\(bucketId)/client/approvals.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListClientApprovals"),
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
    public func listPage(bucketId: Int, options: ListPageClientApprovalOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<ClientApproval> {
        var queryItems: [URLQueryItem] = []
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
            OperationInfo(service: "ClientApprovals", operation: "ListClientApprovals", resourceType: "client_approval", isMutation: false, projectId: bucketId),
            path: "/buckets/\(bucketId)/client/approvals.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListClientApprovals"),
            requestOptions: requestOptions
        )
    }
}

extension ClientApprovalsService: ClientApprovalsServiceProtocol {}
