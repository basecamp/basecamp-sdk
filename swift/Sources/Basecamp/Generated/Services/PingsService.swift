// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

/// The `PingsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any PingsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.pings` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol PingsServiceProtocol: Sendable {
    func create(req: CreatePingRequest, requestOptions: RequestOptions) async throws -> Ping
    func get(pingId: Int, requestOptions: RequestOptions) async throws -> Ping
    func list(requestOptions: RequestOptions) async throws -> [Ping]
}

extension PingsServiceProtocol {
    public func create(req: CreatePingRequest) async throws -> Ping {
        return try await create(req: req, requestOptions: .init())
    }
    public func get(pingId: Int) async throws -> Ping {
        return try await get(pingId: pingId, requestOptions: .init())
    }
    public func list() async throws -> [Ping] {
        return try await list(requestOptions: .init())
    }
}

extension PingsServiceProtocol where Self: BasecampFake {
    public func create(req: CreatePingRequest, requestOptions: RequestOptions) async throws -> Ping {
        throw NotFakedError(service: "PingsService", method: "create", requirement: "create(req:requestOptions:)")
    }
    public func get(pingId: Int, requestOptions: RequestOptions) async throws -> Ping {
        throw NotFakedError(service: "PingsService", method: "get", requirement: "get(pingId:requestOptions:)")
    }
    public func list(requestOptions: RequestOptions) async throws -> [Ping] {
        throw NotFakedError(service: "PingsService", method: "list", requirement: "list(requestOptions:)")
    }
}

public final class PingsService: BaseService, @unchecked Sendable {
    public func create(req: CreatePingRequest, requestOptions: RequestOptions = .init()) async throws -> Ping {
        return try await request(
            OperationInfo(service: "Pings", operation: "CreatePing", resourceType: "ping", isMutation: true),
            method: "POST",
            path: "/circles.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreatePing"),
            requestOptions: requestOptions
        )
    }

    public func get(pingId: Int, requestOptions: RequestOptions = .init()) async throws -> Ping {
        return try await request(
            OperationInfo(service: "Pings", operation: "GetPing", resourceType: "ping", isMutation: false, resourceId: pingId),
            method: "GET",
            path: "/circles/\(pingId)",
            retryConfig: Metadata.retryConfig(for: "GetPing"),
            requestOptions: requestOptions
        )
    }

    public func list(requestOptions: RequestOptions = .init()) async throws -> [Ping] {
        return try await request(
            OperationInfo(service: "Pings", operation: "ListPings", resourceType: "ping", isMutation: false),
            method: "GET",
            path: "/circles.json",
            retryConfig: Metadata.retryConfig(for: "ListPings"),
            requestOptions: requestOptions
        )
    }
}

extension PingsService: PingsServiceProtocol {}
