// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct OutOfOffice: Codable, Sendable {
    public var backOnDate: CalendarDate?
    public var enabled: Bool?
    public var endDate: CalendarDate?
    public var ongoing: Bool?
    public var person: OutOfOfficePerson?
    public var startDate: CalendarDate?

    public init(
        backOnDate: CalendarDate? = nil,
        enabled: Bool? = nil,
        endDate: CalendarDate? = nil,
        ongoing: Bool? = nil,
        person: OutOfOfficePerson? = nil,
        startDate: CalendarDate? = nil
    ) {
        self.backOnDate = backOnDate
        self.enabled = enabled
        self.endDate = endDate
        self.ongoing = ongoing
        self.person = person
        self.startDate = startDate
    }
}
