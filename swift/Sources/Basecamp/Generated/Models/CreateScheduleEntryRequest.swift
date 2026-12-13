// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRecurrenceSchedule
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct CreateScheduleEntryRequest: Codable, Sendable {
    public var allDay: Bool?
    public var description: String?
    public let endsAt: String
    public var highlighted: Bool?
    public var notify: Bool?
    public var participantIds: [Int]?
    public var recurrenceSchedule: ScheduleEntryRecurrence?
    public var recursUntil: String?
    public let startsAt: String
    public var status: String?
    public var subscriptions: [Int]?
    public let summary: String
    public var timeZoneName: String?
    public var url: String?
    public var visibleToClients: Bool?

    public init(
        allDay: Bool? = nil,
        description: String? = nil,
        endsAt: String,
        highlighted: Bool? = nil,
        notify: Bool? = nil,
        participantIds: [Int]? = nil,
        recurrenceSchedule: ScheduleEntryRecurrence? = nil,
        recursUntil: String? = nil,
        startsAt: String,
        status: String? = nil,
        subscriptions: [Int]? = nil,
        summary: String,
        timeZoneName: String? = nil,
        url: String? = nil,
        visibleToClients: Bool? = nil
    ) {
        self.allDay = allDay
        self.description = description
        self.endsAt = endsAt
        self.highlighted = highlighted
        self.notify = notify
        self.participantIds = participantIds
        self.recurrenceSchedule = recurrenceSchedule
        self.recursUntil = recursUntil
        self.startsAt = startsAt
        self.status = status
        self.subscriptions = subscriptions
        self.summary = summary
        self.timeZoneName = timeZoneName
        self.url = url
        self.visibleToClients = visibleToClients
    }
}
