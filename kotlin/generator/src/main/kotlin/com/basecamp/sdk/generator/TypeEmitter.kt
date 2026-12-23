package com.basecamp.sdk.generator

/**
 * Orders an options class's constructor parameters append-only.
 *
 * Options classes are data classes with defaults, so callers may construct them
 * positionally. Constructor position is therefore part of the public API, and
 * the pre-1.0 policy in kotlin/README.md says public APIs evolve append-only:
 * new parameters go *after* existing ones.
 *
 * The natural order — optional query params in spec order, then the synthetic
 * `maxItems` — violates that on its own, because `maxItems` is last and every
 * new query param displaces it. So the shipped order is pinned per class in
 * `options-param-order.json` and honored here: pinned parameters keep their
 * position, parameters absent from the pin are appended in natural order, and
 * pinned parameters the spec has since dropped fall out.
 *
 * A class with no pin (one being emitted for the first time) is emitted in
 * natural order and pinned from then on.
 */
internal fun orderOptionsParams(pinned: List<String>, natural: List<String>): List<String> {
    val present = natural.toSet()
    return pinned.filter { it in present } + natural.filter { it !in pinned }
}

/**
 * Generates body request classes and options classes for each operation
 * that needs them.
 *
 * @param paramOrder shipped constructor order per options class, from
 *   `options-param-order.json`. See [orderOptionsParams].
 */
class TypeEmitter(
    private val paramOrder: Map<String, List<String>> = emptyMap(),
    private val openEnums: Set<String> = emptySet(),
) {

    private val emittedParamOrder = linkedMapOf<String, List<String>>()

    /**
     * The constructor order actually emitted, per options class. Main writes it
     * back out as the next run's pin.
     */
    fun emittedParamOrder(): Map<String, List<String>> = emittedParamOrder.toSortedMap()

    /**
     * Generate all body and options classes for a set of services.
     * Returns the Kotlin source for a single file containing all types.
     */
    fun generateTypes(services: Map<String, ServiceDefinition>): String {
        checkPageSiblingClassNames(services.values)
        val sb = StringBuilder()

        sb.appendLine("package com.basecamp.sdk.generated.services")
        sb.appendLine()
        if (services.values.any { s -> s.operations.any { op -> op.bodyProperties.any { it.type == ID_CHANGE_TYPE } } }) {
            sb.appendLine("import com.basecamp.sdk.$ID_CHANGE_TYPE")
        }
        sb.appendLine("import com.basecamp.sdk.PaginationOptions")
        // Open enums a request body names (ProjectPurpose, FirstWeekDay, ...).
        val enumImports = services.values
            .flatMap { s -> s.operations.flatMap { op -> op.bodyProperties.map { it.type } } }
            .filter { it in openEnums }
            .toSortedSet()
        for (e in enumImports) sb.appendLine("import com.basecamp.sdk.generated.models.$e")
        sb.appendLine("import kotlinx.serialization.Serializable")
        sb.appendLine("import kotlinx.serialization.json.JsonObject")
        sb.appendLine()
        // A file banner, NOT a KDoc — see ClientAccessorEmitter for why `/*`.
        // The next thing written is `/** Request body for … */`, so a `/**`
        // banner here documents nothing.
        sb.appendLine("/*")
        sb.appendLine(" * Request body and options classes for generated service methods.")
        sb.appendLine(" *")
        sb.appendLine(" * @generated from OpenAPI spec — do not edit directly")
        sb.appendLine(" */")
        sb.appendLine()

        val generatedBodies = mutableSetOf<String>()
        val generatedOptions = mutableSetOf<String>()

        for ((_, service) in services.entries.sortedBy { it.key }) {
            for (op in service.operations) {
                // Body class
                if (op.bodyContentType == "json" && op.bodyProperties.isNotEmpty()) {
                    val className = "${op.operationId}Body"
                    if (className !in generatedBodies) {
                        generatedBodies += className
                        sb.append(generateBodyClass(op, className))
                        sb.appendLine()
                    }
                    // The partial sibling's body (SPEC section 18, Explicit
                    // Clears): every member optional, so it can leave out one
                    // the public body requires.
                    if (op.explicitClears.isNotEmpty()) {
                        val partialName = partialBodyClassName(op)
                        require(partialName !in generatedBodies) {
                            "${op.operationId}: partial body class $partialName collides with another generated body class"
                        }
                        generatedBodies += partialName
                        sb.append(generateBodyClass(op, partialName, partial = true))
                        sb.appendLine()
                    }
                }

                // Options class
                val hasOptionalQuery = op.queryParams.any { !it.required }
                // Wrapped pagination (a paginated array nested under a response
                // key) is as paginated as the bare-array kind: the options class
                // still needs maxItems and toPaginationOptions(), because
                // ServiceEmitter hands the result to requestPaginatedWrapped.
                val hasPagination = op.hasPagination && (op.returnsArray || op.paginationKey != null)
                if (hasOptionalQuery || hasPagination) {
                    val className = if (hasPagination && !hasOptionalQuery) {
                        // Just uses PaginationOptions directly
                        continue
                    } else {
                        "${op.operationId}Options"
                    }
                    if (className !in generatedOptions) {
                        generatedOptions += className
                        sb.append(generateOptionsClass(op, className, hasPagination))
                        sb.appendLine()
                    }
                }

                // The page sibling's options (SPEC section 8, "Single-Page
                // Reads"): the same query parameters with no item cap, because
                // a page read never trims the page whose continuation it hands
                // out. An operation with no optional query parameter has none.
                if (hasPagination && hasOptionalQuery) {
                    val pageClassName = "${op.operationId}PageOptions"
                    require(pageClassName !in generatedOptions) {
                        "${op.operationId}: page options class $pageClassName collides with another generated options class"
                    }
                    generatedOptions += pageClassName
                    sb.append(generateOptionsClass(op, pageClassName, hasPagination = false, pageSibling = true))
                    sb.appendLine()
                }
            }
        }

        return sb.toString()
    }

    /**
     * A request body class. [partial]: the body of an operation's internal
     * `<method>Partial` sibling, every member optional and the class internal,
     * since only the SDK's own composites send it.
     */
    private fun generateBodyClass(op: ParsedOperation, className: String, partial: Boolean = false): String {
        val sb = StringBuilder()
        if (partial) {
            sb.appendLine("/** Request body for the partial sibling of ${op.operationId}: only the members set are sent. */")
            sb.appendLine("internal data class $className(")
        } else {
            sb.appendLine("/** Request body for ${op.operationId}. */")
            sb.appendLine("data class $className(")
        }

        val lines = mutableListOf<String>()
        for (p in op.bodyProperties) {
            val camelName = p.name.snakeToCamelCase()
            val type = mapBodyPropertyType(p)
            val optional = partial || !p.required
            val nullable = if (optional) "?" else ""
            val default = if (optional) " = null" else ""
            val clearable = if (p.type == ID_CHANGE_TYPE) {
                listOf("Unset leaves it unchanged, [IdChange.To] sets it, and [IdChange.Clear] removes it.")
            } else {
                emptyList()
            }
            val doc = kdoc(specDocLines(p.description) + clearable)
            lines += "$doc    val $camelName: $type$nullable$default"
        }

        sb.appendLine(lines.joinToString(",\n"))
        // SPEC.md §9 "Bearer Members Render Redacted": the body's toString
        // redacts what the model's does.
        val rendered = op.bodyProperties.map {
            RenderedMember(it.name.snakeToCamelCase(), it.redacted, nullable = partial || !it.required, deprecated = false)
        }
        val members = listOfNotNull(
            if (partial) null else plainIdConstructor(op),
            redactedToString(className, rendered),
        )
        if (members.isEmpty()) {
            sb.appendLine(")")
        } else {
            sb.appendLine(") {")
            sb.appendLine(members.joinToString("\n\n"))
            sb.appendLine("}")
        }
        return sb.toString()
    }

    /**
     * A second constructor taking each clearable id as a plain `Long?`, for the
     * callers written before the member was an [ID_CHANGE_TYPE]. The id has no
     * default there, so a call that leaves it out resolves to the primary
     * constructor. Null when the body has no clearable id.
     */
    private fun plainIdConstructor(op: ParsedOperation): String? {
        val ids = op.bodyProperties.filter { it.type == ID_CHANGE_TYPE }.map { it.name.snakeToCamelCase() }
        if (ids.isEmpty()) return null
        val params = op.bodyProperties.joinToString(",\n") { p ->
            val name = p.name.snakeToCamelCase()
            when {
                name in ids -> "        $name: Long?"
                p.required -> "        $name: ${mapBodyPropertyType(p)}"
                else -> "        $name: ${mapBodyPropertyType(p)}? = null"
            }
        }
        val args = op.bodyProperties.joinToString(", ") { p ->
            val name = p.name.snakeToCamelCase()
            if (name in ids) "$name?.let { $ID_CHANGE_TYPE.To(it) }" else name
        }
        return """
            |    /** Takes ${ids.joinToString(" and ") { "[$it]" }} as a plain id: an id sets it, and null leaves it unchanged. */
            |    constructor(
        """.trimMargin() + "\n$params\n    ) : this($args)"
    }

    private fun generateOptionsClass(
        op: ParsedOperation,
        className: String,
        hasPagination: Boolean,
        pageSibling: Boolean = false,
    ): String {
        val sb = StringBuilder()
        val optionalParams = op.queryParams.filter { !it.required }

        if (pageSibling) {
            sb.appendLine("/** Options for the page sibling of ${op.operationId}: its query parameters, with no item cap. */")
        } else {
            sb.appendLine("/** Options for ${op.operationId}. */")
        }
        sb.appendLine("data class $className(")

        val declarations = linkedMapOf<String, String>()
        for (q in optionalParams) {
            val camelName = q.name.snakeToCamelCase()
            // Compiler-level deprecation (see #406): @Deprecated on the property
            // warns at read sites. It binds to the property (it cannot target a
            // VALUE_PARAMETER), so the named-constructor-arg call site stays
            // unflagged — documented as unsupported, parallel to Swift.
            val annotation = if (q.deprecated) "    @Deprecated(${kotlinStringLiteral(q.deprecationReason ?: "deprecated")})\n" else ""
            // Surface the OpenAPI parameter description as KDoc so IDE
            // QuickHelp shows it — the options class is the only place a
            // caller meets these parameters.
            // Collapse spec line wrapping, and defuse any "*/" so a
            // description cannot terminate the KDoc block early.
            // A deprecated param's description IS its deprecation notice
            // upstream; the @Deprecated annotation already carries it, so
            // emitting KDoc too would just say it twice.
            val doc = q.description?.takeIf { it.isNotBlank() && !q.deprecated }
                ?.replace(Regex("\\s+"), " ")
                ?.replace("*/", "* /")
                ?.let { "    /** $it */\n" } ?: ""
            declarations[camelName] = "$doc$annotation    val $camelName: ${q.type}? = null"
        }
        if (hasPagination) {
            declarations["maxItems"] = "    val maxItems: Int? = null"
        }

        // Constructor position is public API here (see orderOptionsParams).
        val order = orderOptionsParams(paramOrder[className].orEmpty(), declarations.keys.toList())
        emittedParamOrder[className] = order

        sb.appendLine(order.map { declarations.getValue(it) }.joinToString(",\n"))
        sb.appendLine(") {")

        // Convert to PaginationOptions if needed. A `page` query param is
        // carried across too: BaseService needs it to know the caller pinned a
        // single page and must not follow Link headers (SPEC §8).
        if (hasPagination) {
            val pageArg = if (optionalParams.any { it.name == "page" }) ", page = page" else ""
            sb.appendLine(
                "    fun toPaginationOptions(): PaginationOptions = " +
                    "PaginationOptions(maxItems = maxItems$pageArg)"
            )
        }

        sb.appendLine("}")
        return sb.toString()
    }

    private fun mapBodyPropertyType(p: BodyProperty): String = when (p.type) {
        "Long" -> "Long"
        "Int" -> "Int"
        "Boolean" -> "Boolean"
        "Double" -> "Double"
        "String" -> "String"
        "JsonObject" -> "JsonObject"
        ID_CHANGE_TYPE -> ID_CHANGE_TYPE
        "List<Long>" -> "List<Long>"
        "List<Int>" -> "List<Int>"
        "List<String>" -> "List<String>"
        "List<JsonObject>" -> "List<JsonObject>"
        else -> {
            if (p.type.startsWith("List<")) p.type
            else if (p.type in openEnums) p.type
            else "String"
        }
    }
}
