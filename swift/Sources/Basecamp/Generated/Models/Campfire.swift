// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct Campfire: Codable, Sendable {
    public let appUrl: String
    public let bucket: TodoBucket
    public let createdAt: String
    public let creator: Person
    public let id: Int
    public let inheritsStatus: Bool
    public let status: String
    public let title: String
    public let type: String
    public let updatedAt: String
    public let url: String
    public let visibleToClients: Bool
    public var bookmarkUrl: String?
    public var filesUrl: String?
    public var linesUrl: String?
    public var position: Int32?
    public var subscriptionUrl: String?
    public var topic: String?

    public init(
        appUrl: String,
        bucket: TodoBucket,
        createdAt: String,
        creator: Person,
        id: Int,
        inheritsStatus: Bool,
        status: String,
        title: String,
        type: String,
        updatedAt: String,
        url: String,
        visibleToClients: Bool,
        bookmarkUrl: String? = nil,
        filesUrl: String? = nil,
        linesUrl: String? = nil,
        position: Int32? = nil,
        subscriptionUrl: String? = nil,
        topic: String? = nil
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.status = status
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.bookmarkUrl = bookmarkUrl
        self.filesUrl = filesUrl
        self.linesUrl = linesUrl
        self.position = position
        self.subscriptionUrl = subscriptionUrl
        self.topic = topic
    }
}
