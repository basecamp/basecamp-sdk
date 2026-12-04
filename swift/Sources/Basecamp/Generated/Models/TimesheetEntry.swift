// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct TimesheetEntry: Codable, Sendable {
    public let appUrl: String
    public let bucket: TodoBucket
    public let createdAt: Timestamp
    public let creator: Person
    public let id: Int
    public let inheritsStatus: Bool
    public let parent: RecordingParent
    public let status: RecordingStatus
    public let title: String
    public let type: String
    public let updatedAt: Timestamp
    public let url: String
    public let visibleToClients: Bool
    public var bookmarkUrl: String?
    public var date: CalendarDate?
    public var description: String?
    public var hours: String?
    public var person: Person?

    public init(
        appUrl: String,
        bucket: TodoBucket,
        createdAt: Timestamp,
        creator: Person,
        id: Int,
        inheritsStatus: Bool,
        parent: RecordingParent,
        status: RecordingStatus,
        title: String,
        type: String,
        updatedAt: Timestamp,
        url: String,
        visibleToClients: Bool,
        bookmarkUrl: String? = nil,
        date: CalendarDate? = nil,
        description: String? = nil,
        hours: String? = nil,
        person: Person? = nil
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.parent = parent
        self.status = status
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.bookmarkUrl = bookmarkUrl
        self.date = date
        self.description = description
        self.hours = hours
        self.person = person
    }
}
