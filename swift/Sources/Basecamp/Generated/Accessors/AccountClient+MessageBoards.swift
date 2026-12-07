// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedPerson
@_exported import BasecampSharedRecordingStatus
@_exported import BasecampSharedTodoBucket

extension AccountClient {
    public var messageBoards: MessageBoardsService { service("messageBoards") { MessageBoardsService(accountClient: self) } }
}
