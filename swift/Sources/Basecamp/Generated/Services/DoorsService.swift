// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `DoorsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any DoorsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.doors` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol DoorsServiceProtocol: Sendable {
    func create(bucketId: Int, req: CreateDoorRequest) async throws -> Door
    func delete(doorId: Int) async throws
    func get(doorId: Int) async throws -> Door
    func list(bucketId: Int) async throws -> [Door]
    func update(doorId: Int, req: UpdateDoorRequest) async throws -> Door
}

extension DoorsServiceProtocol where Self: BasecampFake {
    public func create(bucketId: Int, req: CreateDoorRequest) async throws -> Door {
        throw NotFakedError(service: "DoorsService", method: "create")
    }
    public func delete(doorId: Int) async throws {
        throw NotFakedError(service: "DoorsService", method: "delete")
    }
    public func get(doorId: Int) async throws -> Door {
        throw NotFakedError(service: "DoorsService", method: "get")
    }
    public func list(bucketId: Int) async throws -> [Door] {
        throw NotFakedError(service: "DoorsService", method: "list")
    }
    public func update(doorId: Int, req: UpdateDoorRequest) async throws -> Door {
        throw NotFakedError(service: "DoorsService", method: "update")
    }
}

public final class DoorsService: BaseService, @unchecked Sendable {
    public func create(bucketId: Int, req: CreateDoorRequest) async throws -> Door {
        return try await request(
            OperationInfo(service: "Doors", operation: "CreateDoor", resourceType: "door", isMutation: true, projectId: bucketId),
            method: "POST",
            path: "/buckets/\(bucketId)/dock/doors.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateDoor")
        )
    }

    public func delete(doorId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Doors", operation: "DeleteDoor", resourceType: "door", isMutation: true, resourceId: doorId),
            method: "DELETE",
            path: "/dock/doors/\(doorId)",
            retryConfig: Metadata.retryConfig(for: "DeleteDoor")
        )
    }

    public func get(doorId: Int) async throws -> Door {
        return try await request(
            OperationInfo(service: "Doors", operation: "GetDoor", resourceType: "door", isMutation: false, resourceId: doorId),
            method: "GET",
            path: "/dock/doors/\(doorId)",
            retryConfig: Metadata.retryConfig(for: "GetDoor")
        )
    }

    public func list(bucketId: Int) async throws -> [Door] {
        return try await request(
            OperationInfo(service: "Doors", operation: "ListDoors", resourceType: "door", isMutation: false, projectId: bucketId),
            method: "GET",
            path: "/buckets/\(bucketId)/dock/doors.json",
            retryConfig: Metadata.retryConfig(for: "ListDoors")
        )
    }

    public func update(doorId: Int, req: UpdateDoorRequest) async throws -> Door {
        return try await request(
            OperationInfo(service: "Doors", operation: "UpdateDoor", resourceType: "door", isMutation: true, resourceId: doorId),
            method: "PUT",
            path: "/dock/doors/\(doorId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateDoor")
        )
    }
}

extension DoorsService: DoorsServiceProtocol {}
