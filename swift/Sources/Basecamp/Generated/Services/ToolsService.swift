// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType

/// The `ToolsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any ToolsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.tools` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol ToolsServiceProtocol: Sendable {
    func create(bucketId: Int, req: CreateToolRequest, requestOptions: RequestOptions) async throws -> Tool
    func delete(toolId: Int, requestOptions: RequestOptions) async throws
    func disable(toolId: Int, requestOptions: RequestOptions) async throws
    func enable(toolId: Int, requestOptions: RequestOptions) async throws
    func get(toolId: Int, requestOptions: RequestOptions) async throws -> Tool
    func reposition(toolId: Int, req: RepositionToolRequest, requestOptions: RequestOptions) async throws
    func update(toolId: Int, req: UpdateToolRequest, requestOptions: RequestOptions) async throws -> Tool
}

extension ToolsServiceProtocol {
    @_alwaysEmitIntoClient public func create(bucketId: Int, req: CreateToolRequest) async throws -> Tool {
        return try await create(bucketId: bucketId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func delete(toolId: Int) async throws {
        try await delete(toolId: toolId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func disable(toolId: Int) async throws {
        try await disable(toolId: toolId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func enable(toolId: Int) async throws {
        try await enable(toolId: toolId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(toolId: Int) async throws -> Tool {
        return try await get(toolId: toolId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func reposition(toolId: Int, req: RepositionToolRequest) async throws {
        try await reposition(toolId: toolId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func update(toolId: Int, req: UpdateToolRequest) async throws -> Tool {
        return try await update(toolId: toolId, req: req, requestOptions: .init())
    }
}

extension ToolsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(bucketId: Int, req: CreateToolRequest, requestOptions: RequestOptions) async throws -> Tool {
        throw NotFakedError(service: "ToolsService", method: "create", requirement: "create(bucketId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func delete(toolId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ToolsService", method: "delete", requirement: "delete(toolId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func disable(toolId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ToolsService", method: "disable", requirement: "disable(toolId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func enable(toolId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ToolsService", method: "enable", requirement: "enable(toolId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(toolId: Int, requestOptions: RequestOptions) async throws -> Tool {
        throw NotFakedError(service: "ToolsService", method: "get", requirement: "get(toolId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func reposition(toolId: Int, req: RepositionToolRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ToolsService", method: "reposition", requirement: "reposition(toolId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(toolId: Int, req: UpdateToolRequest, requestOptions: RequestOptions) async throws -> Tool {
        throw NotFakedError(service: "ToolsService", method: "update", requirement: "update(toolId:req:requestOptions:)")
    }
}

public final class ToolsService: BaseService, @unchecked Sendable {
    /// Create a tool in a project dock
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

    /// Remove a tool from the dock: deletes an external link or an empty extra tool, and disables any other tool (returns 204 No Content either way).
    public func delete(toolId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Tools", operation: "DeleteTool", resourceType: "tool", isMutation: true, resourceId: toolId),
            method: "DELETE",
            path: "/dock/tools/\(toolId).json",
            retryConfig: Metadata.retryConfig(for: "DeleteTool"),
            requestOptions: requestOptions
        )
    }

    /// Disable a tool (hide it from the project dock)
    public func disable(toolId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Tools", operation: "DisableTool", resourceType: "tool", isMutation: true, resourceId: toolId),
            method: "DELETE",
            path: "/recordings/\(toolId)/position.json",
            retryConfig: Metadata.retryConfig(for: "DisableTool"),
            requestOptions: requestOptions
        )
    }

    /// Enable a tool (show it on the project dock)
    public func enable(toolId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Tools", operation: "EnableTool", resourceType: "tool", isMutation: true, resourceId: toolId),
            method: "POST",
            path: "/recordings/\(toolId)/position.json",
            retryConfig: Metadata.retryConfig(for: "EnableTool"),
            requestOptions: requestOptions
        )
    }

    /// Get a dock tool by id
    public func get(toolId: Int, requestOptions: RequestOptions = .init()) async throws -> Tool {
        return try await request(
            OperationInfo(service: "Tools", operation: "GetTool", resourceType: "tool", isMutation: false, resourceId: toolId),
            method: "GET",
            path: "/dock/tools/\(toolId).json",
            retryConfig: Metadata.retryConfig(for: "GetTool"),
            requestOptions: requestOptions
        )
    }

    /// Reposition a tool on the project dock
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

    /// Update (rename) an existing tool
    public func update(toolId: Int, req: UpdateToolRequest, requestOptions: RequestOptions = .init()) async throws -> Tool {
        return try await request(
            OperationInfo(service: "Tools", operation: "UpdateTool", resourceType: "tool", isMutation: true, resourceId: toolId),
            method: "PUT",
            path: "/dock/tools/\(toolId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateTool"),
            requestOptions: requestOptions
        )
    }
}

extension ToolsService: ToolsServiceProtocol {}
