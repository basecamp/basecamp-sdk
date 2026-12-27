// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The `BubbleUpsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any BubbleUpsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.bubbleUps` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol BubbleUpsServiceProtocol: Sendable {
    func createBubbleUp(recordingId: Int, req: CreateBubbleUpRequest, requestOptions: RequestOptions) async throws
    func createBubbleUpByLink(_ link: BubbleUpLink, req: CreateBubbleUpRequest, requestOptions: RequestOptions) async throws
    func deleteBubbleUp(recordingId: Int, requestOptions: RequestOptions) async throws
    func deleteBubbleUpByLink(_ link: BubbleUpLink, requestOptions: RequestOptions) async throws
    func getBubbleUp(recordingId: Int, requestOptions: RequestOptions) async throws -> BubbleUpStatus
    func getBubbleUpByLink(_ link: BubbleUpLink, requestOptions: RequestOptions) async throws -> BubbleUpStatus
}

extension BubbleUpsServiceProtocol {
    @_alwaysEmitIntoClient public func createBubbleUp(recordingId: Int, req: CreateBubbleUpRequest) async throws {
        try await createBubbleUp(recordingId: recordingId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createBubbleUpByLink(_ link: BubbleUpLink, req: CreateBubbleUpRequest) async throws {
        try await createBubbleUpByLink(link, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func deleteBubbleUp(recordingId: Int) async throws {
        try await deleteBubbleUp(recordingId: recordingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func deleteBubbleUpByLink(_ link: BubbleUpLink) async throws {
        try await deleteBubbleUpByLink(link, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getBubbleUp(recordingId: Int) async throws -> BubbleUpStatus {
        return try await getBubbleUp(recordingId: recordingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getBubbleUpByLink(_ link: BubbleUpLink) async throws -> BubbleUpStatus {
        return try await getBubbleUpByLink(link, requestOptions: .init())
    }
}

extension BubbleUpsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func createBubbleUp(recordingId: Int, req: CreateBubbleUpRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "BubbleUpsService", method: "createBubbleUp", requirement: "createBubbleUp(recordingId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createBubbleUpByLink(_ link: BubbleUpLink, req: CreateBubbleUpRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "BubbleUpsService", method: "createBubbleUpByLink", requirement: "createBubbleUpByLink(_:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func deleteBubbleUp(recordingId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "BubbleUpsService", method: "deleteBubbleUp", requirement: "deleteBubbleUp(recordingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func deleteBubbleUpByLink(_ link: BubbleUpLink, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "BubbleUpsService", method: "deleteBubbleUpByLink", requirement: "deleteBubbleUpByLink(_:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getBubbleUp(recordingId: Int, requestOptions: RequestOptions) async throws -> BubbleUpStatus {
        throw NotFakedError(service: "BubbleUpsService", method: "getBubbleUp", requirement: "getBubbleUp(recordingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getBubbleUpByLink(_ link: BubbleUpLink, requestOptions: RequestOptions) async throws -> BubbleUpStatus {
        throw NotFakedError(service: "BubbleUpsService", method: "getBubbleUpByLink", requirement: "getBubbleUpByLink(_:requestOptions:)")
    }
}

public final class BubbleUpsService: BaseService, @unchecked Sendable {
    /// Bubble up a recording for the current user, resurfacing it in the current user's readings (the BC5 successor to "save").
    public func createBubbleUp(recordingId: Int, req: CreateBubbleUpRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "BubbleUps", operation: "CreateBubbleUp", resourceType: "bubble_up", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/bubble_up.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateBubbleUp"),
            requestOptions: requestOptions
        )
    }

    /// `CreateBubbleUp` sent to a server-provided `BubbleUpLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func createBubbleUpByLink(_ link: BubbleUpLink, req: CreateBubbleUpRequest, requestOptions: RequestOptions = .init()) async throws {
        let url = try linkTarget(link)
        try await requestVoid(
            OperationInfo(service: "BubbleUps", operation: "CreateBubbleUp", resourceType: "bubble_up", isMutation: true),
            method: "POST",
            path: url,
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateBubbleUp"),
            requestOptions: requestOptions
        )
    }

    /// Remove the current user's bubble-up from a recording (returns 204 No Content).
    public func deleteBubbleUp(recordingId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "BubbleUps", operation: "DeleteBubbleUp", resourceType: "bubble_up", isMutation: true, resourceId: recordingId),
            method: "DELETE",
            path: "/recordings/\(recordingId)/bubble_up.json",
            retryConfig: Metadata.retryConfig(for: "DeleteBubbleUp"),
            requestOptions: requestOptions
        )
    }

    /// `DeleteBubbleUp` sent to a server-provided `BubbleUpLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func deleteBubbleUpByLink(_ link: BubbleUpLink, requestOptions: RequestOptions = .init()) async throws {
        let url = try linkTarget(link)
        try await requestVoid(
            OperationInfo(service: "BubbleUps", operation: "DeleteBubbleUp", resourceType: "bubble_up", isMutation: true),
            method: "DELETE",
            path: url,
            retryConfig: Metadata.retryConfig(for: "DeleteBubbleUp"),
            requestOptions: requestOptions
        )
    }

    /// Report whether the recording is bubbled up for the current user, and when a scheduled bubble-up will resurface it.
    public func getBubbleUp(recordingId: Int, requestOptions: RequestOptions = .init()) async throws -> BubbleUpStatus {
        return try await request(
            OperationInfo(service: "BubbleUps", operation: "GetBubbleUp", resourceType: "bubble_up", isMutation: false, resourceId: recordingId),
            method: "GET",
            path: "/recordings/\(recordingId)/bubble_up.json",
            retryConfig: Metadata.retryConfig(for: "GetBubbleUp"),
            requestOptions: requestOptions
        )
    }

    /// `GetBubbleUp` sent to a server-provided `BubbleUpLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func getBubbleUpByLink(_ link: BubbleUpLink, requestOptions: RequestOptions = .init()) async throws -> BubbleUpStatus {
        let url = try linkTarget(link)
        return try await request(
            OperationInfo(service: "BubbleUps", operation: "GetBubbleUp", resourceType: "bubble_up", isMutation: false),
            method: "GET",
            path: url,
            retryConfig: Metadata.retryConfig(for: "GetBubbleUp"),
            requestOptions: requestOptions
        )
    }
}

extension BubbleUpsService: BubbleUpsServiceProtocol {}
