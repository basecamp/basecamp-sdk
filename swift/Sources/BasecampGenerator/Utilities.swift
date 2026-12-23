import Foundation

// MARK: - Query Item Emission

/// Emits the `queryItems.append(...)` line(s) for a single query parameter.
///
/// Array-typed params (e.g. `bucket_ids[]`) expand into one `URLQueryItem` per
/// element, keyed by the raw bracketed wire name, so URLComponents serializes
/// `bucket_ids[]=1&bucket_ids[]=2`. Scalars emit a single item; Int/Bool values
/// are stringified.
func queryItemAppendLines(_ q: QueryParam, accessor: String, indent: String) -> [String] {
    if q.swiftType.hasPrefix("[") {
        // URLQueryItem(value:) wants String?; stringify every non-String
        // element type ([Int], [Bool], [Double], …). Only [String] passes through.
        let elementValue = q.swiftType == "[String]" ? "item" : "String(item)"
        return [
            "\(indent)for item in \(accessor) {",
            "\(indent)    queryItems.append(URLQueryItem(name: \"\(q.wireName)\", value: \(elementValue)))",
            "\(indent)}",
        ]
    }
    if q.swiftType == "Int" || q.swiftType == "Bool" {
        return ["\(indent)queryItems.append(URLQueryItem(name: \"\(q.wireName)\", value: String(\(accessor))))"]
    }
    return ["\(indent)queryItems.append(URLQueryItem(name: \"\(q.wireName)\", value: \(accessor)))"]
}

// MARK: - Deprecation Doc Comments

/// Renders a deprecation `reason` as one or more `///` doc-comment lines (#406).
///
/// A reason can be sourced from a multi-line OpenAPI description; interpolating
/// it into a single `///` line would leave any continuation on an un-commented
/// source line and break compilation. Splitting on line boundaries and
/// prefixing every line with `///` keeps the emitted Swift valid for any reason.
/// `leader` precedes the first reason line (e.g. `"Deprecated: "` or
/// `"- Parameter foo: Deprecated: "`); continuation lines carry no leader.
func deprecationDocLines(reason: String, indent: String, leader: String = "Deprecated: ") -> [String] {
    // `\.isNewline`, not "\n": Swift reads "\r\n" as ONE Character, which a
    // "\n" separator never matches, so a CRLF reason stayed on one line and its
    // continuation escaped the `///` comment.
    let reasonLines = reason.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
    let first = reasonLines.first ?? ""
    var out = ["\(indent)/// \(leader)\(first)"]
    for line in reasonLines.dropFirst() {
        out.append(line.isEmpty ? "\(indent)///" : "\(indent)/// \(line)")
    }
    return out
}

/// A schema's or property's spec description as `///` lines, or none when it
/// has none. A deprecated one has none either: its description is the
/// deprecation notice, which `deprecationDocLines` already writes.
func specDocLines(_ schema: [String: Any], indent: String) -> [String] {
    guard schema["deprecated"] as? Bool != true, let description = schema["description"] as? String else { return [] }
    let text = description.trimmingCharacters(in: .whitespacesAndNewlines)
    return text.isEmpty ? [] : deprecationDocLines(reason: text, indent: indent, leader: "")
}

// MARK: - String Utilities

/// Converts a snake_case string to camelCase.
func toCamelCase(_ str: String) -> String {
    var result = ""
    var capitalizeNext = false
    for ch in str {
        if ch == "_" {
            capitalizeNext = true
        } else if capitalizeNext {
            result.append(ch.uppercased().first!)
            capitalizeNext = false
        } else {
            result.append(ch)
        }
    }
    return result
}

/// Capitalizes the first character.
func capitalize(_ str: String) -> String {
    guard let first = str.first else { return str }
    return first.uppercased() + str.dropFirst()
}

/// Lowercases the first character.
func lowercaseFirst(_ str: String) -> String {
    guard let first = str.first else { return str }
    return first.lowercased() + str.dropFirst()
}

/// Singularization for service/type names (PascalCase or lowercase).
func singularize(_ str: String) -> String {
    if str.hasSuffix("sses") { return String(str.dropLast(2)) }  // glasses → glass
    if str.hasSuffix("ss") { return str }                         // progress, access → unchanged
    if str.hasSuffix("ies") { return String(str.dropLast(3)) + "y" }
    if str.hasSuffix("ses") { return String(str.dropLast(2)) }
    if str.hasSuffix("s") { return String(str.dropLast(1)) }
    return str
}

/// Singularizes a snake_case string by singularizing only the last segment.
///
/// `"schedule_entries"` → `"schedule_entry"`, `"client_replies"` → `"client_reply"`
func singularizeSnakeCase(_ str: String) -> String {
    guard let lastUnderscore = str.lastIndex(of: "_") else {
        return singularize(str)
    }
    let prefix = str[str.startIndex...lastUnderscore]
    let suffix = singularize(String(str[str.index(after: lastUnderscore)...]))
    return prefix + suffix
}

/// Converts PascalCase to kebab-case.
func toKebabCase(_ str: String) -> String {
    var result = ""
    for (i, ch) in str.enumerated() {
        if ch.isUppercase {
            if i > 0 {
                result.append("-")
            }
            result.append(ch.lowercased())
        } else {
            result.append(ch)
        }
    }
    return result
}

/// Converts a snake_case or camelCase name to a human-readable description.
func toHumanReadable(_ str: String) -> String {
    if str.hasSuffix("Id") {
        let base = String(str.dropLast(2))
        let spaced = base.replacingOccurrences(
            of: "([a-z])([A-Z])", with: "$1 $2",
            options: .regularExpression
        ).lowercased()
        return spaced + " ID"
    }
    return str
        .replacingOccurrences(of: "_", with: " ")
        .replacingOccurrences(
            of: "([a-z])([A-Z])", with: "$1 $2",
            options: .regularExpression
        )
        .lowercased()
}

/// Resolves a $ref string to the schema name (last path component).
func resolveRef(_ ref: String) -> String {
    ref.split(separator: "/").last.map(String.init) ?? ""
}

/// Strips `/{accountId}` prefix from an OpenAPI path.
func convertPath(_ path: String) -> String {
    if path.hasPrefix("/{accountId}") {
        return String(path.dropFirst("/{accountId}".count))
    }
    return path
}

private let resourceTypeOverrides: [String: String] = [
    "SpotlightRecording": "recording",
    "UnspotlightRecording": "recording",
    "MoveRecordingToVault": "recording",
    "MoveRecording": "recording",
    "CopyRecording": "recording",
    "UpdateHillChartSettings": "hill_chart",
    // The whole family reports "bookmark"; the inferred "my_bookmark" would
    // split the list operation into its own telemetry category.
    "ListMyBookmarks": "bookmark",
    // "Poll" is not a verb pattern, so inference falls through to the generic
    // "resource"; the feed's rows are feed events, the inbox's are inbox items.
    "PollEvents": "feed_event",
    "PollInbox": "inbox_item",
    // Creates and returns a Todo; the inferred "todoset_todo" would split
    // loose-to-do operations into their own telemetry category.
    "CreateTodosetTodo": "todo",
    "ListTodosetTodos": "todo",
    // "Destroy" is not a verb pattern, so inference falls through to the generic
    // "resource" and would split this delete away from the get/update siblings
    // that report "timesheet_entry".
    "DestroyTimesheetEntry": "timesheet_entry",
    // The whole family reports "project" (as the Go wrapper does); the inferred
    // "recent_project" would split the list operation into its own telemetry
    // category, and "Record" is not a verb pattern, so the visit would fall
    // through to the generic "resource".
    "ListRecentProjects": "project",
    "RecordProjectVisit": "project",
    "AssignCard": "card",
    // "Join" is not a verb pattern either; the join is project state.
    "JoinProject": "project",
    // "Snooze" is not a verb pattern either; it acts on the notifications.
    "SnoozeMyNotifications": "my_notification",
    // Client access is the client-side counterpart of UpdateProjectAccess, which
    // reports "project_access"; the inferred "project_client_access" would split
    // the pair. The enablement toggle is project state, as the Go wrapper reports.
    "UpdateProjectClientAccess": "project_access",
    "EnableProjectClients": "project",
    "DisableProjectClients": "project",
    // "Remove" is not a verb pattern, so inference falls through to the generic
    // "resource" and would split the removal from the upload, which reports
    // "project_wallpaper".
    "RemoveProjectWallpaper": "project_wallpaper",
    "RemoveProjectLogo": "project_logo",
]

/// Extracts the resource type from an operationId using verb patterns.
func extractResourceType(_ operationId: String) -> String {
    if let override = resourceTypeOverrides[operationId] {
        return override
    }
    for (prefix, _) in verbPatterns {
        if operationId.hasPrefix(prefix) {
            let remainder = String(operationId.dropFirst(prefix.count))
            if remainder.isEmpty { return "resource" }
            // Convert PascalCase to snake_case
            var snakeCase = ""
            for (i, ch) in remainder.enumerated() {
                if ch.isUppercase && i > 0 {
                    snakeCase.append("_")
                }
                snakeCase.append(ch.lowercased())
            }
            return singularizeSnakeCase(snakeCase)
        }
    }
    return "resource"
}

/// Converts an OpenAPI path to a Swift string interpolation.
///
/// `/{accountId}/buckets/{projectId}/todos/{todoId}.json`
/// → `"/buckets/\(projectId)/todos/\(todoId).json"`
func pathToSwiftInterpolation(_ path: String, stringParams: Set<String> = []) -> String {
    // First strip the accountId prefix
    let stripped = convertPath(path)
    // Replace {paramName} with \(paramName)
    var result = stripped
    let regex = try! NSRegularExpression(pattern: "\\{([^}]+)\\}")
    let matches = regex.matches(in: stripped, range: NSRange(stripped.startIndex..., in: stripped))
    for match in matches.reversed() {
        let range = Range(match.range, in: stripped)!
        let paramRange = Range(match.range(at: 1), in: stripped)!
        let rawName = String(stripped[paramRange])
        let paramName = toCamelCase(rawName)
        let expression = stringParams.contains(rawName) ? "pathSegment(\(paramName))" : paramName
        result.replaceSubrange(range, with: "\\(\(expression))")
    }
    return result
}

/// An operation description's first line, or its whole first sentence when the
/// spec wrapped that sentence onto the next line.
func summaryLine(_ description: String) -> String {
    let lines = description.components(separatedBy: "\n")
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .prefix { !$0.isEmpty }
    guard let first = lines.first else { return "" }
    guard lines.count > 1, !first.hasSuffix("."),
          lines[1].range(of: #"^[A-Z][a-z]*\s"#, options: .regularExpression) == nil else { return first }
    let paragraph = lines.joined(separator: " ")
    guard let end = paragraph.range(of: #"[.!?](?=\s)"#, options: .regularExpression) else { return paragraph }
    return String(paragraph[..<end.upperBound])
}
