// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `MessageBoardsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any MessageBoardsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.messageBoards` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol MessageBoardsServiceProtocol: Sendable {
    func get(boardId: Int) async throws -> MessageBoard
}

extension MessageBoardsServiceProtocol where Self: BasecampFake {
    public func get(boardId: Int) async throws -> MessageBoard {
        throw NotFakedError(service: "MessageBoardsService", method: "get")
    }
}

public final class MessageBoardsService: BaseService, @unchecked Sendable {
    public func get(boardId: Int) async throws -> MessageBoard {
        return try await request(
            OperationInfo(service: "MessageBoards", operation: "GetMessageBoard", resourceType: "message_board", isMutation: false, resourceId: boardId),
            method: "GET",
            path: "/message_boards/\(boardId)",
            retryConfig: Metadata.retryConfig(for: "GetMessageBoard")
        )
    }
}

extension MessageBoardsService: MessageBoardsServiceProtocol {}
