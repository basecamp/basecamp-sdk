// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var comments: CommentsService { service("comments") { CommentsService(accountClient: self) } }
}
