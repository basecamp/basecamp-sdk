// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingStatus
import BasecampSharedTodoBucket

/// The `MessageBoardsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any MessageBoardsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.messageBoards` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol MessageBoardsServiceProtocol: Sendable {
    func get(boardId: Int, requestOptions: RequestOptions) async throws -> MessageBoard
}

extension MessageBoardsServiceProtocol {
    @_alwaysEmitIntoClient public func get(boardId: Int) async throws -> MessageBoard {
        return try await get(boardId: boardId, requestOptions: .init())
    }
}

extension MessageBoardsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func get(boardId: Int, requestOptions: RequestOptions) async throws -> MessageBoard {
        throw NotFakedError(service: "MessageBoardsService", method: "get", requirement: "get(boardId:requestOptions:)")
    }
}

public final class MessageBoardsService: BaseService, @unchecked Sendable {
    /// Get a message board
    public func get(boardId: Int, requestOptions: RequestOptions = .init()) async throws -> MessageBoard {
        return try await request(
            OperationInfo(service: "MessageBoards", operation: "GetMessageBoard", resourceType: "message_board", isMutation: false, resourceId: boardId),
            method: "GET",
            path: "/message_boards/\(boardId).json",
            retryConfig: Metadata.retryConfig(for: "GetMessageBoard"),
            requestOptions: requestOptions
        )
    }
}

extension MessageBoardsService: MessageBoardsServiceProtocol {}
