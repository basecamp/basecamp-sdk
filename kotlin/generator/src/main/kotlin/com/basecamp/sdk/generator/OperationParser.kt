package com.basecamp.sdk.generator

import kotlinx.serialization.json.*

/**
 * A parsed API operation with all the information needed for code generation.
 */
data class ParsedOperation(
    val operationId: String,
    val methodName: String,
    val httpMethod: String,
    val path: String,
    val description: String,
    val pathParams: List<PathParam>,
    val queryParams: List<QueryParam>,
    val bodySchemaRef: String?,
    val bodyProperties: List<BodyProperty>,
    val bodyRequired: Boolean,
    val bodyContentType: String?,
    val responseSchemaRef: String?,
    val returnsArray: Boolean,
    val returnsVoid: Boolean,
    val isMutation: Boolean,
    val resourceType: String,
    val hasPagination: Boolean,
    val paginationKey: String?,
    val multipartFieldName: String?,
    /** Marked x-basecamp-visibility: internal (SPEC.md section 5, "Internal Operations"). */
    val internal: Boolean = false,
    /**
     * The `x-basecamp-link-action` this operation carries (SPEC.md §24), or null.
     * Each one gets a `<method>ByLink` sibling that sends the operation to a
     * server-provided link of [LinkAction.kind] instead of an id-built path.
     */
    val linkAction: LinkAction? = null,
    /** Marked `x-basecamp-empty-answer`: may succeed with no body, and returns null then. */
    val mayBeEmpty: Boolean = false,
    /**
     * The body members the generated method sends as an explicit clear when
     * the caller leaves them unset (`x-basecamp-write-semantics.explicitClears`),
     * in wire names. The clear is spelled from the member's type: `""`, `[]`
     * or `false`.
     */
    val explicitClears: List<String> = emptyList(),
    /**
     * `x-basecamp-write-semantics.explicitClearDefaults`: an unset member in
     * [explicitClears] whose source member here is set is sent with the
     * source's value instead of the clear. Wire names, member to source.
     */
    val explicitClearDefaults: Map<String, String> = emptyMap(),
)

/** An operation's `x-basecamp-link-action`: the link kind it acts on and the path suffix every such link ends with. */
data class LinkAction(val kind: String, val pathSuffix: String)

data class PathParam(val name: String, val type: String, val description: String?)
data class QueryParam(
    val name: String,
    val type: String,
    val required: Boolean,
    val description: String?,
    val deprecated: Boolean = false,
    val deprecationReason: String? = null,
)

/** The SDK type of a clearable id (com.basecamp.sdk.IdChange): set to an id, or cleared. */
internal const val ID_CHANGE_TYPE = "IdChange"

data class BodyProperty(
    val name: String,
    val type: String,
    val required: Boolean,
    val description: String?,
    val formatHint: String?,
    /** x-basecamp-sensitive is a bearer member (see isRedactedMember). */
    val redacted: Boolean = false,
)

data class ServiceDefinition(
    val name: String,
    val className: String,
    val operations: MutableList<ParsedOperation>,
    val entityTypes: MutableSet<String>,
)

/**
 * Parses operations from the OpenAPI spec.
 */
class OperationParser(
    private val api: OpenApiParser,
    // Discovery is total (PathItems.operationsOf reads a path item by excluding
    // its closed set of non-operation fields). This bounds what the generator
    // can RENDER — each verb has an httpGet/httpPost/… behind it — and comes
    // from the one declaration every SDK generator reads. An operation on any
    // other verb stops the run by name rather than disappearing from the
    // client, which is the failure basecamp-sdk#925 closed.
    private val emittableVerbs: List<String>,
) {

    fun extractMethodName(operationId: String): String {
        METHOD_NAME_OVERRIDES[operationId]?.let { return it }

        for ((prefix, method) in VERB_PATTERNS) {
            if (operationId.startsWith(prefix)) {
                val remainder = operationId.removePrefix(prefix)
                if (remainder.isEmpty()) return method
                val resource = remainder[0].lowercase() + remainder.substring(1)
                if (resource.lowercase() in SIMPLE_RESOURCES) return method
                return if (method == "get") resource[0].lowercase() + resource.substring(1) else method + remainder
            }
        }

        return operationId[0].lowercase() + operationId.substring(1)
    }

    fun extractResourceType(operationId: String): String {
        RESOURCE_TYPE_OVERRIDES[operationId]?.let { return it }
        for ((prefix, _) in VERB_PATTERNS) {
            if (operationId.startsWith(prefix)) {
                val remainder = operationId.removePrefix(prefix)
                if (remainder.isEmpty()) return "resource"
                return remainder.toSnakeCase().singularize()
            }
        }
        return "resource"
    }

    fun parseOperation(path: String, method: String, operation: JsonObject): ParsedOperation {
        val httpMethod = method.uppercase()
        val operationId = operation["operationId"]!!.jsonPrimitive.content
        val methodName = extractMethodName(operationId)
        val description = operation["description"]?.jsonPrimitive?.content
            ?: operation["summary"]?.jsonPrimitive?.content
            ?: "$methodName operation"

        // Path parameters (skip accountId)
        val pathParams = (operation["parameters"]?.jsonArray ?: emptyList())
            .map { it.jsonObject }
            .filter { it["in"]!!.jsonPrimitive.content == "path" && it["name"]!!.jsonPrimitive.content != "accountId" }
            .map { param ->
                val name = param["name"]!!.jsonPrimitive.content
                val schema = param["schema"]!!.jsonObject
                val type = when (schema["type"]?.jsonPrimitive?.content) {
                    "integer" -> "Long"
                    else -> "String"
                }
                PathParam(name, type, param["description"]?.jsonPrimitive?.content)
            }

        // Query parameters
        val queryParams = (operation["parameters"]?.jsonArray ?: emptyList())
            .map { it.jsonObject }
            .filter { it["in"]!!.jsonPrimitive.content == "query" }
            .map { param ->
                val name = param["name"]!!.jsonPrimitive.content
                val schema = param["schema"]!!.jsonObject
                val type = when (schema["type"]?.jsonPrimitive?.content) {
                    "integer" -> "Long"
                    "boolean" -> "Boolean"
                    "array" -> {
                        val itemType = when (schema["items"]?.jsonObject?.get("type")?.jsonPrimitive?.content) {
                            "integer" -> "Long"
                            "boolean" -> "Boolean"
                            else -> "String"
                        }
                        "List<$itemType>"
                    }
                    else -> "String"
                }
                val deprecated = (param["deprecated"]?.jsonPrimitive?.booleanOrNull ?: false) ||
                    (schema["deprecated"]?.jsonPrimitive?.booleanOrNull ?: false)
                val deprecationReason = param["x-deprecated-reason"]?.jsonPrimitive?.content
                    ?: schema["x-deprecated-reason"]?.jsonPrimitive?.content
                QueryParam(
                    name,
                    type,
                    param["required"]?.jsonPrimitive?.boolean ?: false,
                    param["description"]?.jsonPrimitive?.content,
                    deprecated,
                    deprecationReason,
                )
            }

        // Request body
        var bodySchemaRef: String? = null
        var bodyProperties = emptyList<BodyProperty>()
        var bodyRequired = false
        var bodyContentType: String? = null

        val requestBody = operation["requestBody"]?.jsonObject
        val jsonContent = requestBody?.get("content")?.jsonObject?.get("application/json")?.jsonObject
        val octetContent = requestBody?.get("content")?.jsonObject?.get("application/octet-stream")?.jsonObject
        val multipartContent = requestBody?.get("content")?.jsonObject?.get("multipart/form-data")?.jsonObject

        if (jsonContent != null) {
            val schema = jsonContent["schema"]!!.jsonObject
            bodyRequired = requestBody["required"]?.jsonPrimitive?.boolean ?: false
            bodyContentType = "json"
            val ref = schema["\$ref"]?.jsonPrimitive?.content
            if (ref != null) {
                bodySchemaRef = api.resolveRef(ref)
                bodyProperties = parseBodyProperties(bodySchemaRef)
            }
        } else if (octetContent != null) {
            bodyRequired = requestBody?.get("required")?.jsonPrimitive?.boolean ?: false
            bodyContentType = "octet-stream"
        } else if (multipartContent != null) {
            bodyRequired = requestBody?.get("required")?.jsonPrimitive?.boolean ?: false
            bodyContentType = "multipart"
        }

        // Response
        var responseSchemaRef: String? = null
        var returnsArray = false
        val responses = operation["responses"]?.jsonObject

        val successResponse = responses?.get("200")?.jsonObject ?: responses?.get("201")?.jsonObject
        val responseSchema = successResponse?.get("content")?.jsonObject
            ?.get("application/json")?.jsonObject
            ?.get("schema")?.jsonObject

        if (responseSchema != null) {
            val ref = responseSchema["\$ref"]?.jsonPrimitive?.content
            if (ref != null) {
                responseSchemaRef = api.resolveRef(ref)
                // Check if the referenced schema is an array type
                val resolvedSchema = api.getSchema(responseSchemaRef)
                if (resolvedSchema?.get("type")?.jsonPrimitive?.content == "array") {
                    returnsArray = true
                }
            }
            if (responseSchema["type"]?.jsonPrimitive?.content == "array") {
                returnsArray = true
            }
        }

        val returnsVoid = isVoidResponse(responses)
        val isMutation = httpMethod != "GET"
        val resourceType = extractResourceType(operationId)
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
        // `?.jsonObject` throws on JsonNull, which is not Kotlin null -- a literal
        // "x-basecamp-pagination": null would crash here where the other five
        // generators read it as unpaginated. Narrow to a real object first.
        //
        // Presence is tested BEFORE the cast, exactly as Swift does. Gating the
        // refusal on `as? JsonObject` answers null for a present-but-non-object
        // trait -- a bare "x-basecamp-pagination": "page" -- and skips the refusal
        // entirely, which is the silent pass this whole branch exists to close.
        // Absent and a literal null are unpaginated; anything else is declared,
        // and a declared trait that is not an object has no style to accept.
        val paginationValue = operation["x-basecamp-pagination"]
        val paginationDeclared = paginationValue != null && paginationValue !is JsonNull
        val paginationExtension = paginationValue as? JsonObject
        // A non-primitive `style` becomes null here and is refused by name below,
        // rather than throwing the confusing cast error `jsonPrimitive` would.
        val paginationStyle = (paginationExtension?.get("style") as? JsonPrimitive)?.contentOrNull
        // Only "link" and "cursor" are implemented. Anything else -- a typo, or
        // the "page" style the trait used to advertise -- must fail loudly: read
        // as "not paginated" it would silently ship a method that never walks.
        require(!paginationDeclared || paginationStyle in setOf("link", "cursor")) {
            "$operationId: unsupported pagination style $paginationStyle (expected \"link\" or \"cursor\")"
        }
        val hasPagination = paginationStyle == "link"
        // Link-style only. findUnderlyingEntitySchema unwraps an envelope whenever
        // the key is set, and OperationParser:315 calls it without checking
        // hasPagination -- so a cursor operation would be typed as the item under
        // its key instead of the envelope the wire actually sends.
        val paginationKey = if (paginationStyle == "link") {
            paginationExtension?.get("key")?.jsonPrimitive?.content
        } else {
            null
        }

        // Note: wrapped pagination (paginationKey != null) does NOT force returnsArray.
        // The response is an object with a paginated array inside — handled separately
        // by isWrappedPaginated in the emitter.

        val convertedPath = path.replace(Regex("^/\\{accountId}"), "")
        val multipartFieldName = operation["x-basecamp-multipart"]?.jsonObject?.get("field")?.jsonPrimitive?.content
        val linkAction = parseLinkAction(operationId, operation["x-basecamp-link-action"], queryParams, hasPagination)
        val (explicitClears, explicitClearDefaults) =
            parseExplicitClears(operationId, operation["x-basecamp-write-semantics"], bodyProperties, bodyContentType, bodySchemaRef)

        return ParsedOperation(
            operationId = operationId,
            methodName = methodName,
            httpMethod = httpMethod,
            path = convertedPath,
            description = description,
            pathParams = pathParams,
            queryParams = queryParams,
            bodySchemaRef = bodySchemaRef,
            bodyProperties = bodyProperties,
            bodyRequired = bodyRequired,
            bodyContentType = bodyContentType,
            responseSchemaRef = responseSchemaRef,
            returnsArray = returnsArray,
            returnsVoid = returnsVoid,
            isMutation = isMutation,
            resourceType = resourceType,
            hasPagination = hasPagination,
            paginationKey = paginationKey,
            multipartFieldName = multipartFieldName,
            internal = isInternal(operationId, operation),
            linkAction = linkAction,
            mayBeEmpty = "x-basecamp-empty-answer" in operation,
            explicitClears = explicitClears,
            explicitClearDefaults = explicitClearDefaults,
        )
    }

    /**
     * Reads `explicitClears` and `explicitClearDefaults` from an operation's
     * `x-basecamp-write-semantics`, refusing by name anything the body builder
     * could not honour: a member the request body lacks, a required member
     * (always sent, so never filled), a type with no clear spelling, or a
     * default whose source is missing or of another type. Absent fields read
     * as none.
     */
    private fun parseExplicitClears(
        operationId: String,
        value: JsonElement?,
        bodyProperties: List<BodyProperty>,
        bodyContentType: String?,
        bodySchemaRef: String?,
    ): Pair<List<String>, Map<String, String>> {
        if (value == null || value is JsonNull) return emptyList<String>() to emptyMap()
        val semantics = requireNotNull(value as? JsonObject) {
            "$operationId: x-basecamp-write-semantics must be an object, got $value"
        }
        val clearsValue = semantics["explicitClears"]
        val defaultsValue = semantics["explicitClearDefaults"]
        val clears = when (clearsValue) {
            null, JsonNull -> emptyList()
            else -> requireNotNull(clearsValue as? JsonArray) {
                "$operationId: explicitClears must be an array of member names, got $clearsValue"
            }.map {
                requireNotNull((it as? JsonPrimitive)?.takeIf { p -> p.isString }?.content) {
                    "$operationId: explicitClears must be an array of member names, got $clearsValue"
                }
            }
        }
        val defaults = when (defaultsValue) {
            null, JsonNull -> emptyMap()
            else -> requireNotNull(defaultsValue as? JsonObject) {
                "$operationId: explicitClearDefaults must be an object of member to source member, got $defaultsValue"
            }.mapValues { (field, source) ->
                requireNotNull((source as? JsonPrimitive)?.takeIf { it.isString }?.content) {
                    "$operationId: explicitClearDefaults.$field must name a source member, got $source"
                }
            }
        }
        if (clears.isEmpty() && defaults.isEmpty()) return clears to defaults
        require(bodyContentType == "json") {
            "$operationId: explicitClears needs a JSON request body to fill"
        }
        val byName = bodyProperties.associateBy { it.name }
        require(clears.toSet().size == clears.size) { "$operationId: explicitClears lists a member twice: $clears" }
        for (field in clears) {
            val prop = requireNotNull(byName[field]) {
                "$operationId: explicitClears names \"$field\", which the request body does not have"
            }
            require(!prop.required) {
                "$operationId: explicitClears names \"$field\", a required member, which is always sent"
            }
            // Spelled from the schema type, so the Kotlin type must come from
            // a declared string, boolean or array: a typeless member also maps
            // to String, and would otherwise be cleared as "" by accident.
            val schemaType = bodySchemaRef?.let { api.getSchema(it) }
                ?.get("properties")?.jsonObject?.get(field)?.jsonObject?.get("type")
                ?.let { (it as? JsonPrimitive)?.contentOrNull }
            val declared = when {
                prop.type == "String" -> schemaType == "string"
                prop.type == "Boolean" -> schemaType == "boolean"
                prop.type.startsWith("List<") -> schemaType == "array"
                else -> false
            }
            require(declared && explicitClearSpellable(prop.type)) {
                "$operationId: explicitClears names \"$field\" of type ${prop.type}, which has no clear spelling " +
                    "(only String, List and Boolean members can be cleared)"
            }
        }
        for ((field, source) in defaults) {
            require(field in clears) {
                "$operationId: explicitClearDefaults names \"$field\", which explicitClears does not list"
            }
            val sourceProp = requireNotNull(byName[source]) {
                "$operationId: explicitClearDefaults.$field names source \"$source\", which the request body does not have"
            }
            require(source != field) { "$operationId: explicitClearDefaults.$field names itself as its source" }
            require(sourceProp.type == byName.getValue(field).type) {
                "$operationId: explicitClearDefaults.$field (${byName.getValue(field).type}) names source " +
                    "\"$source\" of another type (${sourceProp.type})"
            }
        }
        return clears to defaults
    }

    /**
     * Reads `x-basecamp-link-action` (SPEC.md §24), refusing anything the link
     * sibling could not honour rather than emitting a sibling that sends the
     * wrong request. Presence is tested before the cast, as for pagination: a
     * present-but-malformed trait must fail by name, not read as "no action".
     *
     * - The link owns its query, so an operation that requires a query parameter has
     *   nowhere to put it. The sibling leaves out an optional one.
     * - A paginated operation would follow Link headers away from the link and
     *   flatten the walk; links name single resources, never lists.
     */
    private fun parseLinkAction(
        operationId: String,
        value: JsonElement?,
        queryParams: List<QueryParam>,
        hasPagination: Boolean,
    ): LinkAction? {
        if (value == null || value is JsonNull) return null
        val obj = value as? JsonObject
        val kind = (obj?.get("kind") as? JsonPrimitive)?.takeIf { it.isString }?.content
        val pathSuffix = (obj?.get("pathSuffix") as? JsonPrimitive)?.takeIf { it.isString }?.content
        require(kind != null && LINK_KIND_PATTERN.matches(kind)) {
            "$operationId: x-basecamp-link-action needs a kind naming a LinkKind, got $value"
        }
        require(pathSuffix != null && pathSuffix.isNotEmpty() && pathSuffix.split('/').none { it.isEmpty() }) {
            "$operationId: x-basecamp-link-action needs a pathSuffix of non-empty segments, got $value"
        }
        val required = queryParams.filter { it.required }
        require(required.isEmpty()) {
            "$operationId: a link action takes no required query parameter (the link owns its query), " +
                "but the operation declares ${required.joinToString { it.name }}"
        }
        require(!hasPagination) {
            "$operationId: a link action cannot be a paginated operation"
        }
        return LinkAction(kind, pathSuffix)
    }

    private fun explicitClearSpellable(type: String): Boolean =
        type == "String" || type == "Boolean" || type.startsWith("List<")

    private fun parseBodyProperties(schemaRef: String): List<BodyProperty> {
        val schema = api.getSchema(schemaRef) ?: return emptyList()
        val properties = schema["properties"]?.jsonObject ?: return emptyList()
        val required = schema["required"]?.jsonArray?.map { it.jsonPrimitive.content } ?: emptyList()

        return properties.entries.map { (name, prop) ->
            val propObj = prop.jsonObject
            val type = clearableType("$schemaRef.$name", propObj, api.schemaToKotlinType(propObj), name in required)
            val desc = propObj["description"]?.jsonPrimitive?.content
            val goType = api.getGoType(propObj)
            val formatHint = when {
                goType == "types.Date" -> "YYYY-MM-DD"
                goType == "time.Time" || goType == "types.DateTime" -> "ISO 8601"
                propObj["format"]?.jsonPrimitive?.content == "date" -> "YYYY-MM-DD"
                propObj["format"]?.jsonPrimitive?.content == "date-time" -> "ISO 8601"
                else -> null
            }
            BodyProperty(name, type, name in required, desc, formatHint, redacted = isRedactedMember(propObj))
        }
    }

    /**
     * The type of a member the caller can clear (`x-basecamp-clearable`,
     * SPEC.md §18): one that can say leave, set and clear. An int64 id becomes
     * the SDK's [ID_CHANGE_TYPE], since a `Long?` can't spell the `""` that
     * clears it; a String (a date) already can. Any other type is refused, and
     * so is a required member, which could never be left alone.
     */
    private fun clearableType(where: String, schema: JsonObject, type: String, required: Boolean): String {
        if ("x-basecamp-clearable" !in schema) return type
        require(!required) { "$where: x-basecamp-clearable on a required member, which can never be left alone" }
        require(type == "Long" || type == "String") {
            "$where: x-basecamp-clearable is supported on an int64 or a string only, got $type"
        }
        return if (type == "Long") ID_CHANGE_TYPE else type
    }

    private fun isVoidResponse(responses: JsonObject?): Boolean {
        if (responses == null) return true
        val successResponse = responses["200"]?.jsonObject
            ?: responses["201"]?.jsonObject
            ?: responses["204"]?.jsonObject
            ?: return true
        return successResponse["content"]?.jsonObject?.get("application/json") == null
    }

    /**
     * Reads x-basecamp-visibility. Any value but "internal" is refused rather
     * than read as public: a typo must not publish an operation.
     */
    private fun isInternal(operationId: String, operation: JsonObject): Boolean {
        val visibility = operation["x-basecamp-visibility"] ?: return false
        val value = (visibility as? JsonPrimitive)?.takeIf { it.isString }?.content
        require(value == "internal") {
            "$operationId: x-basecamp-visibility must be \"internal\" or absent, got $visibility"
        }
        return true
    }

    /**
     * Fail closed on visibility. An operation marked x-basecamp-visibility:
     * internal must land in the Internal service and nothing else may, so a
     * marked operation can never surface on a public service and an unmarked
     * one never hides among the internal ones.
     */
    private fun assertVisibility(operationId: String, operation: JsonObject, serviceName: String) {
        val internal = isInternal(operationId, operation)
        require(!internal || serviceName == INTERNAL_SERVICE) {
            "$operationId is marked x-basecamp-visibility: internal but would generate into the public " +
                "$serviceName service; internal operations belong to the $INTERNAL_SERVICE service " +
                "(tag them $INTERNAL_SERVICE)"
        }
        require(internal || serviceName != INTERNAL_SERVICE) {
            "$operationId would generate into the $INTERNAL_SERVICE service but is not marked " +
                "x-basecamp-visibility: internal"
        }
    }

    /**
     * Groups operations into service definitions.
     */
    fun groupOperations(): Map<String, ServiceDefinition> {
        val services = mutableMapOf<String, ServiceDefinition>()

        for ((path, pathItem) in api.paths) {
            for ((method, operation) in PathItems.operationsOf(
                path, pathItem, emittableVerbs, emittableVerbs
            )) {
                val operationId = operation["operationId"]!!.jsonPrimitive.content
                val tag = operation["tags"]?.jsonArray?.firstOrNull()?.jsonPrimitive?.content ?: "Untagged"

                val parsed = parseOperation(path, method, operation)

                // Determine service name
                val serviceName = if (tag in SERVICE_SPLITS) {
                    var found: String? = null
                    for ((svc, opIds) in SERVICE_SPLITS[tag]!!) {
                        if (operationId in opIds) {
                            found = svc
                            break
                        }
                    }
                    found ?: (TAG_TO_SERVICE[tag] ?: tag.replace("\\s+".toRegex(), ""))
                } else {
                    TAG_TO_SERVICE[tag] ?: tag.replace("\\s+".toRegex(), "")
                }

                assertVisibility(operationId, operation, serviceName)

                val service = services.getOrPut(serviceName) {
                    ServiceDefinition(
                        name = serviceName,
                        className = "${serviceName}Service",
                        operations = mutableListOf(),
                        entityTypes = mutableSetOf(),
                    )
                }

                service.operations.add(parsed)

                // Track entity types used
                if (parsed.responseSchemaRef != null) {
                    val entitySchema = api.responseModelSchema(parsed.responseSchemaRef, parsed.paginationKey)
                    if (entitySchema != null) {
                        service.entityTypes.add(entitySchema)
                    }
                }
            }
        }

        return services
    }
}

// =============================================================================
// Utility extensions
// =============================================================================

/** "CardColumn" → "card_column" */
fun String.toSnakeCase(): String =
    replace(Regex("([A-Z])")) { "_${it.value.lowercase()}" }
        .removePrefix("_")

/** "card_columns" → "card_column", "entries" → "entry" */
fun String.singularize(): String = when {
    endsWith("ss") -> this  // "progress", "address", "access"
    endsWith("ies") -> removeSuffix("ies") + "y"
    endsWith("ses") -> removeSuffix("es")
    endsWith("s") -> removeSuffix("s")
    else -> this
}

/** "CardColumn" → "card-column" */
fun String.toKebabCase(): String =
    replace(Regex("([a-z])([A-Z])")) { "${it.groupValues[1]}-${it.groupValues[2]}" }
        .replace(Regex("([A-Z]+)([A-Z][a-z])")) { "${it.groupValues[1]}-${it.groupValues[2]}" }
        .lowercase()

/** "snake_case" → "camelCase" ("bucket_ids[]" → "bucketIds": a trailing
 *  bracketed array wire suffix is stripped before the identifier transform). */
fun String.snakeToCamelCase(): String =
    removeSuffix("[]").replace(Regex("_([a-z])")) { it.groupValues[1].uppercase() }

fun String.capitalize(): String =
    replaceFirstChar { it.uppercase() }

/** Render a string as a Kotlin double-quoted literal, escaping the characters
 *  that would otherwise break the literal. Used for @Deprecated("...") reasons. */
fun kotlinStringLiteral(value: String): String {
    val escaped = value
        .replace("\\", "\\\\")
        .replace("\"", "\\\"")
        .replace("$", "\\$")
        .replace("\n", "\\n")
        .replace("\r", "\\r")
        .replace("\t", "\\t")
    return "\"$escaped\""
}
