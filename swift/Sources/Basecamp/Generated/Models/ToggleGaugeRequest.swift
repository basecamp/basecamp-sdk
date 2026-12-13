// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct ToggleGaugeRequest: Codable, Sendable {
    public let gauge: GaugeTogglePayload

    public init(gauge: GaugeTogglePayload) {
        self.gauge = gauge
    }
}
