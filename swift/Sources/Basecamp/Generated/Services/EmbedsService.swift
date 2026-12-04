// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `EmbedsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any EmbedsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.embeds` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol EmbedsServiceProtocol: Sendable {
    func create(req: CreateEmbedRequest) async throws -> Embed
    func get(sgid: String) async throws -> Embed
}

extension EmbedsServiceProtocol where Self: BasecampFake {
    public func create(req: CreateEmbedRequest) async throws -> Embed {
        throw NotFakedError(service: "EmbedsService", method: "create")
    }
    public func get(sgid: String) async throws -> Embed {
        throw NotFakedError(service: "EmbedsService", method: "get")
    }
}

public final class EmbedsService: BaseService, @unchecked Sendable {
    public func create(req: CreateEmbedRequest) async throws -> Embed {
        return try await request(
            OperationInfo(service: "Embeds", operation: "CreateEmbed", resourceType: "embed", isMutation: true),
            method: "POST",
            path: "/embeds.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateEmbed")
        )
    }

    public func get(sgid: String) async throws -> Embed {
        return try await request(
            OperationInfo(service: "Embeds", operation: "GetEmbed", resourceType: "embed", isMutation: false),
            method: "GET",
            path: "/embeds/\(pathSegment(sgid))",
            retryConfig: Metadata.retryConfig(for: "GetEmbed")
        )
    }
}

extension EmbedsService: EmbedsServiceProtocol {}
