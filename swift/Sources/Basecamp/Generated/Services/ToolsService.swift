// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `ToolsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any ToolsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.tools` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol ToolsServiceProtocol: Sendable {
    func create(bucketId: Int, req: CreateToolRequest) async throws -> Tool
    func delete(toolId: Int) async throws
    func disable(toolId: Int) async throws
    func enable(toolId: Int) async throws
    func get(toolId: Int) async throws -> Tool
    func reposition(toolId: Int, req: RepositionToolRequest) async throws
    func update(toolId: Int, req: UpdateToolRequest) async throws -> Tool
}

extension ToolsServiceProtocol where Self: BasecampFake {
    public func create(bucketId: Int, req: CreateToolRequest) async throws -> Tool {
        throw NotFakedError(service: "ToolsService", method: "create")
    }
    public func delete(toolId: Int) async throws {
        throw NotFakedError(service: "ToolsService", method: "delete")
    }
    public func disable(toolId: Int) async throws {
        throw NotFakedError(service: "ToolsService", method: "disable")
    }
    public func enable(toolId: Int) async throws {
        throw NotFakedError(service: "ToolsService", method: "enable")
    }
    public func get(toolId: Int) async throws -> Tool {
        throw NotFakedError(service: "ToolsService", method: "get")
    }
    public func reposition(toolId: Int, req: RepositionToolRequest) async throws {
        throw NotFakedError(service: "ToolsService", method: "reposition")
    }
    public func update(toolId: Int, req: UpdateToolRequest) async throws -> Tool {
        throw NotFakedError(service: "ToolsService", method: "update")
    }
}

public final class ToolsService: BaseService, @unchecked Sendable {
    public func create(bucketId: Int, req: CreateToolRequest) async throws -> Tool {
        return try await request(
            OperationInfo(service: "Tools", operation: "CreateTool", resourceType: "tool", isMutation: true, projectId: bucketId),
            method: "POST",
            path: "/buckets/\(bucketId)/dock/tools.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTool")
        )
    }

    public func delete(toolId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Tools", operation: "DeleteTool", resourceType: "tool", isMutation: true, resourceId: toolId),
            method: "DELETE",
            path: "/dock/tools/\(toolId)",
            retryConfig: Metadata.retryConfig(for: "DeleteTool")
        )
    }

    public func disable(toolId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Tools", operation: "DisableTool", resourceType: "tool", isMutation: true, resourceId: toolId),
            method: "DELETE",
            path: "/recordings/\(toolId)/position.json",
            retryConfig: Metadata.retryConfig(for: "DisableTool")
        )
    }

    public func enable(toolId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Tools", operation: "EnableTool", resourceType: "tool", isMutation: true, resourceId: toolId),
            method: "POST",
            path: "/recordings/\(toolId)/position.json",
            retryConfig: Metadata.retryConfig(for: "EnableTool")
        )
    }

    public func get(toolId: Int) async throws -> Tool {
        return try await request(
            OperationInfo(service: "Tools", operation: "GetTool", resourceType: "tool", isMutation: false, resourceId: toolId),
            method: "GET",
            path: "/dock/tools/\(toolId)",
            retryConfig: Metadata.retryConfig(for: "GetTool")
        )
    }

    public func reposition(toolId: Int, req: RepositionToolRequest) async throws {
        try await requestVoid(
            OperationInfo(service: "Tools", operation: "RepositionTool", resourceType: "tool", isMutation: true, resourceId: toolId),
            method: "PUT",
            path: "/recordings/\(toolId)/position.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "RepositionTool")
        )
    }

    public func update(toolId: Int, req: UpdateToolRequest) async throws -> Tool {
        return try await request(
            OperationInfo(service: "Tools", operation: "UpdateTool", resourceType: "tool", isMutation: true, resourceId: toolId),
            method: "PUT",
            path: "/dock/tools/\(toolId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateTool")
        )
    }
}

extension ToolsService: ToolsServiceProtocol {}
