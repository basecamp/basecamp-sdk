// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct TemplateLibraryCopy: Codable, Sendable {
    public let destinationParentId: Int
    public let id: Int
    public let sourceRecordingId: Int
    public let status: FilingStatus
    public let url: String
    public var destinationCardTable: CardTable?
    public var destinationTodolist: Todolist?

    public init(
        destinationParentId: Int,
        id: Int,
        sourceRecordingId: Int,
        status: FilingStatus,
        url: String,
        destinationCardTable: CardTable? = nil,
        destinationTodolist: Todolist? = nil
    ) {
        self.destinationParentId = destinationParentId
        self.id = id
        self.sourceRecordingId = sourceRecordingId
        self.status = status
        self.url = url
        self.destinationCardTable = destinationCardTable
        self.destinationTodolist = destinationTodolist
    }
}
