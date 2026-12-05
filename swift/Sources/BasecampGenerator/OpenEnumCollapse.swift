import Foundation

/// The document with every component open enum read back as one enum
/// (SPEC.md §10, Open Enums).
///
/// openapi.json writes an open enum as `anyOf: [{type, enum}, {type}]` beside
/// `x-basecamp-open-enum: true`, the form generators outside this repo decode a
/// new value with. This generator reads the document through this collapse, so
/// its output does not depend on which form the document uses. The contract each
/// language's collapse meets is openapi-consumers/open-enum-collapse.json.
struct OpenEnumCollapseError: Error, CustomStringConvertible {
    let description: String
}

private let openEnumKey = "x-basecamp-open-enum"

func collapseOpenEnums(_ spec: [String: Any]) throws -> [String: Any] {
    guard var components = spec["components"] as? [String: Any],
          let schemas = components["schemas"] as? [String: Any] else { return spec }
    var collapsed: [String: Any] = [:]
    for (name, schema) in schemas {
        collapsed[name] = try collapseOpenEnum(name: name, schema)
    }
    components["schemas"] = collapsed
    var out = spec
    out["components"] = components
    return out
}

func collapseOpenEnum(name: String, _ schema: Any) throws -> Any {
    guard let schema = schema as? [String: Any] else { return schema }
    guard isJSONTrue(schema[openEnumKey]) else {
        if isOpenEnumWrapper(schema["anyOf"]) {
            throw OpenEnumCollapseError(description: "\(name): anyOf [enum, string] without \(openEnumKey): true")
        }
        return schema
    }
    guard let anyOf = schema["anyOf"] else { return schema }
    guard schema["enum"] == nil, schema["type"] == nil, isOpenEnumWrapper(anyOf),
          let known = (anyOf as? [Any])?.first as? [String: Any] else {
        throw OpenEnumCollapseError(description:
            "\(name): \(openEnumKey) wrapper must be exactly anyOf [{type, enum}, {type}] of one type, with no type or enum beside it")
    }
    var out = schema
    out.removeValue(forKey: "anyOf")
    out["type"] = known["type"]
    out["enum"] = known["enum"]
    return out
}

/// Whether a `JSONSerialization` value is the JSON boolean `true`. A JSON `1`
/// bridges to `Bool` `true` in that tree (see `strictlyOpenEnumComponents`),
/// so this asks how the value serializes instead, which holds on Linux too.
private func isJSONTrue(_ value: Any?) -> Bool {
    guard let value, let data = try? JSONSerialization.data(withJSONObject: [value]) else { return false }
    return String(decoding: data, as: UTF8.self) == "[true]"
}

private func isOpenEnumWrapper(_ anyOf: Any?) -> Bool {
    guard let branches = anyOf as? [Any], branches.count == 2,
          let known = branches[0] as? [String: Any], let open = branches[1] as? [String: Any],
          let type = known["type"] as? String,
          let values = known["enum"] as? [Any], !values.isEmpty else { return false }
    return Set(known.keys) == ["type", "enum"] && Set(open.keys) == ["type"] && (open["type"] as? String) == type
}
