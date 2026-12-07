// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct MyDueAssignmentsMyAssignmentOptions: Sendable {
    /// Filter by due date range: overdue, due_today, due_tomorrow, due_later_this_week, due_next_week, due_later
    public var scope: String?

    public init(scope: String? = nil) {
        self.scope = scope
    }
}


/// The `MyAssignmentsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any MyAssignmentsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.myAssignments` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol MyAssignmentsServiceProtocol: Sendable {
    func deprioritizeAssignment(recordingId: Int, requestOptions: RequestOptions) async throws
    func myAssignments(requestOptions: RequestOptions) async throws -> GetMyAssignmentsResponseContent
    func myCompletedAssignments(requestOptions: RequestOptions) async throws -> [MyAssignment]
    func myDueAssignments(options: MyDueAssignmentsMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> [MyAssignment]
    func prioritizeAssignment(req: PrioritizeAssignmentRequest, requestOptions: RequestOptions) async throws
    func reorderUpNext(req: ReorderUpNextRequest, requestOptions: RequestOptions) async throws
}

extension MyAssignmentsServiceProtocol {
    public func deprioritizeAssignment(recordingId: Int) async throws {
        try await deprioritizeAssignment(recordingId: recordingId, requestOptions: .init())
    }
    public func myAssignments() async throws -> GetMyAssignmentsResponseContent {
        return try await myAssignments(requestOptions: .init())
    }
    public func myCompletedAssignments() async throws -> [MyAssignment] {
        return try await myCompletedAssignments(requestOptions: .init())
    }
    public func myDueAssignments() async throws -> [MyAssignment] {
        return try await myDueAssignments(options: nil, requestOptions: .init())
    }
    public func myDueAssignments(options: MyDueAssignmentsMyAssignmentOptions?) async throws -> [MyAssignment] {
        return try await myDueAssignments(options: options, requestOptions: .init())
    }
    public func myDueAssignments(requestOptions: RequestOptions) async throws -> [MyAssignment] {
        return try await myDueAssignments(options: nil, requestOptions: requestOptions)
    }
    public func prioritizeAssignment(req: PrioritizeAssignmentRequest) async throws {
        try await prioritizeAssignment(req: req, requestOptions: .init())
    }
    public func reorderUpNext(req: ReorderUpNextRequest) async throws {
        try await reorderUpNext(req: req, requestOptions: .init())
    }
}

extension MyAssignmentsServiceProtocol where Self: BasecampFake {
    public func deprioritizeAssignment(recordingId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "MyAssignmentsService", method: "deprioritizeAssignment", requirement: "deprioritizeAssignment(recordingId:requestOptions:)")
    }
    public func myAssignments(requestOptions: RequestOptions) async throws -> GetMyAssignmentsResponseContent {
        throw NotFakedError(service: "MyAssignmentsService", method: "myAssignments", requirement: "myAssignments(requestOptions:)")
    }
    public func myCompletedAssignments(requestOptions: RequestOptions) async throws -> [MyAssignment] {
        throw NotFakedError(service: "MyAssignmentsService", method: "myCompletedAssignments", requirement: "myCompletedAssignments(requestOptions:)")
    }
    public func myDueAssignments(options: MyDueAssignmentsMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> [MyAssignment] {
        throw NotFakedError(service: "MyAssignmentsService", method: "myDueAssignments", requirement: "myDueAssignments(options:requestOptions:)")
    }
    public func prioritizeAssignment(req: PrioritizeAssignmentRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "MyAssignmentsService", method: "prioritizeAssignment", requirement: "prioritizeAssignment(req:requestOptions:)")
    }
    public func reorderUpNext(req: ReorderUpNextRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "MyAssignmentsService", method: "reorderUpNext", requirement: "reorderUpNext(req:requestOptions:)")
    }
}

public final class MyAssignmentsService: BaseService, @unchecked Sendable {
    public func deprioritizeAssignment(recordingId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "MyAssignments", operation: "DeprioritizeAssignment", resourceType: "resource", isMutation: true, resourceId: recordingId),
            method: "DELETE",
            path: "/my/priorities/\(recordingId).json",
            retryConfig: Metadata.retryConfig(for: "DeprioritizeAssignment"),
            requestOptions: requestOptions
        )
    }

    public func myAssignments(requestOptions: RequestOptions = .init()) async throws -> GetMyAssignmentsResponseContent {
        return try await request(
            OperationInfo(service: "MyAssignments", operation: "GetMyAssignments", resourceType: "my_assignment", isMutation: false),
            method: "GET",
            path: "/my/assignments.json",
            retryConfig: Metadata.retryConfig(for: "GetMyAssignments"),
            requestOptions: requestOptions
        )
    }

    public func myCompletedAssignments(requestOptions: RequestOptions = .init()) async throws -> [MyAssignment] {
        return try await request(
            OperationInfo(service: "MyAssignments", operation: "GetMyCompletedAssignments", resourceType: "my_completed_assignment", isMutation: false),
            method: "GET",
            path: "/my/assignments/completed.json",
            retryConfig: Metadata.retryConfig(for: "GetMyCompletedAssignments"),
            requestOptions: requestOptions
        )
    }

    public func myDueAssignments(options: MyDueAssignmentsMyAssignmentOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> [MyAssignment] {
        var queryItems: [URLQueryItem] = []
        if let scope = options?.scope {
            queryItems.append(URLQueryItem(name: "scope", value: scope))
        }
        return try await request(
            OperationInfo(service: "MyAssignments", operation: "GetMyDueAssignments", resourceType: "my_due_assignment", isMutation: false),
            method: "GET",
            path: "/my/assignments/due.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetMyDueAssignments"),
            requestOptions: requestOptions
        )
    }

    public func prioritizeAssignment(req: PrioritizeAssignmentRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "MyAssignments", operation: "PrioritizeAssignment", resourceType: "resource", isMutation: true),
            method: "POST",
            path: "/my/priorities.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "PrioritizeAssignment"),
            requestOptions: requestOptions
        )
    }

    public func reorderUpNext(req: ReorderUpNextRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "MyAssignments", operation: "ReorderUpNext", resourceType: "resource", isMutation: true),
            method: "POST",
            path: "/my/priority_moves.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "ReorderUpNext"),
            requestOptions: requestOptions
        )
    }
}

extension MyAssignmentsService: MyAssignmentsServiceProtocol {}
