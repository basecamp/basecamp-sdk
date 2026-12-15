// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedRecordingType

extension AccountClient {
    public var myAssignments: MyAssignmentsService { service("myAssignments") { MyAssignmentsService(accountClient: self) } }
}
