package com.basecamp.sdk.generator

import kotlinx.serialization.json.*

/** A LinkKind value as the spec spells it (`Bookmark`, `TodoCompletion`): it becomes part of a type name. */
val LINK_KIND_PATTERN = Regex("^[A-Z][A-Za-z0-9]*$")

/** A string member marked `x-basecamp-link`: [schema].[property] carries links of [kind]. */
data class LinkMember(val schema: String, val property: String, val kind: String)

/**
 * Server-provided links (SPEC.md §24): the typed link values, one per LinkKind,
 * and the naming shared by the model accessors and the service siblings.
 *
 * The kind set is read from openapi.json — the kinds members carry
 * (`x-basecamp-link`) and the kinds operations act on
 * (`x-basecamp-link-action`) — never listed here, so a new LinkKind needs no
 * generator change.
 */
object LinkEmitter {

    /** `Bookmark` → `BookmarkLink`, the value class. */
    fun className(kind: String): String = "${kind}Link"

    /** `TodoCompletion` → `todoCompletionLink`, the model accessor. */
    fun accessorName(kind: String): String = className(kind).replaceFirstChar { it.lowercase() }

    /** A member's link kind, or null when it carries no `x-basecamp-link`. Refuses a malformed trait by name. */
    fun memberKind(where: String, property: JsonObject): String? {
        val value = property["x-basecamp-link"]
        if (value == null || value is JsonNull) return null
        val kind = ((value as? JsonObject)?.get("kind") as? JsonPrimitive)?.takeIf { it.isString }?.content
        require(kind != null && LINK_KIND_PATTERN.matches(kind)) {
            "$where: x-basecamp-link needs a kind naming a LinkKind, got $value"
        }
        return kind
    }

    /** Every `x-basecamp-link` member of every component schema. */
    fun members(api: OpenApiParser): List<LinkMember> =
        api.schemaNames.flatMap { schemaName ->
            val properties = api.getSchema(schemaName)?.get("properties") as? JsonObject ?: return@flatMap emptyList()
            properties.mapNotNull { (propName, prop) ->
                val obj = prop as? JsonObject ?: return@mapNotNull null
                memberKind("$schemaName.$propName", obj)?.let { LinkMember(schemaName, propName, it) }
            }
        }

    /**
     * The kinds to emit, each with the operations acting on it (operationId to
     * HTTP method). Refuses a kind a member carries but no operation acts on:
     * its value class would be a type nothing accepts.
     */
    fun kinds(api: OpenApiParser, services: Collection<ServiceDefinition>): Map<String, List<Pair<String, String>>> {
        val actions = sortedMapOf<String, MutableList<Pair<String, String>>>()
        for (op in services.flatMap { it.operations }) {
            val action = op.linkAction ?: continue
            actions.getOrPut(action.kind) { mutableListOf() } += op.operationId to op.httpMethod
        }
        val unacted = members(api).filter { it.kind !in actions }
        require(unacted.isEmpty()) {
            "x-basecamp-link kinds no operation acts on: " +
                unacted.joinToString { "${it.schema}.${it.property} (${it.kind})" }
        }
        for ((kind, ops) in actions) {
            val suffixes = services.flatMap { it.operations }
                .mapNotNull { it.linkAction }.filter { it.kind == kind }.map { it.pathSuffix }.toSet()
            require(suffixes.size == 1) { "link kind $kind: its operations declare different path suffixes $suffixes" }
            ops.sortBy { it.first }
        }
        return actions
    }

    /** One file of value classes, one per kind, sorted. */
    fun generate(kinds: Map<String, List<Pair<String, String>>>): String {
        val sb = StringBuilder()
        sb.appendLine("package com.basecamp.sdk.generated.models")
        sb.appendLine()
        sb.appendLine("import kotlin.jvm.JvmInline")
        sb.appendLine("import kotlinx.serialization.Serializable")
        for ((kind, ops) in kinds) {
            val cls = className(kind)
            sb.appendLine()
            sb.appendLine("/**")
            sb.appendLine(" * A server-provided `$kind` link (SPEC.md §24), holding the URL exactly as received.")
            sb.appendLine(" *")
            sb.appendLine(" * Read it from a model's `${accessorName(kind)}` property, or construct it from a")
            sb.appendLine(" * URL you persisted: `$cls(url)`. Nothing is checked here; the `…ByLink` method")
            sb.appendLine(" * acting on it refuses a link off the configured origin, for another account, or")
            sb.appendLine(" * of another kind, with a usage error before sending anything.")
            sb.appendLine(" *")
            sb.appendLine(" * Acted on by: ${ops.joinToString { "${it.first} (${it.second})" }}.")
            sb.appendLine(" *")
            sb.appendLine(" * @generated from OpenAPI spec — do not edit directly")
            sb.appendLine(" */")
            sb.appendLine("@Serializable")
            sb.appendLine("@JvmInline")
            sb.appendLine("value class $cls(val url: String) {")
            sb.appendLine("    override fun toString(): String = url")
            sb.appendLine("}")
        }
        return sb.toString()
    }
}
