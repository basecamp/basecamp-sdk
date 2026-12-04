// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public final class EmbedsService: BaseService, @unchecked Sendable {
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

    public func get(sgid: String, requestOptions: RequestOptions = .init()) async throws -> Embed {
        return try await request(
            OperationInfo(service: "Embeds", operation: "GetEmbed", resourceType: "embed", isMutation: false),
            method: "GET",
            path: "/embeds/\(pathSegment(sgid))",
            retryConfig: Metadata.retryConfig(for: "GetEmbed"),
            requestOptions: requestOptions
        )
    }
}
