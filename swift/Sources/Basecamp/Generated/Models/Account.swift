// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct Account: Codable, Sendable {
    public let createdAt: Date
    public let id: Int
    public let name: String
    public let updatedAt: Date
    public var active: Bool?
    public var frozen: Bool?
    public var limits: AccountLimits?
    public var logo: AccountLogo?
    public var ownerName: String?
    public var paused: Bool?
    public var settings: AccountSettings?
    public var subscription: AccountSubscription?
    public var trial: Bool?
    public var trialEndsOn: CalendarDate?

    public init(
        createdAt: Date,
        id: Int,
        name: String,
        updatedAt: Date,
        active: Bool? = nil,
        frozen: Bool? = nil,
        limits: AccountLimits? = nil,
        logo: AccountLogo? = nil,
        ownerName: String? = nil,
        paused: Bool? = nil,
        settings: AccountSettings? = nil,
        subscription: AccountSubscription? = nil,
        trial: Bool? = nil,
        trialEndsOn: CalendarDate? = nil
    ) {
        self.createdAt = createdAt
        self.id = id
        self.name = name
        self.updatedAt = updatedAt
        self.active = active
        self.frozen = frozen
        self.limits = limits
        self.logo = logo
        self.ownerName = ownerName
        self.paused = paused
        self.settings = settings
        self.subscription = subscription
        self.trial = trial
        self.trialEndsOn = trialEndsOn
    }

    enum CodingKeys: String, CodingKey {
        case createdAt
        case id
        case name
        case updatedAt
        case active
        case frozen
        case limits
        case logo
        case ownerName
        case paused
        case settings
        case subscription
        case trial
        case trialEndsOn
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.createdAt = try container.decodeWireInstant(forKey: .createdAt)
        self.id = try container.decode(Int.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.updatedAt = try container.decodeWireInstant(forKey: .updatedAt)
        self.active = try container.decodeIfPresent(Bool.self, forKey: .active)
        self.frozen = try container.decodeIfPresent(Bool.self, forKey: .frozen)
        self.limits = try container.decodeIfPresent(AccountLimits.self, forKey: .limits)
        self.logo = try container.decodeIfPresent(AccountLogo.self, forKey: .logo)
        self.ownerName = try container.decodeIfPresent(String.self, forKey: .ownerName)
        self.paused = try container.decodeIfPresent(Bool.self, forKey: .paused)
        self.settings = try container.decodeIfPresent(AccountSettings.self, forKey: .settings)
        self.subscription = try container.decodeIfPresent(AccountSubscription.self, forKey: .subscription)
        self.trial = try container.decodeIfPresent(Bool.self, forKey: .trial)
        self.trialEndsOn = try container.decodeIfPresent(CalendarDate.self, forKey: .trialEndsOn)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeWireInstant(self.createdAt, forKey: .createdAt)
        try container.encode(self.id, forKey: .id)
        try container.encode(self.name, forKey: .name)
        try container.encodeWireInstant(self.updatedAt, forKey: .updatedAt)
        try container.encodeIfPresent(self.active, forKey: .active)
        try container.encodeIfPresent(self.frozen, forKey: .frozen)
        try container.encodeIfPresent(self.limits, forKey: .limits)
        try container.encodeIfPresent(self.logo, forKey: .logo)
        try container.encodeIfPresent(self.ownerName, forKey: .ownerName)
        try container.encodeIfPresent(self.paused, forKey: .paused)
        try container.encodeIfPresent(self.settings, forKey: .settings)
        try container.encodeIfPresent(self.subscription, forKey: .subscription)
        try container.encodeIfPresent(self.trial, forKey: .trial)
        try container.encodeIfPresent(self.trialEndsOn, forKey: .trialEndsOn)
    }
}
