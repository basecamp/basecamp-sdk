// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingParent
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct GetPersonProgressResponseContent: Codable, Sendable {
    public let events: [TimelineEvent]
    public let person: Person

    public init(events: [TimelineEvent], person: Person) {
        self.events = events
        self.person = person
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.events = try container.decode([TimelineEvent].self, forKey: "events")
        self.person = try container.decode(Person.self, forKey: "person")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.events, forKey: "events")
        try container.encode(self.person, forKey: "person")
    }
}
