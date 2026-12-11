import Foundation

// MARK: - URL resolver route table (SPEC §25)
//
// spec/resource-routes.json, the route table scripts/generate-resource-routes
// derives from openapi.json, emitted as Swift: the closed ResourceKind enum, the
// typed ResourceAddress, and the table URLResolution.swift matches against. No
// Swift code reads the JSON at runtime.
//
// The header carries the table's FNV-1a 64 fingerprint, which
// scripts/check-resource-routes.rb (make resource-routes-check) holds to the
// committed table: that gate runs where no Swift toolchain is, so it checks
// that this copy was emitted from the current table, and make
// swift-check-drift checks that it is what this emitter writes.

/// The path of the emitted table, relative to the generator's output directory.
let resourceRoutesFileName = "ResourceRoutes.swift"

/// The path of the emitted origin families, beside it.
let resourceOriginsFileName = "ResourceOrigins.swift"

/// The target the resolver and its routes live in, a composite over core alone.
let urlResolutionTargetName = "BasecampURLResolution"

struct ResourceRouteError: Error, CustomStringConvertible {
    let description: String
}

/// FNV-1a 64 over bytes. Not a security measure: it ties the emitted copy to the
/// table it was emitted from, against a forgotten regeneration.
func fnv1a64(_ data: Data) -> UInt64 {
    var hash: UInt64 = 0xcbf2_9ce4_8422_2325
    for byte in data {
        hash ^= UInt64(byte)
        hash = hash &* 0x0000_0100_0000_01b3
    }
    return hash
}

// The table holds route paths, kinds, operation ids and origins: printable
// ASCII with nothing a plain Swift string literal would need to escape.
private func plain(_ s: String) -> Bool {
    s.unicodeScalars.allSatisfy { $0.value >= 0x20 && $0.value < 0x7f && $0 != "\"" && $0 != "\\" }
}
private func literal(_ s: String) -> String { "\"\(s)\"" }

/// Renders spec/resource-routes.json's routes as Swift source. Anything it cannot
/// represent stops the run rather than dropping a kind.
func emitResourceRoutes(_ data: Data) throws -> String {
    guard let table = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          let kinds = table["kinds"] as? [[String: Any]]
    else {
        throw ResourceRouteError(description: "resource-routes.json: expected an object with kinds")
    }
    // A kind's case name, escaped where it is a Swift keyword.
    let keywords: Set<String> = [
        "as", "associatedtype", "break", "case", "catch", "class", "continue", "default", "defer", "deinit",
        "do", "else", "enum", "extension", "fallthrough", "false", "fileprivate", "for", "func", "guard", "if",
        "import", "in", "init", "inout", "internal", "is", "let", "nil", "open", "operator", "private",
        "protocol", "public", "repeat", "rethrows", "return", "self", "static", "struct", "subscript", "super",
        "switch", "throw", "throws", "true", "try", "typealias", "var", "where", "while",
    ]
    func caseName(_ kind: String) -> String {
        let name = lowercaseFirst(kind)
        return keywords.contains(name) ? "\u{60}\(name)\u{60}" : name
    }

    struct Kind {
        let name: String
        let caseName: String
        let operation: String
        let labels: [(name: String, isDate: Bool)]
        let paths: [String]
        let queryFilters: Bool
    }
    var parsed: [Kind] = []
    for entry in kinds {
        guard let name = entry["kind"] as? String, let operation = entry["operation"] as? String,
              let labels = entry["labels"] as? [[String: Any]], let paths = entry["paths"] as? [String],
              let queryFilters = entry["query_filters"] as? Bool,
              !name.isEmpty, name.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }), name.first!.isUppercase
        else {
            throw ResourceRouteError(description: "resource-routes.json: malformed kind \(entry)")
        }
        guard plain(operation), paths.allSatisfy(plain) else {
            throw ResourceRouteError(description: "resource-routes.json: \(name) has an operation or path a Swift string literal cannot hold as written")
        }
        var typed: [(String, Bool)] = []
        for label in labels {
            guard let labelName = label["name"] as? String, let type = label["type"] as? String,
                  type == "integer" || type == "date",
                  !labelName.isEmpty, labelName.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }),
                  labelName.first!.isLowercase
            else {
                throw ResourceRouteError(description: "resource-routes.json: \(name) has a label that is neither an integer nor a date: \(label)")
            }
            typed.append((labelName, type == "date"))
        }
        parsed.append(Kind(name: name, caseName: caseName(name), operation: operation, labels: typed, paths: paths,
                           queryFilters: queryFilters))
    }
    let fingerprint = String(fnv1a64(data), radix: 16)
    let padded = String(repeating: "0", count: 16 - fingerprint.count) + fingerprint

    var out = """
    // @generated from spec/resource-routes.json by BasecampGenerator \u{2014} do not edit
    // resource-routes.json fingerprint (FNV-1a 64): \(padded)
    //
    // The URL resolver's route table (SPEC.md §25) as Swift. The matcher is
    // URLResolution.swift; this file is data.

    /// A resource the URL resolver can address: one per modeled read operation
    /// (SPEC.md §25 "Model"). The raw value is the kind's name in the spec.
    public enum ResourceKind: String, Sendable, Hashable, CaseIterable {

    """
    for kind in parsed {
        out += "    /// Read by \u{60}\(kind.operation)\u{60}.\n"
        out += "    case \(kind.caseName) = \(literal(kind.name))\n"
    }
    out += """
    }

    /// A resolved resource's address, typed per kind: the read operation's
    /// labels (accountId excluded) as its associated values, named and ordered
    /// as the generated read method takes them, so a deep-link router switches
    /// on it and passes the values straight to the read.
    public enum ResourceAddress: Sendable, Hashable {

    """
    for kind in parsed {
        let values = kind.labels.map { "\($0.name): \($0.isDate ? "String" : "Int")" }.joined(separator: ", ")
        out += "    /// Read with \u{60}\(kind.operation)\u{60}\(kind.labels.contains { $0.isDate } ? "; the date is written YYYY-MM-DD" : "").\n"
        out += "    case \(kind.caseName)\(values.isEmpty ? "" : "(\(values))")\n"
    }
    out += """
    }

    extension ResourceRef {
        /// This reference's address, typed per kind.
        public var address: ResourceAddress {
            switch kind {

    """
    for kind in parsed {
        let values = kind.labels.enumerated().map { i, label in
            "\(label.name): \(label.isDate ? "dateParam" : "idParam")(at: \(i))"
        }.joined(separator: ", ")
        out += "        case .\(kind.caseName): return .\(kind.caseName)\(values.isEmpty ? "" : "(\(values))")\n"
    }
    out += """
            }
        }
    }

    let resourceRoutes: [ResourceRoute] = [

    """
    for kind in parsed {
        let labels = kind.labels.map { "ResourceLabel(name: \(literal($0.name)), isDate: \($0.isDate))" }.joined(separator: ", ")
        let paths = kind.paths.map(literal).joined(separator: ", ")
        out += "    ResourceRoute(\n"
        out += "        kind: .\(kind.caseName), operation: \(literal(kind.operation)),\n"
        out += "        labels: [\(labels)],\n"
        out += "        paths: [\(paths)],\n"
        out += "        queryFilters: \(kind.queryFilters)),\n"
    }
    out += "]\n"
    return out
}

/// Renders spec/resource-routes.json's origin families as Swift source: their
/// own file, in core, because a server-provided link is checked against them
/// (SPEC.md §24) as a URL being resolved is (§25).
func emitResourceOrigins(_ data: Data) throws -> String {
    guard let table = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          let families = table["origin_families"] as? [[String: Any]]
    else {
        throw ResourceRouteError(description: "resource-routes.json: expected an object with origin_families")
    }
    var out = """
    // @generated from spec/resource-routes.json by BasecampGenerator \u{2014} do not edit

    let resourceOriginFamilies: [[String]] = [

    """
    for family in families {
        guard let origins = family["origins"] as? [String], origins.allSatisfy(plain) else {
            throw ResourceRouteError(description: "resource-routes.json: malformed origin family \(family)")
        }
        out += "    [\(origins.map(literal).joined(separator: ", "))],\n"
    }
    out += "]\n"
    return out
}
