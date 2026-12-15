// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct UpdateGaugeNeedleRequest: Codable, Sendable {
    public let gaugeNeedle: GaugeNeedleUpdatePayload

    public init(gaugeNeedle: GaugeNeedleUpdatePayload) {
        self.gaugeNeedle = gaugeNeedle
    }
}
