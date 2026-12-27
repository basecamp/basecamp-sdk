// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The `EmbedsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any EmbedsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.embeds` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol EmbedsServiceProtocol: Sendable {
    func create(req: CreateEmbedRequest, requestOptions: RequestOptions) async throws -> Embed
    func createLinkPreview(req: CreateLinkPreviewRequest, requestOptions: RequestOptions) async throws -> LinkPreview?
    func get(sgid: String, requestOptions: RequestOptions) async throws -> Embed
}

extension EmbedsServiceProtocol {
    @_alwaysEmitIntoClient public func create(req: CreateEmbedRequest) async throws -> Embed {
        return try await create(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createLinkPreview(req: CreateLinkPreviewRequest) async throws -> LinkPreview? {
        return try await createLinkPreview(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(sgid: String) async throws -> Embed {
        return try await get(sgid: sgid, requestOptions: .init())
    }
}

extension EmbedsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(req: CreateEmbedRequest, requestOptions: RequestOptions) async throws -> Embed {
        throw NotFakedError(service: "EmbedsService", method: "create", requirement: "create(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createLinkPreview(req: CreateLinkPreviewRequest, requestOptions: RequestOptions) async throws -> LinkPreview? {
        throw NotFakedError(service: "EmbedsService", method: "createLinkPreview", requirement: "createLinkPreview(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(sgid: String, requestOptions: RequestOptions) async throws -> Embed {
        throw NotFakedError(service: "EmbedsService", method: "get", requirement: "get(sgid:requestOptions:)")
    }
}

public final class EmbedsService: BaseService, @unchecked Sendable {
    /// Create an embed for a URL, or return the one Basecamp already has for it.
    public func create(req: CreateEmbedRequest, requestOptions: RequestOptions = .init()) async throws -> Embed {
        return try await request(
            OperationInfo(service: "Embeds", operation: "CreateEmbed", resourceType: "embed", isMutation: true),
            method: "POST",
            path: "/embeds.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateEmbed"),
            requestOptions: requestOptions
        )
    }

    /// Get a web page's title, description and picture, or nothing if it has none.
    public func createLinkPreview(req: CreateLinkPreviewRequest, requestOptions: RequestOptions = .init()) async throws -> LinkPreview? {
        return try await requestIfAny(
            OperationInfo(service: "Embeds", operation: "CreateLinkPreview", resourceType: "link_preview", isMutation: true),
            method: "POST",
            path: "/unfurl_link.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateLinkPreview"),
            requestOptions: requestOptions
        )
    }

    /// Get an embed by its sgid.
    public func get(sgid: String, requestOptions: RequestOptions = .init()) async throws -> Embed {
        return try await request(
            OperationInfo(service: "Embeds", operation: "GetEmbed", resourceType: "embed", isMutation: false),
            method: "GET",
            path: "/embeds/\(pathSegment(sgid)).json",
            retryConfig: Metadata.retryConfig(for: "GetEmbed"),
            requestOptions: requestOptions
        )
    }
}

extension EmbedsService: EmbedsServiceProtocol {}
