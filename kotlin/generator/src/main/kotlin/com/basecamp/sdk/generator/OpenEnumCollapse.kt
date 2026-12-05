package com.basecamp.sdk.generator

import kotlinx.serialization.json.*

private const val OPEN_ENUM = "x-basecamp-open-enum"

/**
 * The document with every component open enum read back as one enum
 * (SPEC.md §10, Open Enums).
 *
 * openapi.json writes an open enum as `anyOf: [{type, enum}, {type}]` beside
 * `x-basecamp-open-enum: true`, the form generators outside this repo decode a
 * new value with. This generator reads the document through this collapse, so
 * its output does not depend on which form the document uses. The contract each
 * language's collapse meets is openapi-consumers/open-enum-collapse.json.
 */
fun collapseOpenEnums(spec: JsonObject): JsonObject {
    val components = spec["components"] as? JsonObject ?: return spec
    val schemas = components["schemas"] as? JsonObject ?: return spec
    val collapsed = JsonObject(schemas.mapValues { (name, schema) -> collapseOpenEnum(name, schema) })
    return JsonObject(spec + ("components" to JsonObject(components + ("schemas" to collapsed))))
}

/** One schema read back as one enum; throws IllegalArgumentException on a malformed wrapper. */
fun collapseOpenEnum(name: String, schema: JsonElement): JsonElement {
    if (schema !is JsonObject) return schema
    val marked = (schema[OPEN_ENUM] as? JsonPrimitive)?.takeUnless { it.isString }?.booleanOrNull == true
    if (!marked) {
        require(!isOpenEnumWrapper(schema["anyOf"])) { "$name: anyOf [enum, string] without $OPEN_ENUM: true" }
        return schema
    }
    val anyOf = schema["anyOf"] ?: return schema
    require("enum" !in schema && "type" !in schema && isOpenEnumWrapper(anyOf)) {
        "$name: $OPEN_ENUM wrapper must be exactly anyOf [{type, enum}, {type}] of one type, with no type or enum beside it"
    }
    val known = (anyOf as JsonArray)[0].jsonObject
    return buildJsonObject {
        put("type", known.getValue("type"))
        schema.forEach { (k, v) -> if (k != "anyOf" && k != OPEN_ENUM) put(k, v) }
        put("enum", known.getValue("enum"))
        put(OPEN_ENUM, true)
    }
}

private fun isOpenEnumWrapper(anyOf: JsonElement?): Boolean {
    if (anyOf !is JsonArray || anyOf.size != 2) return false
    val known = anyOf[0] as? JsonObject ?: return false
    val open = anyOf[1] as? JsonObject ?: return false
    val type = (known["type"] as? JsonPrimitive)?.takeIf { it.isString } ?: return false
    val values = known["enum"] as? JsonArray ?: return false
    return known.keys == setOf("type", "enum") && values.isNotEmpty() &&
        open.keys == setOf("type") && open["type"] == type
}
