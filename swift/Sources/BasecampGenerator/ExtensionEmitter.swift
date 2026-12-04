import Foundation

// MARK: - AccountClient Extension Emitter

/// Emits `AccountClient+Services.swift` with lazy service accessors.
func emitAccountClientExtension(services: [String: ServiceDefinition]) -> String {
    var lines: [String] = []

    lines.append("// @generated from OpenAPI spec \u{2014} do not edit directly")
    lines.append("import Foundation")
    lines.append("")
    lines.append("extension AccountClient {")

    // Sort services alphabetically for deterministic output
    for name in services.keys.sorted() {
        let service = services[name]!
        let propName = lowercaseFirst(name)
        // A service named for a Swift keyword (Internal -> `internal`) is
        // declared in backticks; callers still write `account.internal`,
        // since a keyword after a dot needs no escape.
        let declared = swiftReservedWords.contains(propName) ? "`\(propName)`" : propName
        lines.append("    public var \(declared): \(service.className) { service(\"\(propName)\") { \(service.className)(accountClient: self) } }")
    }

    lines.append("}")
    lines.append("")
    return lines.joined(separator: "\n")
}

/// Swift keywords that cannot name a declaration without backticks: those used
/// in declarations, statements and expressions (The Swift Programming
/// Language, "Lexical Structure").
private let swiftReservedWords: Set<String> = [
    "associatedtype", "class", "deinit", "enum", "extension",
    "fileprivate", "func", "import", "init", "inout", "internal", "let",
    "operator", "private", "precedencegroup", "protocol", "public", "rethrows",
    "static", "struct", "subscript", "typealias", "var",
    "break", "case", "catch", "continue", "default", "defer", "do", "else", "fallthrough",
    "for", "guard", "if", "in", "repeat", "return", "throw", "switch", "where", "while",
    "Any", "as", "await", "false", "is", "nil", "self", "Self", "super", "throws", "true", "try",
]
