// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public final class ToolsService: BaseService, @unchecked Sendable {
    public func create(bucketId: Int, req: CreateToolRequest, requestOptions: RequestOptions = .init()) async throws -> Tool {
        return try await request(
            OperationInfo(service: "Tools", operation: "CreateTool", resourceType: "tool", isMutation: true, projectId: bucketId),
            method: "POST",
            path: "/buckets/\(bucketId)/dock/tools.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTool"),
            requestOptions: requestOptions
        )
    }

    public func delete(toolId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Tools", operation: "DeleteTool", resourceType: "tool", isMutation: true, resourceId: toolId),
            method: "DELETE",
            path: "/dock/tools/\(toolId)",
            retryConfig: Metadata.retryConfig(for: "DeleteTool"),
            requestOptions: requestOptions
        )
    }

    public func disable(toolId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Tools", operation: "DisableTool", resourceType: "tool", isMutation: true, resourceId: toolId),
            method: "DELETE",
            path: "/recordings/\(toolId)/position.json",
            retryConfig: Metadata.retryConfig(for: "DisableTool"),
            requestOptions: requestOptions
        )
    }

    public func enable(toolId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Tools", operation: "EnableTool", resourceType: "tool", isMutation: true, resourceId: toolId),
            method: "POST",
            path: "/recordings/\(toolId)/position.json",
            retryConfig: Metadata.retryConfig(for: "EnableTool"),
            requestOptions: requestOptions
        )
    }

    public func get(toolId: Int, requestOptions: RequestOptions = .init()) async throws -> Tool {
        return try await request(
            OperationInfo(service: "Tools", operation: "GetTool", resourceType: "tool", isMutation: false, resourceId: toolId),
            method: "GET",
            path: "/dock/tools/\(toolId)",
            retryConfig: Metadata.retryConfig(for: "GetTool"),
            requestOptions: requestOptions
        )
    }

    public func reposition(toolId: Int, req: RepositionToolRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Tools", operation: "RepositionTool", resourceType: "tool", isMutation: true, resourceId: toolId),
            method: "PUT",
            path: "/recordings/\(toolId)/position.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "RepositionTool"),
            requestOptions: requestOptions
        )
    }

    public func update(toolId: Int, req: UpdateToolRequest, requestOptions: RequestOptions = .init()) async throws -> Tool {
        return try await request(
            OperationInfo(service: "Tools", operation: "UpdateTool", resourceType: "tool", isMutation: true, resourceId: toolId),
            method: "PUT",
            path: "/dock/tools/\(toolId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateTool"),
            requestOptions: requestOptions
        )
    }
}
