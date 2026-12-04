// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct UploadVersion: Codable, Sendable {
    public let action: String
    public let createdAt: String
    public let creator: Person
    public let id: Int
    public let recordingId: Int
    public var boostsCount: Int32?
    public var boostsUrl: String?
    public var details: EventDetails?
    public var upload: UploadVersionFile?

    public init(
        action: String,
        createdAt: String,
        creator: Person,
        id: Int,
        recordingId: Int,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        details: EventDetails? = nil,
        upload: UploadVersionFile? = nil
    ) {
        self.action = action
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.recordingId = recordingId
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.details = details
        self.upload = upload
    }
}
