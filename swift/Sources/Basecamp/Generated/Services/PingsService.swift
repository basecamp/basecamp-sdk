// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `PingsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any PingsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.pings` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol PingsServiceProtocol: Sendable {
    func create(req: CreatePingRequest) async throws -> Ping
    func get(pingId: Int) async throws -> Ping
    func list() async throws -> [Ping]
}

extension PingsServiceProtocol where Self: BasecampFake {
    public func create(req: CreatePingRequest) async throws -> Ping {
        throw NotFakedError(service: "PingsService", method: "create")
    }
    public func get(pingId: Int) async throws -> Ping {
        throw NotFakedError(service: "PingsService", method: "get")
    }
    public func list() async throws -> [Ping] {
        throw NotFakedError(service: "PingsService", method: "list")
    }
}

public final class PingsService: BaseService, @unchecked Sendable {
    public func create(req: CreatePingRequest) async throws -> Ping {
        return try await request(
            OperationInfo(service: "Pings", operation: "CreatePing", resourceType: "ping", isMutation: true),
            method: "POST",
            path: "/circles.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreatePing")
        )
    }

    public func get(pingId: Int) async throws -> Ping {
        return try await request(
            OperationInfo(service: "Pings", operation: "GetPing", resourceType: "ping", isMutation: false, resourceId: pingId),
            method: "GET",
            path: "/circles/\(pingId)",
            retryConfig: Metadata.retryConfig(for: "GetPing")
        )
    }

    public func list() async throws -> [Ping] {
        return try await request(
            OperationInfo(service: "Pings", operation: "ListPings", resourceType: "ping", isMutation: false),
            method: "GET",
            path: "/circles.json",
            retryConfig: Metadata.retryConfig(for: "ListPings")
        )
    }
}

extension PingsService: PingsServiceProtocol {}
