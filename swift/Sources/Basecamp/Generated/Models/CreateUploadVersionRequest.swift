// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedEventDetails
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct CreateUploadVersionRequest: Codable, Sendable {
    public let attachableSgid: String
    /// Omit to keep the uploaded file's own name. Sending "" also keeps it.
    public var baseName: String?
    /// Presence-aware: omit to carry the previous version's description forward,
    /// send "" to clear it, send a value to set it.
    public var description: String?
    /// Who to notify: "default", "everyone", or "custom" (the people in subscriptions).
    ///
    /// Omit both this and subscriptions to notify nobody. A subscriptions array sent
    /// without notify is read as "custom".
    public var notify: String?
    /// People to notify about the replacement and subscribe to the upload.
    public var subscriptions: [Int]?

    public init(
        attachableSgid: String,
        baseName: String? = nil,
        description: String? = nil,
        notify: String? = nil,
        subscriptions: [Int]? = nil
    ) {
        self.attachableSgid = attachableSgid
        self.baseName = baseName
        self.description = description
        self.notify = notify
        self.subscriptions = subscriptions
    }
}
