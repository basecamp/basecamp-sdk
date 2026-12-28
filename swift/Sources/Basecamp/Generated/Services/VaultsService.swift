// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket

public struct ListVaultOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageVaultOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


/// The `VaultsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any VaultsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.vaults` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol VaultsServiceProtocol: Sendable {
    func create(vaultId: Int, req: CreateVaultRequest, requestOptions: RequestOptions) async throws -> Vault
    func get(vaultId: Int, requestOptions: RequestOptions) async throws -> Vault
    func list(vaultId: Int, options: ListVaultOptions?, requestOptions: RequestOptions) async throws -> ListResult<Vault>
    func listPage(vaultId: Int, options: ListPageVaultOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Vault>
    func update(vaultId: Int, req: UpdateVaultRequest, requestOptions: RequestOptions) async throws -> Vault
}

extension VaultsServiceProtocol {
    @_alwaysEmitIntoClient public func create(vaultId: Int, req: CreateVaultRequest) async throws -> Vault {
        return try await create(vaultId: vaultId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(vaultId: Int) async throws -> Vault {
        return try await get(vaultId: vaultId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(vaultId: Int) async throws -> ListResult<Vault> {
        return try await list(vaultId: vaultId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(vaultId: Int, options: ListVaultOptions?) async throws -> ListResult<Vault> {
        return try await list(vaultId: vaultId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(vaultId: Int, requestOptions: RequestOptions) async throws -> ListResult<Vault> {
        return try await list(vaultId: vaultId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int) async throws -> Page<Vault> {
        return try await listPage(vaultId: vaultId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, options: ListPageVaultOptions?) async throws -> Page<Vault> {
        return try await listPage(vaultId: vaultId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, continuation: String?) async throws -> Page<Vault> {
        return try await listPage(vaultId: vaultId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, options: ListPageVaultOptions?, continuation: String?) async throws -> Page<Vault> {
        return try await listPage(vaultId: vaultId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, requestOptions: RequestOptions) async throws -> Page<Vault> {
        return try await listPage(vaultId: vaultId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, options: ListPageVaultOptions?, requestOptions: RequestOptions) async throws -> Page<Vault> {
        return try await listPage(vaultId: vaultId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Vault> {
        return try await listPage(vaultId: vaultId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func update(vaultId: Int, req: UpdateVaultRequest) async throws -> Vault {
        return try await update(vaultId: vaultId, req: req, requestOptions: .init())
    }
}

extension VaultsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(vaultId: Int, req: CreateVaultRequest, requestOptions: RequestOptions) async throws -> Vault {
        throw NotFakedError(service: "VaultsService", method: "create", requirement: "create(vaultId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(vaultId: Int, requestOptions: RequestOptions) async throws -> Vault {
        throw NotFakedError(service: "VaultsService", method: "get", requirement: "get(vaultId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(vaultId: Int, options: ListVaultOptions?, requestOptions: RequestOptions) async throws -> ListResult<Vault> {
        throw NotFakedError(service: "VaultsService", method: "list", requirement: "list(vaultId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, options: ListPageVaultOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Vault> {
        throw NotFakedError(service: "VaultsService", method: "listPage", requirement: "listPage(vaultId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(vaultId: Int, req: UpdateVaultRequest, requestOptions: RequestOptions) async throws -> Vault {
        throw NotFakedError(service: "VaultsService", method: "update", requirement: "update(vaultId:req:requestOptions:)")
    }
}

public final class VaultsService: BaseService, @unchecked Sendable {
    /// Create a new vault (subfolder) in a vault
    public func create(vaultId: Int, req: CreateVaultRequest, requestOptions: RequestOptions = .init()) async throws -> Vault {
        return try await request(
            OperationInfo(service: "Vaults", operation: "CreateVault", resourceType: "vault", isMutation: true, resourceId: vaultId),
            method: "POST",
            path: "/vaults/\(vaultId)/vaults.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateVault"),
            requestOptions: requestOptions
        )
    }

    /// Get a single vault by id
    public func get(vaultId: Int, requestOptions: RequestOptions = .init()) async throws -> Vault {
        return try await request(
            OperationInfo(service: "Vaults", operation: "GetVault", resourceType: "vault", isMutation: false, resourceId: vaultId),
            method: "GET",
            path: "/vaults/\(vaultId).json",
            retryConfig: Metadata.retryConfig(for: "GetVault"),
            requestOptions: requestOptions
        )
    }

    /// List vaults (subfolders) in a vault
    public func list(vaultId: Int, options: ListVaultOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Vault> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Vaults", operation: "ListVaults", resourceType: "vault", isMutation: false, resourceId: vaultId),
            path: "/vaults/\(vaultId)/vaults.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListVaults"),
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
    public func listPage(vaultId: Int, options: ListPageVaultOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Vault> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Vaults", operation: "ListVaults", resourceType: "vault", isMutation: false, resourceId: vaultId),
            path: "/vaults/\(vaultId)/vaults.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListVaults"),
            requestOptions: requestOptions
        )
    }

    /// Update an existing vault
    public func update(vaultId: Int, req: UpdateVaultRequest, requestOptions: RequestOptions = .init()) async throws -> Vault {
        return try await request(
            OperationInfo(service: "Vaults", operation: "UpdateVault", resourceType: "vault", isMutation: true, resourceId: vaultId),
            method: "PUT",
            path: "/vaults/\(vaultId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateVault"),
            requestOptions: requestOptions
        )
    }
}

extension VaultsService: VaultsServiceProtocol {}
