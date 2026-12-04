// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct WebhookEvent: Codable, Sendable {
    public var copy: WebhookCopy?
    public var createdAt: String?
    public var creator: Person?
    public var details: JSONValue?
    public var id: Int?
    public var kind: String?
    public var performedBy: Person?
    public var recording: Recording?

    public init(
        copy: WebhookCopy? = nil,
        createdAt: String? = nil,
        creator: Person? = nil,
        details: JSONValue? = nil,
        id: Int? = nil,
        kind: String? = nil,
        performedBy: Person? = nil,
        recording: Recording? = nil
    ) {
        self.copy = copy
        self.createdAt = createdAt
        self.creator = creator
        self.details = details
        self.id = id
        self.kind = kind
        self.performedBy = performedBy
        self.recording = recording
    }
}
