// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore

extension AccountClient {
    public var myAssignments: MyAssignmentsService { service("myAssignments") { MyAssignmentsService(accountClient: self) } }
}
