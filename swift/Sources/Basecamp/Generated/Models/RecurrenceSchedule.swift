// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct RecurrenceSchedule: Codable, Sendable {
    public let frequency: RecurrenceFrequency
    public let hour: Int32
    public let minute: Int32
    public let startDate: CalendarDate
    public var days: [Int32]?
    public var duration: Int32?
    public var endDate: CalendarDate?
    public var monthInterval: Int32?
    public var weekInstance: Int32?
    public var weekInterval: Int32?

    public init(
        frequency: RecurrenceFrequency,
        hour: Int32,
        minute: Int32,
        startDate: CalendarDate,
        days: [Int32]? = nil,
        duration: Int32? = nil,
        endDate: CalendarDate? = nil,
        monthInterval: Int32? = nil,
        weekInstance: Int32? = nil,
        weekInterval: Int32? = nil
    ) {
        self.frequency = frequency
        self.hour = hour
        self.minute = minute
        self.startDate = startDate
        self.days = days
        self.duration = duration
        self.endDate = endDate
        self.monthInterval = monthInterval
        self.weekInstance = weekInstance
        self.weekInterval = weekInterval
    }
}
