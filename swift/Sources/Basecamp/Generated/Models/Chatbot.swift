// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCampfireLineOriginal
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket

public struct Chatbot: Codable, Sendable {
    public let createdAt: Date
    public let id: Int
    public let serviceName: String
    public let updatedAt: Date
    public var appUrl: String?
    /// Only present when the requester is an account administrator; possession of this URL is enough to command the bot.
    public var commandUrl: String?
    /// Only present when the requester is an account administrator; possession of this URL is enough to post lines as the bot.
    public var linesUrl: String?
    public var url: String?

    public init(
        createdAt: Date,
        id: Int,
        serviceName: String,
        updatedAt: Date,
        appUrl: String? = nil,
        commandUrl: String? = nil,
        linesUrl: String? = nil,
        url: String? = nil
    ) {
        self.createdAt = createdAt
        self.id = id
        self.serviceName = serviceName
        self.updatedAt = updatedAt
        self.appUrl = appUrl
        self.commandUrl = commandUrl
        self.linesUrl = linesUrl
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.serviceName = try container.decode(String.self, forKey: "serviceName")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.commandUrl = try container.decodeIfPresent(String.self, forKey: "commandUrl")
        self.linesUrl = try container.decodeIfPresent(String.self, forKey: "linesUrl")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.serviceName, forKey: "serviceName")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.commandUrl, forKey: "commandUrl")
        try container.encodeIfPresent(self.linesUrl, forKey: "linesUrl")
        try container.encodeIfPresent(self.url, forKey: "url")
    }
}
