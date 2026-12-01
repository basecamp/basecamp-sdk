// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct CampfireLineOriginal: Codable, Sendable {
    public let appUrl: String
    public let createdAt: String
    public let creator: Person
    public let id: Int
    public let status: String
    public let title: String
    public let type: String
    public let url: String
    public var attachments: [CampfireLineAttachment]?
    public var content: String?
    public var excerpt: String?
    public var plainTextContent: String?

    public init(
        appUrl: String,
        createdAt: String,
        creator: Person,
        id: Int,
        status: String,
        title: String,
        type: String,
        url: String,
        attachments: [CampfireLineAttachment]? = nil,
        content: String? = nil,
        excerpt: String? = nil,
        plainTextContent: String? = nil
    ) {
        self.appUrl = appUrl
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.status = status
        self.title = title
        self.type = type
        self.url = url
        self.attachments = attachments
        self.content = content
        self.excerpt = excerpt
        self.plainTextContent = plainTextContent
    }
}
