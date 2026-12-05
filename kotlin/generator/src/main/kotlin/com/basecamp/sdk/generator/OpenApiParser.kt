package com.basecamp.sdk.generator

import kotlinx.serialization.json.*

/**
 * Parses the OpenAPI spec JSON into structured data.
 */
private val DEPRECATED_ALIAS_KEYS = setOf("\$ref", "deprecated", "description", "x-deprecated-reason")

class OpenApiParser(private val root: JsonObject) {
    private val schemas: JsonObject = root["components"]!!
        .jsonObject["schemas"]!!
        .jsonObject

    val paths: JsonObject = root["paths"]!!.jsonObject

    fun resolveRef(ref: String): String = ref.substringAfterLast("/")

    fun getSchema(name: String): JsonObject? = schemas[name]?.jsonObject

    /** Every component schema name, in spec order. */
    val schemaNames: Set<String> get() = schemas.keys

    /**
     * A component that is nothing but a deprecated `$ref` (a rename kept for
     * compatibility, e.g. CardStep -> Subtask). `deprecated` must be the JSON
     * boolean true, as in every other generator: `booleanOrNull` alone would
     * also read the STRING "true" as true.
     */
    fun isDeprecatedAlias(schema: JsonObject?): Boolean {
        if (schema == null) return false
        val deprecated = schema["deprecated"] as? JsonPrimitive ?: return false
        if (deprecated.isString || deprecated.booleanOrNull != true) return false
        val ref = schema["\$ref"] as? JsonPrimitive ?: return false
        return ref.isString && DEPRECATED_ALIAS_KEYS.containsAll(schema.keys)
    }

    /**
     * Whether a component is an open enum: a string `enum` list carrying
     * `x-basecamp-open-enum: true` (SPEC.md §10, Open Enums). An enum component
     * WITHOUT the marker is refused by [openEnumSchemas] rather than read here as
     * closed: the mapper stamps every enum shape, so a missing marker means the
     * spec pipeline changed under this generator.
     */
    fun isOpenEnum(name: String): Boolean {
        val schema = getSchema(name) ?: return false
        return schema["enum"] is JsonArray &&
            (schema["x-basecamp-open-enum"] as? JsonPrimitive)?.takeUnless { it.isString }?.booleanOrNull == true
    }

    /**
     * Every open-enum component as name -> its known values, in spec order,
     * sorted by name. Refuses an enum component that is not marked open, or
     * whose values are not all strings.
     */
    fun openEnumSchemas(): List<Pair<String, List<String>>> =
        schemas.entries.mapNotNull { (name, value) ->
            val schema = value as? JsonObject ?: return@mapNotNull null
            val values = schema["enum"] as? JsonArray ?: return@mapNotNull null
            require(isOpenEnum(name)) {
                "enum component $name lacks x-basecamp-open-enum: true; every enum is open (SPEC.md §10)"
            }
            name to values.map { v ->
                require(v is JsonPrimitive && v.isString) { "enum component $name has a non-string value $v" }
                v.content
            }
        }.sortedBy { it.first }

    /**
     * The Kotlin type for a string schema in a response model: `date-time` is
     * an instant, `date` a calendar date, and the date-or-instant form (no
     * format, `x-basecamp-date-or-date-time: true`) a FlexibleTime, which keeps
     * the wire string. Anything else stays a String.
     */
    fun stringFormatType(schema: JsonObject): String =
        if ((schema["x-basecamp-date-or-date-time"] as? JsonPrimitive)?.takeUnless { it.isString }?.booleanOrNull == true) {
            "FlexibleTime"
        } else {
            when ((schema["format"] as? JsonPrimitive)?.contentOrNull) {
                "date-time" -> "Instant"
                "date" -> "CalendarDate"
                else -> "String"
            }
        }

    /** Whether a component is an object model: `type: object` with properties. */
    fun isObjectModel(schema: JsonObject?): Boolean =
        schema != null &&
            (schema["type"] as? JsonPrimitive)?.contentOrNull == "object" &&
            (schema["properties"] as? JsonObject)?.isNotEmpty() == true

    /**
     * Deprecated former names: every deprecated alias component, as alias ->
     * target schema name, sorted by alias (String.compareTo, so no locale).
     */
    fun deprecatedAliasSchemas(): List<Pair<String, String>> =
        schemas.entries.mapNotNull { (name, value) ->
            val schema = value as? JsonObject
            if (!isDeprecatedAlias(schema)) return@mapNotNull null
            name to resolveRef(schema!!["\$ref"]!!.jsonPrimitive.content)
        }.sortedBy { it.first }

    /**
     * The Kotlin model name of a component, or null when it has none: its
     * [TYPE_ALIASES] name, else its own name for any object model, the name
     * Swift gives it too. An error body is never a model.
     */
    fun modelTypeName(schemaName: String): String? =
        TYPE_ALIASES[schemaName]
            ?: schemaName.takeIf { !it.endsWith("ErrorResponseContent") && isObjectModel(getSchema(it)) }

    /**
     * The component a response decodes into: the entity
     * [findUnderlyingEntitySchema] finds, else, for an object envelope that is
     * not paged under a key, the response schema itself (`GetHomeResponseContent`),
     * the model Swift returns for it. Null only for a response with no model.
     */
    fun responseModelSchema(schemaRef: String, paginationKey: String? = null): String? =
        findUnderlyingEntitySchema(schemaRef, paginationKey)
            ?: schemaRef.takeIf { paginationKey == null && modelTypeName(it) != null }

    /**
     * Find the underlying entity schema for a ResponseContent type.
     * E.g., "GetTodoResponseContent" → "Todo" (via $ref)
     * E.g., "ListTodosResponseContent" → "Todo" (via array items $ref)
     * E.g., "GetPersonProgressResponseContent" → "TimelineEvent" (via object property "events" when paginationKey="events")
     */
    fun findUnderlyingEntitySchema(schemaRef: String, paginationKey: String? = null): String? {
        val schema = getSchema(schemaRef) ?: return null

        // Direct $ref to a known entity
        val directRef = schema["\$ref"]?.jsonPrimitive?.content
        if (directRef != null) {
            val refName = resolveRef(directRef)
            if (modelTypeName(refName) != null) return refName
        }

        // Array of entities
        if (schema["type"]?.jsonPrimitive?.content == "array") {
            val itemsRef = schema["items"]?.jsonObject?.get("\$ref")?.jsonPrimitive?.content
            if (itemsRef != null) {
                val refName = resolveRef(itemsRef)
                if (modelTypeName(refName) != null) return refName
            }
        }

        // Wrapped-pagination object: only when paginationKey is specified,
        // look at properties[key].items.$ref to find the entity type
        if (paginationKey != null && schema["type"]?.jsonPrimitive?.content == "object") {
            val keyProp = schema["properties"]?.jsonObject?.get(paginationKey)?.jsonObject
            if (keyProp != null && keyProp["type"]?.jsonPrimitive?.content == "array") {
                val itemsRef = keyProp["items"]?.jsonObject?.get("\$ref")?.jsonPrimitive?.content
                if (itemsRef != null) {
                    val refName = resolveRef(itemsRef)
                    if (modelTypeName(refName) != null) return refName
                }
            }
        }

        return null
    }

    /**
     * Resolves a schema property type to a Kotlin type string.
     */
    fun schemaToKotlinType(schema: JsonObject): String {
        val ref = schema["\$ref"]?.jsonPrimitive?.content
        if (ref != null) {
            // An open enum is a string on the wire; its class carries it.
            val refName = resolveRef(ref)
            return if (isOpenEnum(refName)) refName else "JsonObject"
        }

        return when (schema["type"]?.jsonPrimitive?.content) {
            "integer" -> when (schema["format"]?.jsonPrimitive?.content) {
                "int64" -> "Long"
                else -> "Int"
            }
            "boolean" -> "Boolean"
            "number" -> "Double"
            "array" -> {
                val itemType = schema["items"]?.jsonObject?.let { schemaToKotlinType(it) } ?: "JsonElement"
                "List<$itemType>"
            }
            "object" -> "JsonObject"
            else -> "String"
        }
    }

    /**
     * Gets the Go type hint from x-go-type, if present.
     */
    fun getGoType(schema: JsonObject): String? =
        schema["x-go-type"]?.jsonPrimitive?.content
}
