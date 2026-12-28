import Foundation

// MARK: - Parsed Operation

struct ParsedOperation {
    let operationId: String
    let methodName: String
    let httpMethod: String
    let path: String
    let description: String
    let tag: String
    let pathParams: [PathParam]
    let queryParams: [QueryParam]
    let bodySchemaRef: String?
    let bodyProperties: [BodyProperty]
    let bodyRequired: Bool
    let bodyContentType: BodyContentType?
    let responseSchemaRef: String?
    let returnsArray: Bool
    let returnsVoid: Bool
    let isMutation: Bool
    let resourceType: String
    let hasPagination: Bool
    let paginationKey: String?
    /// Marked x-basecamp-visibility: internal (SPEC.md section 5, "Internal Operations").
    let isInternal: Bool
    /// x-basecamp-link-action (SPEC §24): the operation also gets a link
    /// sibling. Defaulted so a memberwise construction that predates links
    /// still compiles.
    var linkAction: LinkAction? = nil
    /// Marked x-basecamp-empty-answer: may succeed with no body, and returns
    /// nil then.
    var mayBeEmpty: Bool = false
    /// x-basecamp-write-semantics (SPEC §18, Explicit Clears): the body
    /// members, by wire name, the generated method sends cleared when the
    /// caller leaves them unset, and the source member each one takes its
    /// value from instead, when that source is set. Defaulted so a memberwise
    /// construction that predates them still compiles.
    var explicitClears: [String] = []
    var explicitClearDefaults: [String: String] = [:]
}

struct PathParam {
    let name: String
    let swiftType: String
    let description: String?
}

struct QueryParam {
    /// Public identifier source (trailing `[]` stripped from the wire name).
    let name: String
    /// Raw OpenAPI parameter name, used verbatim as the URLQueryItem name.
    let wireName: String
    let swiftType: String
    let required: Bool
    let description: String?
    let deprecated: Bool
    /// Normalized deprecation reason (see scripts/check-deprecation-parity).
    let deprecationReason: String?
}

struct BodyProperty {
    let name: String
    let swiftType: String
    let required: Bool
    let description: String?
    let isRef: Bool
    /// The member schema's own `type` (`string`, `array`, `boolean`, …), nil
    /// for a `$ref`. An explicit clear is spelled from it.
    var schemaType: String? = nil
}

enum BodyContentType: Equatable {
    case json
    case octetStream
    case multipartFormData(fieldName: String)
}

// MARK: - Parser

/// Parses all operations from the OpenAPI spec.
/// Discovery is total (`operationsOf` reads a path item by excluding its closed
/// set of non-operation fields). `emittableVerbs` bounds what this generator can
/// RENDER and comes from the one declaration every SDK generator reads; an
/// operation on any other verb stops the run by name rather than disappearing
/// from the client, which is the failure basecamp-sdk#925 closed.
func parseAllOperations(
    spec: [String: Any], emittableVerbs: [String]
) -> (operations: [ParsedOperation], schemas: [String: Any]) {
    let paths = spec["paths"] as? [String: Any] ?? [:]
    let components = spec["components"] as? [String: Any] ?? [:]
    let schemas = components["schemas"] as? [String: Any] ?? [:]

    var operations: [ParsedOperation] = []

    for path in paths.keys.sorted() {
        // `operationsOf` validates the path item itself — a malformed one is a
        // generation error, not an entry to step over. Guarding here with a
        // `continue` would silently drop it in the one walker that is supposed
        // to be total.
        for (method, operation) in operationsOf(
            path: path, pathItem: paths[path]!, order: emittableVerbs, emittable: emittableVerbs
        ) {
            guard let parsed = parseOperation(
                path: path, method: method, operation: operation, schemas: schemas
            ) else {
                let opId = operation["operationId"] as? String ?? "\(method.uppercased()) \(path)"
                print("  skipped: \(opId) (unhandled request body content type)")
                continue
            }
            operations.append(parsed)
        }
    }

    return (operations, schemas)
}

/// Parses a single operation. Returns nil if the operation has a request body
/// with an unhandled content type, since the generator cannot produce a correct
/// method signature for it. Handled types: JSON, octet-stream, multipart/form-data.
func parseOperation(
    path: String, method: String, operation: [String: Any], schemas: [String: Any]
) -> ParsedOperation? {
    let operationId = operation["operationId"] as! String
    let httpMethod = method.uppercased()
    let methodName = extractMethodName(operationId)
    let desc = (operation["description"] as? String)
        ?? (operation["summary"] as? String)
        ?? "\(methodName) operation"
    let tags = operation["tags"] as? [String] ?? []
    let tag = tags.first ?? "Untagged"

    // Path parameters
    let parameters = operation["parameters"] as? [[String: Any]] ?? []
    let pathParams: [PathParam] = parameters
        .filter { ($0["in"] as? String) == "path" && ($0["name"] as? String) != "accountId" }
        .map { param in
            let name = param["name"] as! String
            let schema = param["schema"] as? [String: Any] ?? [:]
            let type = (schema["type"] as? String) == "integer" ? "Int" : "String"
            return PathParam(
                name: toCamelCase(name),
                swiftType: type,
                description: param["description"] as? String
            )
        }

    // Query parameters
    let queryParams: [QueryParam] = parameters
        .filter { ($0["in"] as? String) == "query" }
        .map { param in
            let wireName = param["name"] as! String
            // Bracketed array wire names (e.g. `bucket_ids[]`) carry `[]` only on
            // the wire key; the public identifier strips it.
            let name = wireName.hasSuffix("[]") ? String(wireName.dropLast(2)) : wireName
            let schema = param["schema"] as? [String: Any] ?? [:]
            let type = mapQueryParamType(schema)
            return QueryParam(
                name: name,
                wireName: wireName,
                swiftType: type,
                required: param["required"] as? Bool ?? false,
                description: param["description"] as? String,
                deprecated: (param["deprecated"] as? Bool) ?? (schema["deprecated"] as? Bool) ?? false,
                deprecationReason: (param["x-deprecated-reason"] as? String) ?? (schema["x-deprecated-reason"] as? String)
            )
        }

    // Request body
    var bodySchemaRef: String?
    var bodyProperties: [BodyProperty] = []
    var bodyRequired = false
    var bodyContentType: BodyContentType?

    if let requestBody = operation["requestBody"] as? [String: Any],
       let content = requestBody["content"] as? [String: Any] {
        bodyRequired = requestBody["required"] as? Bool ?? false

        if let jsonContent = content["application/json"] as? [String: Any],
           let schema = jsonContent["schema"] as? [String: Any] {
            bodyContentType = .json
            if let ref = schema["$ref"] as? String {
                bodySchemaRef = resolveRef(ref)
                bodyProperties = extractBodyProperties(schemaName: bodySchemaRef!, schemas: schemas)
            }
        } else if content["application/octet-stream"] != nil {
            bodyContentType = .octetStream
        } else if content["multipart/form-data"] != nil {
            // Read the field name from the x-basecamp-multipart extension
            // on the operation (not on the requestBody).
            let multipartExt = operation["x-basecamp-multipart"] as? [String: Any]
            let fieldName = multipartExt?["field"] as? String ?? "file"
            bodyContentType = .multipartFormData(fieldName: fieldName)
        } else {
            // Unhandled body content type — skip rather than generate
            // a method with no body parameter.
            return nil
        }
    }

    // Response
    var responseSchemaRef: String?
    var returnsArray = false
    let responses = operation["responses"] as? [String: Any] ?? [:]
    let successResponse = (responses["200"] ?? responses["201"]) as? [String: Any]

    if let content = successResponse?["content"] as? [String: Any],
       let jsonContent = content["application/json"] as? [String: Any],
       let schema = jsonContent["schema"] as? [String: Any] {
        if let ref = schema["$ref"] as? String {
            responseSchemaRef = resolveRef(ref)
            // Check if referenced schema is an array type
            if let resolved = schemas[responseSchemaRef!] as? [String: Any],
               (resolved["type"] as? String) == "array" {
                returnsArray = true
            }
        }
        if (schema["type"] as? String) == "array" {
            returnsArray = true
        }
    }

    let returnsVoid = isVoidResponse(responses)
    let isMutation = httpMethod != "GET"
    let resourceType = extractResourceType(operationId)
    // Auto-pagination is the "link" style alone. The generated method follows
    // Link: rel="next" and flattens the whole walk into one array, which is right
    // when the only thing a page carries is more items.
    //
    // The "cursor" style (the event feed's PollEvents/PollInbox) is declared so
    // the catalogue and behavior model describe the operation honestly, and
    // deliberately generates no auto-pagination: each call returns ONE page
    // carrying its own opaque `position`, which is the durable checkpoint a
    // consumer persists after accepting that page. Flattening the walk would
    // swallow every intermediate position and leave a crashed consumer with
    // nothing to resume from.
    // Presence is tested before the object cast on purpose: `as? [String: Any]`
    // answers nil for a trait that is present but not an object, which would
    // skip the refusal below and ship the operation as silently unpaginated —
    // the one failure mode this check exists to remove. A literal null reads as
    // absent, matching the other five generators.
    let paginationValue = operation["x-basecamp-pagination"]
    let paginationDeclared = paginationValue != nil && !(paginationValue is NSNull)
    let paginationExt = paginationValue as? [String: Any]
    let paginationStyle = paginationExt?["style"] as? String
    // Only "link" and "cursor" are implemented. Anything else — a typo, or the
    // "page" style the trait used to advertise — must fail loudly: read as "not
    // paginated" it would silently ship a method that never walks.
    if paginationDeclared, paginationStyle != "link", paginationStyle != "cursor" {
        fatalError("\(operationId): unsupported pagination style \(paginationStyle ?? "nil") (expected \"link\" or \"cursor\")")
    }
    let hasPagination = paginationStyle == "link"
    // Any visibility but "internal" is refused rather than read as public: a
    // typo must not publish an operation.
    let isInternal: Bool
    if let visibility = operation["x-basecamp-visibility"] {
        guard (visibility as? String) == "internal" else {
            fatalError("\(operationId): x-basecamp-visibility must be \"internal\" or absent, got \(visibility)")
        }
        isInternal = true
    } else {
        isInternal = false
    }
    // Link-style only: getEntityTypeName unwraps an envelope whenever the key is
    // set and ServiceEmitter calls it without checking hasPagination, so a cursor
    // operation would take the item type as its public return type.
    let paginationKey = paginationStyle == "link" ? paginationExt?["key"] as? String : nil
    let writeSemantics = parseWriteSemantics(operation, operationId: operationId)

    // Note: wrapped pagination (paginationKey != nil) does NOT force returnsArray.
    // The response is an object with a paginated array inside — handled separately
    // by isWrappedPaginated in the emitter.

    return ParsedOperation(
        operationId: operationId,
        methodName: methodName,
        httpMethod: httpMethod,
        path: path,
        description: desc,
        tag: tag,
        pathParams: pathParams,
        queryParams: queryParams,
        bodySchemaRef: bodySchemaRef,
        bodyProperties: bodyProperties,
        bodyRequired: bodyRequired,
        bodyContentType: bodyContentType,
        responseSchemaRef: responseSchemaRef,
        returnsArray: returnsArray,
        returnsVoid: returnsVoid,
        isMutation: isMutation,
        resourceType: resourceType,
        hasPagination: hasPagination,
        paginationKey: paginationKey,
        isInternal: isInternal,
        linkAction: parseLinkAction(operation, operationId: operationId),
        mayBeEmpty: operation["x-basecamp-empty-answer"] != nil,
        explicitClears: writeSemantics.explicitClears,
        explicitClearDefaults: writeSemantics.explicitClearDefaults
    )
}

// MARK: - Helpers

private func isVoidResponse(_ responses: [String: Any]) -> Bool {
    let successResponse = (responses["200"] ?? responses["201"] ?? responses["204"]) as? [String: Any]
    guard let resp = successResponse else { return true }
    guard let content = resp["content"] as? [String: Any] else { return true }
    return content["application/json"] == nil
}

private func extractBodyProperties(schemaName: String, schemas: [String: Any]) -> [BodyProperty] {
    guard let schema = schemas[schemaName] as? [String: Any] else { return [] }
    guard let properties = schema["properties"] as? [String: Any] else { return [] }
    let requiredFields = schema["required"] as? [String] ?? []

    return properties.keys.sorted().compactMap { propName in
        guard let propSchema = properties[propName] as? [String: Any] else { return nil }
        // A request body's dates are the strings the caller writes, as in
        // emitRequestModel (see schemaToSwiftType's `typedDates`).
        let swiftType = requestMemberSwiftType(
            propSchema, at: "\(schemaName).\(propName)", required: requiredFields.contains(propName))
        let isRef = propSchema["$ref"] != nil
            || ((propSchema["type"] as? String) == "array" && (propSchema["items"] as? [String: Any])?["$ref"] != nil)
        return BodyProperty(
            name: propName,
            swiftType: swiftType,
            required: requiredFields.contains(propName),
            description: propSchema["description"] as? String,
            isRef: isRef,
            schemaType: propSchema["type"] as? String
        )
    }
}

private func mapQueryParamType(_ schema: [String: Any]) -> String {
    let type = schema["type"] as? String ?? "string"
    switch type {
    case "integer": return "Int"
    case "boolean": return "Bool"
    case "number": return "Double"
    case "array":
        let items = schema["items"] as? [String: Any] ?? [:]
        return "[\(mapQueryParamType(items))]"
    default: return "String"
    }
}
