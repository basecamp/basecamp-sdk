// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct TemplateLibraryTodolists: Codable, Sendable {
    public let bucket: RecordingBucket
    public let todolists: [Todolist]
    public let todoset: RecordingParent

    public init(bucket: RecordingBucket, todolists: [Todolist], todoset: RecordingParent) {
        self.bucket = bucket
        self.todolists = todolists
        self.todoset = todoset
    }
}
