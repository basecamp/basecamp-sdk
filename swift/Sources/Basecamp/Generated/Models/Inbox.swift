// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct Inbox: Codable, Sendable {
    public let appUrl: String
    public let bucket: TodoBucket
    public let createdAt: Timestamp
    public let creator: Person
    public let id: Int
    public let inheritsStatus: Bool
    public let status: RecordingStatus
    public let title: String
    public let type: String
    public let updatedAt: Timestamp
    public let url: String
    public let visibleToClients: Bool
    public var bookmarkUrl: String?
    public var forwardsCount: Int32?
    public var forwardsUrl: String?
    public var position: Int32?

    public init(
        appUrl: String,
        bucket: TodoBucket,
        createdAt: Timestamp,
        creator: Person,
        id: Int,
        inheritsStatus: Bool,
        status: RecordingStatus,
        title: String,
        type: String,
        updatedAt: Timestamp,
        url: String,
        visibleToClients: Bool,
        bookmarkUrl: String? = nil,
        forwardsCount: Int32? = nil,
        forwardsUrl: String? = nil,
        position: Int32? = nil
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
        self.forwardsCount = forwardsCount
        self.forwardsUrl = forwardsUrl
        self.position = position
    }
}
