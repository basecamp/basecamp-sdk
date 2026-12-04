// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var googleDocuments: GoogleDocumentsService { service("googleDocuments") { GoogleDocumentsService(accountClient: self) } }
}
