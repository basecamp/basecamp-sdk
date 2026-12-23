// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct CreateGaugeNeedleRequest: Codable, Sendable {
    public let gaugeNeedle: GaugeNeedlePayload
    /// Who to notify: "everyone", "default" (the project's existing
    /// subscribers), or "custom" (the people in `subscriptions`). Omit for
    /// nobody: bc3 defaults `notify` to "custom", which with no `subscriptions`
    /// notifies no one, and any unrecognized value (`Subscribers#find_subscribers`
    /// accepts exactly these three) falls through to nobody as well.
    public var notify: String?
    /// Array of people IDs to notify (only used when notify is "custom")
    public var subscriptions: [Int]?

    public init(gaugeNeedle: GaugeNeedlePayload, notify: String? = nil, subscriptions: [Int]? = nil) {
        self.gaugeNeedle = gaugeNeedle
        self.notify = notify
        self.subscriptions = subscriptions
    }
}
