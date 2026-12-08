// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct EventDetails: Codable, Sendable {
    public var addedPersonIds: [Int]?
    public var notifiedRecipientIds: [Int]?
    public var removedPersonIds: [Int]?

    public init(addedPersonIds: [Int]? = nil, notifiedRecipientIds: [Int]? = nil, removedPersonIds: [Int]? = nil) {
        self.addedPersonIds = addedPersonIds
        self.notifiedRecipientIds = notifiedRecipientIds
        self.removedPersonIds = removedPersonIds
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.addedPersonIds = try container.decodeIfPresent([Int].self, forKey: "addedPersonIds")
        self.notifiedRecipientIds = try container.decodeIfPresent([Int].self, forKey: "notifiedRecipientIds")
        self.removedPersonIds = try container.decodeIfPresent([Int].self, forKey: "removedPersonIds")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.addedPersonIds, forKey: "addedPersonIds")
        try container.encodeIfPresent(self.notifiedRecipientIds, forKey: "notifiedRecipientIds")
        try container.encodeIfPresent(self.removedPersonIds, forKey: "removedPersonIds")
    }
}
