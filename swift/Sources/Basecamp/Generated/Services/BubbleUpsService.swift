// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public final class BubbleUpsService: BaseService, @unchecked Sendable {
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
}
