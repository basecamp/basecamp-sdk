// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct ListVaultOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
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
    func create(vaultId: Int, req: CreateVaultRequest) async throws -> Vault
    func get(vaultId: Int) async throws -> Vault
    func list(vaultId: Int, options: ListVaultOptions?) async throws -> ListResult<Vault>
    func update(vaultId: Int, req: UpdateVaultRequest) async throws -> Vault
}

extension VaultsServiceProtocol {
    public func list(vaultId: Int) async throws -> ListResult<Vault> {
        return try await list(vaultId: vaultId, options: nil)
    }
}

extension VaultsServiceProtocol where Self: BasecampFake {
    public func create(vaultId: Int, req: CreateVaultRequest) async throws -> Vault {
        throw NotFakedError(service: "VaultsService", method: "create")
    }
    public func get(vaultId: Int) async throws -> Vault {
        throw NotFakedError(service: "VaultsService", method: "get")
    }
    public func list(vaultId: Int, options: ListVaultOptions?) async throws -> ListResult<Vault> {
        throw NotFakedError(service: "VaultsService", method: "list")
    }
    public func update(vaultId: Int, req: UpdateVaultRequest) async throws -> Vault {
        throw NotFakedError(service: "VaultsService", method: "update")
    }
}

public final class VaultsService: BaseService, @unchecked Sendable {
    public func create(vaultId: Int, req: CreateVaultRequest) async throws -> Vault {
        return try await request(
            OperationInfo(service: "Vaults", operation: "CreateVault", resourceType: "vault", isMutation: true, resourceId: vaultId),
            method: "POST",
            path: "/vaults/\(vaultId)/vaults.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateVault")
        )
    }

    public func get(vaultId: Int) async throws -> Vault {
        return try await request(
            OperationInfo(service: "Vaults", operation: "GetVault", resourceType: "vault", isMutation: false, resourceId: vaultId),
            method: "GET",
            path: "/vaults/\(vaultId)",
            retryConfig: Metadata.retryConfig(for: "GetVault")
        )
    }

    public func list(vaultId: Int, options: ListVaultOptions? = nil) async throws -> ListResult<Vault> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Vaults", operation: "ListVaults", resourceType: "vault", isMutation: false, resourceId: vaultId),
            path: "/vaults/\(vaultId)/vaults.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListVaults")
        )
    }

    public func update(vaultId: Int, req: UpdateVaultRequest) async throws -> Vault {
        return try await request(
            OperationInfo(service: "Vaults", operation: "UpdateVault", resourceType: "vault", isMutation: true, resourceId: vaultId),
            method: "PUT",
            path: "/vaults/\(vaultId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateVault")
        )
    }
}

extension VaultsService: VaultsServiceProtocol {}
