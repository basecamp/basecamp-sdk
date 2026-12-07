// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedRichTextAttachment

extension AccountClient {
    public var myNotes: MyNotesService { service("myNotes") { MyNotesService(accountClient: self) } }
}
