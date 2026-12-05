// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var messageBoards: MessageBoardsService { service("messageBoards") { MessageBoardsService(accountClient: self) } }
}
