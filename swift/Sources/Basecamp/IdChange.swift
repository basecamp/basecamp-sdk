// A clearable id in a request body.

/// How an update addresses an id it can clear, such as a message's category.
///
/// The member is an `IdChange?`: `nil` leaves the stored id unchanged,
/// ``to(_:)`` sets it, and ``clear`` removes it. An integer literal is that id,
/// so `categoryId: 42` is `categoryId: .to(42)`.
public enum IdChange: Sendable, Hashable {
    /// Remove the id. Sent as `""`, never as `null` (SPEC §18).
    case clear
    /// Set it to this id.
    case to(Int)
}

extension IdChange: ExpressibleByIntegerLiteral {
    public init(integerLiteral id: Int) {
        self = .to(id)
    }
}

extension IdChange: Codable {
    /// Reads back only what ``encode(to:)`` writes: an integer, or `""`.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let text = try? container.decode(String.self) {
            guard text.isEmpty else {
                throw DecodingError.dataCorruptedError(
                    in: container, debugDescription: "Expected an integer id or \"\", got \"\(text)\"")
            }
            self = .clear
        } else {
            self = .to(try container.decode(Int.self))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .clear: try container.encode("")
        case .to(let id): try container.encode(id)
        }
    }
}
