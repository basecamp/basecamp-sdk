// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var cardSteps: CardStepsService { service("cardSteps") { CardStepsService(accountClient: self) } }
}
