import Foundation

/// The coding key of the generated models whose Codable is written out
/// (ModelEmitter's `emitExplicitCoding`): every model but a request body,
/// which keeps synthesized Codable. The key is the property's camelCase name,
/// as a string literal at each call site.
///
/// One key type in core rather than a `CodingKeys` enum per model, because
/// each enum brings its own `CodingKey`, `RawRepresentable`, `Hashable` and
/// description conformances, and their witness tables and metadata, into every
/// app that links the model: about 2 KB a model, and Swift keeps all of it.
/// The coder's `.convertFromSnakeCase` / `.convertToSnakeCase` still map the
/// name to and from the snake_case wire key, exactly as they did the enum's
/// raw value.
package struct WireKey: CodingKey, ExpressibleByStringLiteral, Sendable {
    package let stringValue: String

    package init(stringValue: String) {
        self.stringValue = stringValue
    }

    package init(stringLiteral value: String) {
        self.stringValue = value
    }

    package var intValue: Int? { nil }

    package init?(intValue: Int) {
        nil
    }
}
