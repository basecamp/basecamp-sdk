// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ScheduleEntryRecurrence: Codable, Sendable {
    public let frequency: RecurrenceFrequency
    public var days: [Int32]?
    public var monthInterval: Int32?
    public var weekInstance: Int32?
    public var weekInterval: Int32?

    public init(
        frequency: RecurrenceFrequency,
        days: [Int32]? = nil,
        monthInterval: Int32? = nil,
        weekInstance: Int32? = nil,
        weekInterval: Int32? = nil
    ) {
        self.frequency = frequency
        self.days = days
        self.monthInterval = monthInterval
        self.weekInstance = weekInstance
        self.weekInterval = weekInterval
    }
}
