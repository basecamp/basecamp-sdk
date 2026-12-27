// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingStatus

/// The `DoorsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any DoorsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.doors` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol DoorsServiceProtocol: Sendable {
    func create(bucketId: Int, req: CreateDoorRequest, requestOptions: RequestOptions) async throws -> Door
    func delete(doorId: Int, requestOptions: RequestOptions) async throws
    func get(doorId: Int, requestOptions: RequestOptions) async throws -> Door
    func list(bucketId: Int, requestOptions: RequestOptions) async throws -> [Door]
    func update(doorId: Int, req: UpdateDoorRequest, requestOptions: RequestOptions) async throws -> Door
}

extension DoorsServiceProtocol {
    @_alwaysEmitIntoClient public func create(bucketId: Int, req: CreateDoorRequest) async throws -> Door {
        return try await create(bucketId: bucketId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func delete(doorId: Int) async throws {
        try await delete(doorId: doorId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(doorId: Int) async throws -> Door {
        return try await get(doorId: doorId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(bucketId: Int) async throws -> [Door] {
        return try await list(bucketId: bucketId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func update(doorId: Int, req: UpdateDoorRequest) async throws -> Door {
        return try await update(doorId: doorId, req: req, requestOptions: .init())
    }
}

extension DoorsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(bucketId: Int, req: CreateDoorRequest, requestOptions: RequestOptions) async throws -> Door {
        throw NotFakedError(service: "DoorsService", method: "create", requirement: "create(bucketId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func delete(doorId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "DoorsService", method: "delete", requirement: "delete(doorId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(doorId: Int, requestOptions: RequestOptions) async throws -> Door {
        throw NotFakedError(service: "DoorsService", method: "get", requirement: "get(doorId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(bucketId: Int, requestOptions: RequestOptions) async throws -> [Door] {
        throw NotFakedError(service: "DoorsService", method: "list", requirement: "list(bucketId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(doorId: Int, req: UpdateDoorRequest, requestOptions: RequestOptions) async throws -> Door {
        throw NotFakedError(service: "DoorsService", method: "update", requirement: "update(doorId:req:requestOptions:)")
    }
}

public final class DoorsService: BaseService, @unchecked Sendable {
    /// Create an external link in a project
    public func create(bucketId: Int, req: CreateDoorRequest, requestOptions: RequestOptions = .init()) async throws -> Door {
        return try await request(
            OperationInfo(service: "Doors", operation: "CreateDoor", resourceType: "door", isMutation: true, projectId: bucketId),
            method: "POST",
            path: "/buckets/\(bucketId)/dock/doors.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateDoor"),
            requestOptions: requestOptions
        )
    }

    /// Delete an external link (returns 204 No Content)
    public func delete(doorId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Doors", operation: "DeleteDoor", resourceType: "door", isMutation: true, resourceId: doorId),
            method: "DELETE",
            path: "/dock/doors/\(doorId).json",
            retryConfig: Metadata.retryConfig(for: "DeleteDoor"),
            requestOptions: requestOptions
        )
    }

    /// Get an external link by id
    public func get(doorId: Int, requestOptions: RequestOptions = .init()) async throws -> Door {
        return try await request(
            OperationInfo(service: "Doors", operation: "GetDoor", resourceType: "door", isMutation: false, resourceId: doorId),
            method: "GET",
            path: "/dock/doors/\(doorId).json",
            retryConfig: Metadata.retryConfig(for: "GetDoor"),
            requestOptions: requestOptions
        )
    }

    /// List the active external links in a project
    public func list(bucketId: Int, requestOptions: RequestOptions = .init()) async throws -> [Door] {
        return try await request(
            OperationInfo(service: "Doors", operation: "ListDoors", resourceType: "door", isMutation: false, projectId: bucketId),
            method: "GET",
            path: "/buckets/\(bucketId)/dock/doors.json",
            retryConfig: Metadata.retryConfig(for: "ListDoors"),
            requestOptions: requestOptions
        )
    }

    /// Update an external link
    public func update(doorId: Int, req: UpdateDoorRequest, requestOptions: RequestOptions = .init()) async throws -> Door {
        return try await request(
            OperationInfo(service: "Doors", operation: "UpdateDoor", resourceType: "door", isMutation: true, resourceId: doorId),
            method: "PUT",
            path: "/dock/doors/\(doorId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateDoor"),
            requestOptions: requestOptions
        )
    }
}

extension DoorsService: DoorsServiceProtocol {}
