// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct TodosetTodolist: Codable, Sendable {
    public let appUrl: String
    public let completed: Bool
    public let completedRatio: String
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

    enum CodingKeys: String, CodingKey {
        case appUrl
        case completed
        case completedRatio
        case description
        case id
        case title
        case url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.appUrl = try container.decode(String.self, forKey: .appUrl)
        self.completed = try container.decode(Bool.self, forKey: .completed)
        self.completedRatio = try container.decode(String.self, forKey: .completedRatio)
        self.description = try container.decode(String?.self, forKey: .description)
        self.id = try container.decode(Int.self, forKey: .id)
        self.title = try container.decode(String.self, forKey: .title)
        self.url = try container.decode(String.self, forKey: .url)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.appUrl, forKey: .appUrl)
        try container.encode(self.completed, forKey: .completed)
        try container.encode(self.completedRatio, forKey: .completedRatio)
        try container.encode(self.description, forKey: .description)
        try container.encode(self.id, forKey: .id)
        try container.encode(self.title, forKey: .title)
        try container.encode(self.url, forKey: .url)
    }
}
