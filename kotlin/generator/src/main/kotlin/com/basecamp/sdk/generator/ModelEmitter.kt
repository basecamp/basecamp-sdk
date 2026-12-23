package com.basecamp.sdk.generator

import kotlinx.serialization.json.*

/**
 * Generates @Serializable data classes from OpenAPI entity schemas.
 */
class ModelEmitter(private val api: OpenApiParser) {

    /**
     * Generate a deprecated former name as a typealias of the model it was
     * renamed to (e.g. CardStep -> Subtask). A typealias shares the target's
     * serializer, so decoding is unchanged. Compiler-level deprecation, the
     * Kotlin signal class (#406); nothing generated references the alias, so it
     * cannot make the SDK warn on itself.
     */
    fun generateDeprecatedAlias(aliasName: String, targetTypeName: String): String {
        val schema = api.getSchema(aliasName)
        val reason = schema?.get("x-deprecated-reason")?.jsonPrimitive?.content ?: "deprecated"
        val lines = mutableListOf<String>()
        lines += "package com.basecamp.sdk.generated.models"
        lines += ""
        lines += "/**"
        lines += " * Deprecated former name of [$targetTypeName]."
        lines += " *"
        lines += " * @generated from OpenAPI spec — do not edit directly"
        lines += " */"
        lines += "@Deprecated(${kotlinStringLiteral(reason)}, ReplaceWith(${kotlinStringLiteral(targetTypeName)}, ${kotlinStringLiteral("com.basecamp.sdk.generated.models.$targetTypeName")}))"
        lines += "typealias $aliasName = $targetTypeName"
        lines += ""
        return lines.joinToString("\n")
    }

    /**
     * Generate a Kotlin model file for a given entity schema.
     * Returns null if the schema can't be generated (e.g., not an object type).
     */
    fun generateModel(schemaName: String, typeName: String): String? {
        val schema = api.getSchema(schemaName) ?: return null
        val type = schema["type"]?.jsonPrimitive?.content

        // Skip non-object schemas
        if (type != "object") return null

        val properties = schema["properties"]?.jsonObject ?: return null
        if (properties.isEmpty()) return null

        val requiredFields = schema["required"]?.jsonArray
            ?.map { it.jsonPrimitive.content }
            ?.toSet()
            ?: emptySet()

        val lines = mutableListOf<String>()
        lines += "package com.basecamp.sdk.generated.models"
        lines += ""
        lines += "import kotlinx.serialization.SerialName"
        lines += "import kotlinx.serialization.Serializable"
        lines += "import kotlinx.serialization.json.JsonElement"
        lines += "import kotlinx.serialization.json.JsonObject"

        // Typed dates (SPEC.md §10, Date/Time Fields): the instant and calendar
        // date types decode through their own default serializers, so a consumer
        // re-decoding a cached model with its own Json gets the same values.
        val resolvedTypes = properties.map { (name, ps) -> resolvePropertyType(ps.jsonObject, name in requiredFields) }
        if (resolvedTypes.any { Regex("\\bInstant\\b").containsMatchIn(it) }) {
            lines += "import kotlin.time.Instant"
            // Not the stdlib's own Instant serializer: it throws an
            // IllegalArgumentException on a malformed value, which the decode
            // seam does not map. WireInstantSerializer fails as a
            // SerializationException (SPEC.md §6, malformed body).
            lines.add(0, "@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)")
            lines.add(1, "")
        }
        if (resolvedTypes.any { Regex("\\bCalendarDate\\b").containsMatchIn(it) }) {
            lines += "import com.basecamp.sdk.CalendarDate"
        }
        if (resolvedTypes.any { Regex("\\bFlexibleTime\\b").containsMatchIn(it) }) {
            lines += "import com.basecamp.sdk.FlexibleTime"
        }

        // Check if any property needs FlexibleLongSerializer
        val hasFlexible = properties.any { (_, propSchema) ->
            propSchema.jsonObject["x-go-type"]?.jsonPrimitive?.content?.contains("FlexibleInt64") == true
        }
        if (hasFlexible) {
            lines += "import com.basecamp.sdk.serialization.FlexibleLongSerializer"
        }
        // A person: its id is the flexible person id. Its serializer is the
        // plugin's own plus the one-pass system-actor label
        // (OnePassPersonSerializer), which replaced the pre-decode rewrite of
        // every response body that mentioned personable_type.
        val isPerson = properties["id"]?.jsonObject?.get("x-go-type")?.jsonPrimitive?.content
            ?.contains("FlexibleInt64") == true
        if (isPerson) {
            lines += "import kotlinx.serialization.ExperimentalSerializationApi"
            lines += "import kotlinx.serialization.KeepGeneratedSerializer"
            lines += "import com.basecamp.sdk.serialization.OnePassPersonSerializer"
        }
        // Check if any property needs FlexibleIntSerializer (float-spelled,
        // nullable pixel dimensions). "FlexibleInt64" does not contain the
        // substring "FlexInt", so the two markers never collide.
        val hasFlexibleInt = properties.any { (_, propSchema) ->
            isFlexInt(propSchema.jsonObject)
        }
        if (hasFlexibleInt) {
            lines += "import com.basecamp.sdk.serialization.FlexibleIntSerializer"
        }
        lines += ""
        lines += "/**"
        lines += specDocLines(schema).map { " * $it".trimEnd() }.ifEmpty {
            listOf(
                if (typeName.endsWith("ResponseContent")) {
                    " * The body of a ${typeName.removeSuffix("ResponseContent")} response."
                } else {
                    " * $typeName entity from the Basecamp API."
                }
            )
        }
        lines += " *"
        lines += " * @generated from OpenAPI spec — do not edit directly"
        lines += " */"
        // A model that references a deprecated component type warns merely by
        // declaring the field — annotating the property does NOT suppress the
        // deprecated-TYPE-reference warning — so suppress at the type level.
        // Conditional on actually referencing a deprecated component, not keyed
        // on any specific model, to hold the zero-generator-warning invariant.
        // See #406.
        val referencesDeprecatedType = properties.any { (_, ps) -> referencesDeprecatedComponent(ps.jsonObject) }
        if (referencesDeprecatedType) {
            lines += "@Suppress(\"DEPRECATION\")"
        }
        // A wholly deprecated type gets a class-level @Deprecated (compiler
        // warning at use sites).
        if (schema["deprecated"]?.jsonPrimitive?.booleanOrNull == true) {
            lines += "@Deprecated(${kotlinStringLiteral(schema["x-deprecated-reason"]?.jsonPrimitive?.content ?: "deprecated")})"
        }
        if (isPerson) {
            lines += "@OptIn(ExperimentalSerializationApi::class)"
            lines += "@KeepGeneratedSerializer"
            lines += "@Serializable(with = ${typeName}Serializer::class)"
        } else {
            lines += "@Serializable"
        }
        lines += "data class $typeName("

        // Required fields first (no defaults), then optional fields (with defaults)
        val requiredProps = mutableListOf<Pair<String, JsonObject>>()
        val optionalProps = mutableListOf<Pair<String, JsonObject>>()
        for ((propName, propSchema) in properties) {
            if (propName in requiredFields) {
                requiredProps += propName to propSchema.jsonObject
            } else {
                optionalProps += propName to propSchema.jsonObject
            }
        }

        val propLines = mutableListOf<String>()
        for ((propName, propObj) in requiredProps + optionalProps) {
            val isRequired = propName in requiredFields
            val kotlinType = resolvePropertyType(propObj, isRequired)
            val camelName = propName.snakeToCamelCase()
            val needsSerialName = camelName != propName
            val isFlexible = propObj["x-go-type"]?.jsonPrimitive?.content?.contains("FlexibleInt64") == true
            val isFlexibleInt = isFlexInt(propObj)

            val propLine = buildString {
                append(kdoc(specDocLines(propObj)))
                // Compiler-level deprecation on the property (see #406). The
                // class-level @Suppress above absorbs the deprecated-type-
                // reference warning; this marks the property for consumers.
                if (propObj["deprecated"]?.jsonPrimitive?.booleanOrNull == true) {
                    append("    @Deprecated(${kotlinStringLiteral(propObj["x-deprecated-reason"]?.jsonPrimitive?.content ?: "deprecated")})\n")
                }
                if (isFlexible) {
                    append("    @Serializable(with = FlexibleLongSerializer::class)\n")
                }
                if (isFlexibleInt) {
                    append("    @Serializable(with = FlexibleIntSerializer::class)\n")
                }
                if (needsSerialName) {
                    append("    @SerialName(\"$propName\") ")
                } else {
                    append("    ")
                }
                append("val $camelName: $kotlinType")
                if (!isRequired) {
                    append(" = ${defaultValue(kotlinType)}")
                }
            }
            propLines += propLine
            // Add system_label field after flexible integer id fields
            if (isFlexible) {
                propLines += kdoc(
                    listOf(
                        "When the id arrives as a word (`\"basecamp\"`, `\"campfire\"`), [$camelName] is 0 and this",
                        "holds the word. Null when the id is a number.",
                    )
                ) + "    @SerialName(\"system_label\") val systemLabel: String? = null"
            }
        }

        lines += propLines.joinToString(",\n")

        // SPEC.md §24: a typed accessor next to (never instead of) each link
        // member's String, named after the kind so every model spells one kind's
        // link the same way (`Subscription.url` reads as `subscriptionLink` too).
        // A body property with no backing field, so serialization never sees it.
        val accessors = linkAccessors(schemaName, requiredProps + optionalProps, requiredFields)

        // SPEC.md §9 "Bearer Members Render Redacted": a member whose
        // x-basecamp-sensitive says bearer renders as [REDACTED] in toString,
        // the way Rust's SensitiveString prints in Debug. The field keeps its
        // type and value, so equals, hashCode, copy and the wire are unchanged.
        val renderedMembers = (requiredProps + optionalProps).flatMap { (propName, propObj) ->
            val member = RenderedMember(
                name = propName.snakeToCamelCase(),
                redacted = isRedactedMember(propObj),
                nullable = propName !in requiredFields || resolvePropertyType(propObj, true).endsWith("?"),
                deprecated = propObj["deprecated"]?.jsonPrimitive?.booleanOrNull == true,
            )
            if (propObj["x-go-type"]?.jsonPrimitive?.content?.contains("FlexibleInt64") == true) {
                listOf(member, RenderedMember("systemLabel", redacted = false, nullable = true, deprecated = false))
            } else {
                listOf(member)
            }
        }
        val body = buildList {
            addAll(accessors)
            redactedToString(typeName, renderedMembers)?.let { add(it) }
        }
        if (body.isEmpty()) {
            lines += ")"
        } else {
            lines += ") {"
            lines += body.joinToString("\n\n")
            lines += "}"
        }

        if (isPerson) {
            lines += ""
            lines += "/** [$typeName]'s serializer: the generated one, labelling a system actor in the same pass. */"
            lines += "@OptIn(ExperimentalSerializationApi::class)"
            lines += "internal object ${typeName}Serializer : OnePassPersonSerializer<$typeName>($typeName.generatedSerializer()) {"
            lines += "    override fun withSystemLabel(value: $typeName, systemLabel: String?): $typeName ="
            lines += "        value.copy(systemLabel = systemLabel)"
            lines += "}"
        }

        return lines.joinToString("\n") + "\n"
    }

    /**
     * The SPEC.md §24 link accessors for a model's `x-basecamp-link` members.
     *
     * Refuses, by name, what would not compile or would read wrong: a link member
     * that is not a string, a deprecated one (the accessor would warn on reading
     * it, and the build promotes warnings to errors), two members of one kind
     * (one accessor name), and an accessor name a property already holds.
     */
    private fun linkAccessors(
        schemaName: String,
        props: List<Pair<String, JsonObject>>,
        requiredFields: Set<String>,
    ): List<String> {
        val propertyNames = props.map { it.first.snakeToCamelCase() }.toSet() + "systemLabel"
        val seen = mutableMapOf<String, String>()
        val out = mutableListOf<String>()
        for ((propName, propObj) in props) {
            val kind = LinkEmitter.memberKind("$schemaName.$propName", propObj) ?: continue
            val where = "$schemaName.$propName (link kind $kind)"
            val kotlinType = resolvePropertyType(propObj, propName in requiredFields)
            require(kotlinType.removeSuffix("?") == "String") { "$where: a link member must be a string, resolved to $kotlinType" }
            require(propObj["deprecated"]?.jsonPrimitive?.booleanOrNull != true) { "$where: a link member cannot be deprecated" }
            val accessor = LinkEmitter.accessorName(kind)
            seen[accessor]?.let { error("$where: $schemaName already carries a $kind link in $it; one accessor name cannot hold two") }
            seen[accessor] = propName
            require(accessor !in propertyNames) { "$where: accessor $accessor collides with a property of $schemaName" }
            val cls = LinkEmitter.className(kind)
            val member = propName.snakeToCamelCase()
            val nullable = kotlinType.endsWith("?")
            out += "    /** [$member] as a typed [$cls] (SPEC.md §24), for the `…ByLink` methods. */\n" +
                if (nullable) {
                    "    val $accessor: $cls? get() = $member?.let { $cls(it) }"
                } else {
                    "    val $accessor: $cls get() = $cls($member)"
                }
        }
        return out
    }

    /**
     * Resolves a property schema to the appropriate Kotlin type.
     * Required fields are non-nullable; optional fields are nullable with defaults.
     */
    private fun resolvePropertyType(schema: JsonObject, isRequired: Boolean = false): String {
        val ref = schema["\$ref"]?.jsonPrimitive?.content
        if (ref != null) {
            val refName = api.resolveRef(ref)
            // An open enum: a class over the raw string (EnumEmitter).
            if (api.isOpenEnum(refName)) return if (isRequired) refName else "$refName?"
            // Use TYPE_ALIASES for mapped names, fall back to schema name for supporting types.
            // Only use the schema name if it's a generatable object (has properties).
            val typeName = TYPE_ALIASES[refName] ?: run {
                val refSchema = api.getSchema(refName)
                val hasProperties = refSchema?.get("properties")?.jsonObject?.isNotEmpty() == true
                if (hasProperties) refName else return if (isRequired) "JsonObject" else "JsonObject?"
            }
            return if (isRequired) typeName else "$typeName?"
        }

        // Required-and-nullable object member: `anyOf: [$ref, {type: "null"}]` —
        // the OpenAPI 3.1 spelling of a present-but-nullable reference (the
        // object counterpart of the ["string","null"] union above). Resolve to
        // the referenced model, nullable regardless of requiredness.
        val anyOf = schema["anyOf"]
        if (anyOf is JsonArray && anyOf.size == 2) {
            val members = anyOf.mapNotNull { it as? JsonObject }
            val refMember = members.firstOrNull { it.containsKey("\$ref") }
            val nullMember = members.firstOrNull { it["type"]?.jsonPrimitive?.contentOrNull == "null" }
            if (refMember != null && nullMember != null) {
                val nullableRef = refMember["\$ref"]?.jsonPrimitive?.content
                if (nullableRef != null) {
                    val refName = api.resolveRef(nullableRef)
                    val typeName = TYPE_ALIASES[refName] ?: refName
                    return "$typeName?"
                }
            }
        }

        // Flexible integer fields (string-or-number on the wire)
        val goType = schema["x-go-type"]?.jsonPrimitive?.content
        if (goType?.contains("FlexibleInt64") == true) {
            return "Long"  // Uses @Serializable(with = FlexibleLongSerializer::class) annotation
        }
        // Float-spelled, nullable pixel dimensions (types.FlexInt). Always
        // nullable so a served null decodes to null rather than a sentinel 0.
        // Uses @Serializable(with = FlexibleIntSerializer::class).
        if (isFlexInt(schema)) {
            return "Int?"
        }

        // OpenAPI 3.1 null-union type (e.g. ["string","null"]): the member permits
        // an explicit JSON null, so it is always nullable regardless of requiredness.
        // Resolve the non-null member of the union and mark it nullable.
        val typeNode = schema["type"]
        if (typeNode is JsonArray) {
            val nonNullType = typeNode.mapNotNull { (it as? JsonPrimitive)?.contentOrNull }
                .firstOrNull { it != "null" }
            return when (nonNullType) {
                "integer" -> if (schema["format"]?.jsonPrimitive?.content == "int64") "Long?" else "Int?"
                "boolean" -> "Boolean?"
                "number" -> "Double?"
                "string" -> "${api.stringFormatType(schema)}?"
                "array" -> {
                    val itemType = resolveArrayItemType(schema["items"]?.jsonObject)
                    "List<$itemType>?"
                }
                "object" -> "JsonObject?"
                else -> "JsonElement?"
            }
        }

        return when (schema["type"]?.jsonPrimitive?.content) {
            // Optional scalars are nullable so an absent field decodes to null
            // rather than a fabricated 0/false sentinel, per SPEC.md §10 (Optional
            // Fields). Required scalars stay non-nullable. This matters most for
            // the untagged supersets (TimelineAttachment, EverythingFile) whose
            // variants each omit the other's fields.
            "integer" -> when (schema["format"]?.jsonPrimitive?.content) {
                "int64" -> if (isRequired) "Long" else "Long?"
                else -> if (isRequired) "Int" else "Int?"
            }
            "boolean" -> if (isRequired) "Boolean" else "Boolean?"
            "number" -> if (isRequired) "Double" else "Double?"
            "string" -> api.stringFormatType(schema).let { if (isRequired) it else "$it?" }
            "array" -> {
                val itemType = resolveArrayItemType(schema["items"]?.jsonObject)
                // Every OPTIONAL array is nullable (`List<X>? = null`) so an
                // absent array stays distinct from a present-but-empty one,
                // per SPEC.md's Optional Fields rule (a sentinel — here
                // `= emptyList()` — is not a substitute for absence). This
                // aligns Kotlin with the other five SDKs, all of which already
                // preserve the distinction: Go (nil pointer), Swift/TypeScript
                // (optional), Python (NotRequired), Ruby (nil). REQUIRED arrays
                // are always emitted, so they stay a plain non-null `List<X>`.
                if (!isRequired) "List<$itemType>?" else "List<$itemType>"
            }
            "object" -> if (isRequired) "JsonObject" else "JsonObject?"
            else -> if (isRequired) "JsonElement" else "JsonElement?"
        }
    }

    /** True when a property's type resolves to a component schema marked
     *  `deprecated: true` (directly or as an array element). Declaring a field of
     *  such a type warns at the declaration site regardless of any @Deprecated on
     *  the property, so the owning data class needs a type-level @Suppress. */
    private fun referencesDeprecatedComponent(propObj: JsonObject): Boolean {
        val refName = componentRefName(propObj) ?: return false
        val refSchema = api.getSchema(refName) ?: return false
        return refSchema["deprecated"]?.jsonPrimitive?.booleanOrNull == true
    }

    /** The referenced component name for a property that is a `$ref` or an array
     *  of `$ref`, else null. */
    private fun componentRefName(propObj: JsonObject): String? {
        propObj["\$ref"]?.jsonPrimitive?.content?.let { return api.resolveRef(it) }
        propObj["items"]?.jsonObject?.get("\$ref")?.jsonPrimitive?.content?.let { return api.resolveRef(it) }
        return null
    }

    private fun resolveArrayItemType(items: JsonObject?): String {
        if (items == null) return "JsonElement"
        val ref = items["\$ref"]?.jsonPrimitive?.content
        if (ref != null) {
            val refName = api.resolveRef(ref)
            if (api.isOpenEnum(refName)) return refName
            return TYPE_ALIASES[refName] ?: run {
                val refSchema = api.getSchema(refName)
                val hasProperties = refSchema?.get("properties")?.jsonObject?.isNotEmpty() == true
                if (hasProperties) refName else "JsonObject"
            }
        }
        return when (items["type"]?.jsonPrimitive?.content) {
            "integer" -> when (items["format"]?.jsonPrimitive?.content) {
                "int64" -> "Long"
                else -> "Int"
            }
            "boolean" -> "Boolean"
            "string" -> api.stringFormatType(items)
            else -> "JsonElement"
        }
    }

    /**
     * True for a schema tagged `x-go-type: types.FlexInt` — the float-spelled,
     * nullable pixel dimensions (rich-text attachment / upload width & height).
     * "FlexibleInt64" (Person id) does not contain the substring "FlexInt", so
     * the two flexible markers never collide.
     */
    private fun isFlexInt(schema: JsonObject): Boolean =
        schema["x-go-type"]?.jsonPrimitive?.content?.contains("FlexInt") == true

    private fun defaultValue(type: String): String = when {
        // Nullable types (incl. a nullable List<X>?) default to null, so this
        // must precede the List branch below.
        type.endsWith("?") -> "null"
        type == "Boolean" -> "false"
        type == "Int" -> "0"
        type == "Long" -> "0L"
        type == "Double" -> "0.0"
        type.startsWith("List<") -> "emptyList()"
        else -> "null"
    }
}

/**
 * A schema's or property's spec description as KDoc text lines, or empty when
 * it has none. A deprecated one has none either: its description is the
 * deprecation notice, which @Deprecated carries. Comment markers are defused,
 * the opening one too since Kotlin block comments nest, and a line that starts
 * with `@` joins the one before it, or KDoc would read it as a tag.
 */
internal fun specDocLines(schema: JsonObject): List<String> {
    if (schema["deprecated"]?.jsonPrimitive?.booleanOrNull == true) return emptyList()
    return specDocLines(schema["description"]?.jsonPrimitive?.contentOrNull)
}

internal fun specDocLines(description: String?): List<String> =
    description?.trim()?.takeIf { it.isNotEmpty() }
        ?.replace("*/", "* /")
        ?.replace("/*", "/ *")
        ?.replace(Regex("\\s*\\n\\s*@"), " @")
        ?.lines()
        ?: emptyList()

/**
 * An operation description's first line, or its whole first sentence when the
 * spec wrapped that sentence onto the next line.
 */
internal fun summaryLine(description: String): String {
    val lines = description.lines().takeWhile { it.isNotBlank() }.map { it.trim() }
    val first = lines.firstOrNull().orEmpty()
    val next = lines.getOrNull(1)
    val wrapped = next != null && !first.endsWith(".") && !next.contains(Regex("""^[A-Z][a-z]*\s"""))
    return if (wrapped) lines.joinToString(" ").split(Regex("""(?<=[.!?])\s"""), limit = 2).first() else first
}

/** [lines] as a member's KDoc block, newline included; empty for no lines. */
internal fun kdoc(lines: List<String>, indent: String = "    "): String = when (lines.size) {
    0 -> ""
    1 -> "$indent/** ${lines.single()} */\n"
    else -> lines.joinToString("\n", "$indent/**\n", "\n$indent */\n") { "$indent * $it".trimEnd() }
}

/** One member as a generated toString renders it, in constructor order. */
internal data class RenderedMember(val name: String, val redacted: Boolean, val nullable: Boolean, val deprecated: Boolean)

/**
 * Whether a property is a bearer member: its `x-basecamp-sensitive` has
 * `bearer` true (a stream ticket and its URL, a device's push token). Every
 * SDK renders exactly that set as [REDACTED] (SPEC.md §9 "Bearer Members
 * Render Redacted").
 */
internal fun isRedactedMember(propObj: JsonObject): Boolean =
    ((propObj["x-basecamp-sensitive"] as? JsonObject)?.get("bearer") as? JsonPrimitive)
        ?.takeUnless { it.isString }?.booleanOrNull == true

/**
 * The toString override for a data class with a redacted member (SPEC.md §9
 * "Bearer Members Render Redacted"), or null when it has none. It spells
 * what the data class's own toString would, `Name(a=1, b=x)`, with each
 * redacted member as `[REDACTED]`. A null or empty one renders as itself, as
 * Rust's SensitiveString does: whether it is set is not the secret.
 */
internal fun redactedToString(typeName: String, members: List<RenderedMember>, indent: String = "    "): String? {
    if (members.none { it.redacted }) return null
    val parts = members.joinToString(", ") { m ->
        when {
            !m.redacted -> "${m.name}=\${${m.name}}"
            m.nullable -> "${m.name}=\${if (${m.name}.isNullOrEmpty()) ${m.name} else \"[REDACTED]\"}"
            else -> "${m.name}=\${if (${m.name}.isEmpty()) ${m.name} else \"[REDACTED]\"}"
        }
    }
    val suppress = if (members.any { it.deprecated }) "${indent}@Suppress(\"DEPRECATION\")\n" else ""
    return "${indent}/** Renders every redacted member as [REDACTED] (SPEC.md §9). */\n" +
        suppress +
        "${indent}override fun toString(): String =\n" +
        "${indent}    \"$typeName($parts)\""
}
