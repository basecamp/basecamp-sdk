// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingStatus
import BasecampSharedTodoBucket

/// A preview of one to-do list in a to-do set, as `todosets/_todoset.json.jbuilder`
/// renders it inside `todolists`. Read the list itself (GetTodolistOrGroup) for
/// the full shape.
public struct TodosetTodolist: Codable, Sendable {
    public let appUrl: String
    public let completed: Bool
    public let completedRatio: String
    /// The list's description as stored rich text (HTML), not run through the
    /// API's content pipeline. **Required and nullable**: the key is always
    /// present and is `null` when the list has no description. Smithy expresses
    /// neither half natively, so `spec/smithy-build.json` adds both through
    /// `jsonAdd`, as it does for `Todolist.color`.
    public let description: String?
    public let id: Int
    public let title: String
    public let url: String

    public init(
        appUrl: String,
        completed: Bool,
        completedRatio: String,
        description: String?,
        id: Int,
        title: String,
        url: String
    ) {
        self.appUrl = appUrl
        self.completed = completed
        self.completedRatio = completedRatio
        self.description = description
        self.id = id
        self.title = title
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.completed = try container.decode(Bool.self, forKey: "completed")
        self.completedRatio = try container.decode(String.self, forKey: "completedRatio")
        self.description = try container.decode(String?.self, forKey: "description")
        self.id = try container.decode(Int.self, forKey: "id")
        self.title = try container.decode(String.self, forKey: "title")
        self.url = try container.decode(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.completed, forKey: "completed")
        try container.encode(self.completedRatio, forKey: "completedRatio")
        try container.encode(self.description, forKey: "description")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.url, forKey: "url")
    }
}
