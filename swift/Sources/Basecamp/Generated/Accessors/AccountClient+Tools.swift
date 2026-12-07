// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedPerson
@_exported import BasecampSharedRecordingBucket
@_exported import BasecampSharedRecordingParent
@_exported import BasecampSharedRecordingStatus

extension AccountClient {
    public var tools: ToolsService { service("tools") { ToolsService(accountClient: self) } }
}
