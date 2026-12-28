package com.basecamp.sdk.generator

import kotlinx.serialization.json.*

/** The trailing per-call request-options parameter every generated operation takes. */
private const val REQUEST_OPTIONS_DEFAULT = " = RequestOptions.Default"
private const val REQUEST_OPTIONS_PARAM = "requestOptions: RequestOptions$REQUEST_OPTIONS_DEFAULT"

/**
 * The pagination options a walk gets when its operation declares no `page`:
 * the caller's item cap alone. A `page` there would pin a first page the
 * request never asked for and stop the walk after it (SPEC §8).
 */
private const val CAP_ONLY_OPTIONS = "options?.let { PaginationOptions(maxItems = it.maxItems) }"

/** An override may not restate a default the `<Name>Api` interface declares. */
private fun String.withoutDefaults(): String = replace(" = null", "").replace(REQUEST_OPTIONS_DEFAULT, "")

/**
 * Generates Kotlin service classes from parsed operation data.
 */
class ServiceEmitter(private val api: OpenApiParser) {

    private val openEnumNames: Set<String> by lazy { api.openEnumSchemas().map { it.first }.toSet() }

    fun generateService(service: ServiceDefinition): String {
        val sb = StringBuilder()

        // Header
        sb.appendLine("package com.basecamp.sdk.generated.services")
        sb.appendLine()
        val needsWrappedPagination = service.operations.any {
            it.hasPagination && it.paginationKey != null
        }

        sb.appendLine("import com.basecamp.sdk.*")
        sb.appendLine("import com.basecamp.sdk.generated.models.*")
        if (needsWrappedPagination) {
            // `requiredMember` and `decodeFromJsonElement` between them raise a
            // SerializationException for every way a wrapper can be wrong, which
            // is the one type BaseService maps to the statusless api_error
            // (#728). The `jsonObject`/`jsonArray` casts this replaces raised
            // IllegalArgumentException, and `["key"]!!` a NullPointerException —
            // neither mapped, and neither safe to map.
            sb.appendLine("import com.basecamp.sdk.serialization.requiredMember")
        }
        sb.appendLine("import com.basecamp.sdk.services.BaseService")
        sb.appendLine("import kotlinx.serialization.json.JsonElement")
        if (needsWrappedPagination) {
            sb.appendLine("import kotlinx.serialization.json.JsonObject")
            sb.appendLine("import kotlinx.serialization.json.decodeFromJsonElement")
        }

        val needsPagination = service.operations.any { it.hasPagination && (it.returnsArray || it.paginationKey != null) }
        if (needsPagination) {
            // ListResult and PaginationOptions are in the sdk package already
        }

        sb.appendLine()

        // Generate result data classes for wrapped pagination operations
        for (op in service.operations) {
            if (op.hasPagination && op.paginationKey != null && !op.returnsArray) {
                sb.append(generateWrappedResultClass(op))
            }
        }

        // Generate result data classes for wrapped page siblings
        for (op in service.operations) {
            if (hasPageSibling(op) && op.paginationKey != null && !op.returnsArray) {
                sb.append(generateWrappedResultClass(op, page = true))
            }
        }

        // Former names of a result class, kept as deprecated aliases
        for (op in service.operations) {
            RENAMED_RESULT_CLASSES[op.operationId]?.let { sb.append(generateRenamedResultAlias(op, it)) }
        }

        checkPageSiblingNames(service)

        sb.append(generateInterface(service))
        sb.appendLine()

        sb.appendLine("/**")
        sb.appendLine(" * Service for ${service.name} operations.")
        sb.appendLine(" *")
        if (service.name == INTERNAL_SERVICE) {
            sb.appendLine(" * $INTERNAL_NOTICE")
            sb.appendLine(" *")
        }
        sb.appendLine(" * @generated from OpenAPI spec — do not edit directly")
        sb.appendLine(" */")
        val extensible = service.name in EXTENSIBLE_SERVICES
        val classKeyword = if (extensible) "open class" else "class"
        sb.appendLine("$classKeyword ${service.className}(client: AccountClient) : BaseService(client), ${interfaceName(service)} {")

        checkLinkSiblingNames(service)

        for (op in service.operations) {
            sb.appendLine()
            sb.append(generateMethod(op, service.name, extensible))
            if (op.explicitClears.isNotEmpty()) {
                sb.appendLine()
                sb.append(generatePartialSibling(op, service.name))
            }
            // SPEC §13 "Bodies": a raw-body operation also takes a RequestBody
            // (file or stream, with progress), so an upload is never held in memory.
            if (op.bodyContentType == "octet-stream") {
                sb.appendLine()
                sb.append(generateMethod(op, service.name, extensible, streamingBody = true))
                sb.appendLine()
                sb.append(generatePreparedMethod(op, service.name))
            }
            if (op.linkAction != null) {
                sb.appendLine()
                sb.append(generateLinkSibling(op, service.name, extensible))
            }
        }

        sb.appendLine("}")

        return sb.toString()
    }

    private fun interfaceName(service: ServiceDefinition): String = "${service.name}Api"

    /**
     * Emits `<Name>Api`, the service's surface as an interface, for injecting a
     * test double. The class implements it, so `account.todos` satisfies a
     * `TodosApi` parameter.
     *
     * Every member has a body that throws [NotImplementedError], so a fake is
     * `object : TodosApi { override suspend fun get(todoId: Long) = todo }`:
     * it overrides only what its test reaches, and needs nothing new for an
     * operation added to the spec later. Unlike Swift's
     * marker-constrained defaults, Kotlin cannot keep those bodies away from
     * the generated class: `override` makes a misspelled or drifted member a
     * compile error, but a member the class omits would inherit the throwing
     * body silently. The class is emitted from the same operation list as the
     * interface, and ServiceApiCoverageTest holds every interface member to a
     * class override.
     *
     * Default arguments live here, because an override may not redeclare them;
     * calls on the class see them unchanged. A PaginationOptions compatibility
     * overload has a forwarding body here, so a fake gets it from whatever it
     * does with the primary method, and is overridden on the class with the
     * same body, so it stays final where it was final.
     */
    private fun generateInterface(service: ServiceDefinition): String {
        val name = interfaceName(service)
        val sb = StringBuilder()
        sb.appendLine("/**")
        sb.appendLine(" * The ${service.name} surface as an interface, for injecting a test double.")
        sb.appendLine(" *")
        sb.appendLine(" * Depend on [$name] where code should be testable without HTTP; the")
        sb.appendLine(" * service on [AccountClient] implements it. Every member throws")
        sb.appendLine(" * [NotImplementedError] until a fake overrides it, so a fake overrides only")
        sb.appendLine(" * what its test calls. Hand-written composites on a service subclass")
        sb.appendLine(" * (SPEC.md section 18) are not members.")
        sb.appendLine(" *")
        sb.appendLine(" * @generated from OpenAPI spec — do not edit directly")
        sb.appendLine(" */")
        sb.appendLine("interface $name {")
        for ((i, op) in service.operations.withIndex()) {
            if (i > 0) sb.appendLine()
            val returnType = buildReturnType(op)
            sb.append(generateKDoc(op))
            sb.appendLine("    suspend fun ${op.methodName}(${withRequestOptionsParam(buildParams(op))}): $returnType =")
            sb.appendLine("        throw NotImplementedError(\"$name.${op.methodName} is not faked: override it in your fake\")")
            if (op.bodyContentType == "octet-stream") {
                // The RequestBody overload (SPEC §13 "Bodies") is a member too,
                // so a fake can answer the streamed upload as the class does.
                sb.appendLine()
                sb.append(generateKDoc(op, streamingBody = true))
                sb.appendLine("    suspend fun ${op.methodName}(${withRequestOptionsParam(buildParams(op, streamingBody = true))}): $returnType =")
                sb.appendLine("        throw NotImplementedError(\"$name.${op.methodName} is not faked: override it in your fake\")")
            }
            sb.append(generatePaginationOptionsOverload(op, returnType))
            if (hasPageSibling(op)) {
                // The page sibling is a member too, so a fake can answer a page read.
                val (pageName, pageParams, pageReturnType) = pageSiblingSignature(op)
                sb.appendLine()
                sb.append(pageSiblingKDoc(op))
                sb.appendLine("    suspend fun $pageName(${pageParams.joinToString(", ")}): $pageReturnType =")
                sb.appendLine("        throw NotImplementedError(\"$name.$pageName is not faked: override it in your fake\")")
            }
            if (op.linkAction != null) {
                // The link sibling (SPEC.md §24) is a member too, so a fake can answer a call by link.
                val linkName = linkSiblingName(op)
                sb.appendLine()
                sb.append(linkSiblingKDoc(op))
                sb.appendLine("    suspend fun $linkName(${linkSiblingParams(op)}): ${buildReturnType(op)} =")
                sb.appendLine("        throw NotImplementedError(\"$name.$linkName is not faked: override it in your fake\")")
            }
        }
        sb.appendLine("}")
        return sb.toString()
    }

    private fun generateKDoc(op: ParsedOperation, streamingBody: Boolean = false): String {
        val sb = StringBuilder()
        val description = enrichDescription(summaryLine(op.description))
        sb.appendLine("    /**")
        sb.appendLine("     * $description")
        if (op.internal) {
            sb.appendLine("     *")
            sb.appendLine("     * $INTERNAL_NOTICE")
        }
        for (p in op.pathParams) {
            sb.appendLine("     * @param ${p.name.snakeToCamelCase()} ${p.description ?: "The ${p.name.toHumanReadable()}"}")
        }
        if (op.bodyProperties.isNotEmpty() && op.bodyContentType == "json") {
            sb.appendLine("     * @param body Request body")
        }
        if (op.bodyContentType == "octet-stream" && streamingBody) {
            sb.appendLine("     * @param body The file or stream to upload, with its MIME type and an optional progress callback; sent as it is read")
        } else if (op.bodyContentType == "octet-stream") {
            sb.appendLine("     * @param data Binary file data to upload")
            sb.appendLine("     * @param contentType MIME type of the file")
        }
        if (op.bodyContentType == "multipart") {
            sb.appendLine("     * @param data Raw bytes of the file to upload")
            sb.appendLine("     * @param filename Display name for the uploaded file")
            sb.appendLine("     * @param contentType MIME type of the file (e.g., \"image/png\")")
        }
        for (q in op.queryParams.filter { it.required }) {
            sb.appendLine("     * @param ${q.name.snakeToCamelCase()} ${q.description ?: q.name.toHumanReadable()}")
        }
        if (op.queryParams.any { !it.required } || (op.hasPagination && (op.returnsArray || op.paginationKey != null))) {
            sb.appendLine("     * @param options Optional query parameters and pagination control")
        }
        sb.appendLine("     * @param requestOptions Per-call options carried to the transport on every request this call makes")
        sb.appendLine("     */")
        return sb.toString()
    }

    private fun generateMethod(
        op: ParsedOperation, serviceName: String, extensible: Boolean, streamingBody: Boolean = false,
    ): String {
        val sb = StringBuilder()

        val returnType = buildReturnType(op)
        // The interface declares the defaults; an override may not repeat them.
        val params = withRequestOptionsParam(buildParams(op, streamingBody)).withoutDefaults()

        sb.append(generateKDoc(op, streamingBody))

        // A function that reads a deprecated query param (e.g. search reads
        // options?.type/bucketId/creatorId) would itself emit DEPRECATION
        // warnings on the generated SDK's own code. Suppress at the function
        // level, keyed on "operation has >=1 deprecated param" rather than the
        // literal operation name, to hold the zero-generator-warning invariant.
        // See #406.
        if (op.queryParams.any { it.deprecated }) {
            sb.appendLine("    @Suppress(\"DEPRECATION\")")
        }

        // Method signature
        // `override` alone would reopen the method in an open class, which a
        // hand-written subclass could then replace; these stay final as before.
        val modifier = if (extensible) "final override" else "override"
        sb.appendLine("    $modifier suspend fun ${op.methodName}($params): $returnType {")

        appendOperationInfo(sb, op, serviceName)

        // Build path with interpolated params
        val pathExpr = buildPathExpression(op)

        // Emit query string building if the operation has query params
        val hasQueryParams = op.queryParams.isNotEmpty()
        if (hasQueryParams) {
            // A walk sends `page` only when positive, like its page sibling:
            // zero and negative pin no page, so they leave the query (SPEC section 8).
            sb.append(generateQueryBuilding(op, positivePageOnly = hasPageSiblingOp(op)))
        }
        val pathWithQuery = if (hasQueryParams) withQuery(pathExpr) else pathExpr

        val isPaginated = op.hasPagination && op.returnsArray
        val isWrappedPaginated = op.hasPagination && op.paginationKey != null && !op.returnsArray

        if (isWrappedPaginated) {
            // Convert custom options to PaginationOptions
            val wrappedHasOptionalQuery = op.queryParams.any { !it.required }
            val wrappedOptionsArg = if (wrappedHasOptionalQuery) "${optionsAccess(op)}toPaginationOptions()" else CAP_ONLY_OPTIONS
            appendWrappedPaginatedCall(
                sb, op, pathWithQuery,
                primitive = "requestPaginatedWrapped",
                leadingArg = "$wrappedOptionsArg, requestOptions",
                resultClassName = buildWrappedResultClassName(op),
                wrapperBodyName = "firstPageBody",
            )
        } else if (isPaginated) {
            val entityType = responseModelType(op) ?: "JsonElement"

            // Convert custom options to PaginationOptions
            val hasOptionalQuery = op.queryParams.any { !it.required }
            val optionsArg = if (hasOptionalQuery) "${optionsAccess(op)}toPaginationOptions()" else CAP_ONLY_OPTIONS

            sb.appendLine("        return requestPaginated(info, $optionsArg, requestOptions, {")
            sb.appendLine("            httpGet($pathWithQuery, operationName = info.operation)")
            sb.appendLine("        }) { body ->")
            sb.appendLine("            ${bareArrayDecode(entityType)}")
            sb.appendLine("        }")
        } else if (op.returnsVoid) {
            sb.appendLine("        request(info, requestOptions, {")
            sb.append(generateHttpCall(op, pathWithQuery, streamingBody))
            sb.appendLine("        }) { Unit }")
        } else {
            // Main refuses an untyped response (checkTypedResponse) before any
            // service is emitted; the JsonElement fallback serves only the
            // emitter's own unit tests, which build operations with no schema.
            val entityType = responseModelType(op) ?: "JsonElement"
            val decodeType = if (op.returnsArray) "List<$entityType>" else entityType

            sb.appendLine("        return request(info, requestOptions, {")
            sb.append(generateHttpCall(op, pathWithQuery, streamingBody))
            sb.appendLine("        }) { body ->")
            val guard = if (op.mayBeEmpty) "if (body.isEmpty()) null else " else ""
            sb.appendLine("            ${guard}json.decodeFromString<$decodeType>(body)")
            sb.appendLine("        }")
        }

        sb.appendLine("    }")

        sb.append(generatePaginationOptionsOverload(op, returnType, modifier))

        if (hasPageSibling(op)) {
            sb.append(generatePageSibling(op, serviceName, modifier))
        }

        return sb.toString()
    }

    private fun appendOperationInfo(sb: StringBuilder, op: ParsedOperation, serviceName: String) {
        val projectParam = op.pathParams.find { it.name == "projectId" || it.name == "bucketId" }
        val resourceParam = op.pathParams.findLast { it.name != "projectId" && it.name != "bucketId" && (it.name.endsWith("Id") || it.name == "id") }
        val projectArg = if (projectParam != null) projectParam.name.snakeToCamelCase() else "null"
        val resourceArg = if (resourceParam != null) resourceParam.name.snakeToCamelCase() else "null"

        sb.appendLine("        val info = OperationInfo(")
        sb.appendLine("            service = \"$serviceName\",")
        sb.appendLine("            operation = \"${op.operationId}\",")
        sb.appendLine("            resourceType = \"${op.resourceType}\",")
        sb.appendLine("            isMutation = ${op.isMutation},")
        sb.appendLine("            projectId = $projectArg,")
        sb.appendLine("            resourceId = $resourceArg,")
        sb.appendLine("        )")
    }

    /**
     * Emits the call to a wrapped-pagination primitive — the walk's
     * `requestPaginatedWrapped` or the page sibling's `requestPageWrapped` —
     * with the item decoder and the wrapper's `buildResult`. Both methods of a
     * wrapped operation come from here, so they send the same first request and
     * decode the same way.
     *
     * Both halves of a wrapped response — the items array on every page, and
     * the remaining members — are decoded INSIDE the primitive, the second
     * through its `buildResult` lambda. Every accessor below therefore has to
     * fail as a SerializationException, the one type the primitive maps to SPEC
     * §6's statusless `api_error`: `decodeFromString<JsonObject>` for a body
     * that is not an object, `requiredMember` for an absent member, and
     * `decodeFromJsonElement` for a wrong-typed one. The `!!` and
     * `.jsonArray` this replaces raised NullPointerException and
     * IllegalArgumentException, which surfaced raw (#728).
     */
    private fun appendWrappedPaginatedCall(
        sb: StringBuilder,
        op: ParsedOperation,
        pathWithQuery: String,
        primitive: String,
        leadingArg: String,
        resultClassName: String,
        wrapperBodyName: String,
    ) {
        val entityType = responseModelType(op) ?: "JsonElement"
        val schema = api.getSchema(op.responseSchemaRef!!)
        val properties = schema?.get("properties")?.jsonObject ?: JsonObject(emptyMap())

        sb.appendLine("        return $primitive<$entityType, $resultClassName>(info, $leadingArg, {")
        sb.appendLine("            httpGet($pathWithQuery, operationName = info.operation)")
        sb.appendLine("        }, { body ->")
        val membersTree = "json.decodeFromString<JsonObject>(body).requiredMember(\"${op.paginationKey}\")"
        sb.appendLine("            json.decodeFromJsonElement<List<$entityType>>(")
        sb.appendLine("                $membersTree")
        sb.appendLine("            )")
        val hasWrapperMembers = properties.keys.any { it != op.paginationKey }
        sb.appendLine("        }) { ${if (hasWrapperMembers) wrapperBodyName else "_"}, items ->")
        if (hasWrapperMembers) {
            sb.appendLine("            val wrapper = json.decodeFromString<JsonObject>($wrapperBodyName)")
        }

        val constructorArgs = mutableListOf<String>()
        for (propName in properties.keys.sorted()) {
            val camelName = propName.snakeToCamelCase()
            if (propName == op.paginationKey) {
                constructorArgs.add("$camelName = items")
            } else {
                val propType = resolveWrapperPropertyType(op.responseSchemaRef!!, propName)
                constructorArgs.add("$camelName = json.decodeFromJsonElement<$propType>(wrapper.requiredMember(\"$propName\"))")
            }
        }

        sb.appendLine("            $resultClassName(")
        for ((i, arg) in constructorArgs.withIndex()) {
            val comma = if (i < constructorArgs.size - 1) "," else ""
            sb.appendLine("                $arg$comma")
        }
        sb.appendLine("            )")
        sb.appendLine("        }")
    }

    /**
     * The page sibling's name, its parameters with the interface's defaults
     * (the class strips them: an override may not restate one), and its return
     * type. The interface member and the class override both come from here.
     */
    private fun pageSiblingSignature(op: ParsedOperation): Triple<String, List<String>, String> {
        val isWrapped = op.paginationKey != null && !op.returnsArray
        val entityType = responseModelType(op) ?: "JsonElement"
        val returnType = if (isWrapped) buildPageResultClassName(op) else "Page<$entityType>"

        val parts = mutableListOf<String>()
        for (p in op.pathParams) parts += "${p.name.snakeToCamelCase()}: ${p.type}"
        // A walk-required query parameter is nullable here: a continuation
        // carries the query (SPEC section 8, steps 1 and 2d).
        for (q in op.queryParams.filter { it.required }) parts += "${q.name.snakeToCamelCase()}: ${q.type}? = null"
        if (op.queryParams.any { !it.required }) parts += "options: ${buildPageOptionsClassName(op)}? = null"
        parts += "continuation: String? = null"
        parts += "requestOptions: RequestOptions = RequestOptions.Default"
        return Triple(pageSiblingName(op), parts, returnType)
    }

    private fun pageSiblingKDoc(op: ParsedOperation): String {
        val sb = StringBuilder()
        val description = enrichDescription(summaryLine(op.description))
        val hasOptionalQuery = op.queryParams.any { !it.required }
        sb.appendLine("    /**")
        sb.appendLine("     * $description — one page.")
        sb.appendLine("     *")
        sb.appendLine("     * Sends exactly one request and returns that page's items with the")
        sb.appendLine("     * continuation for the next page; [${op.methodName}] walks every page instead.")
        sb.appendLine("     *")
        val ignored = if (op.queryParams.any { !it.required && it.name == "page" }) "filters and `page` are" else "filters are"
        sb.appendLine("     * A non-empty [continuation] wins: this call's $ignored ignored")
        sb.appendLine("     * and the request is the continuation as given, carrying its own query. An")
        sb.appendLine("     * empty or null continuation reads the first page from this call's arguments.")
        for (p in op.pathParams) {
            sb.appendLine("     * @param ${p.name.snakeToCamelCase()} ${p.description ?: "The ${p.name.toHumanReadable()}"}")
        }
        for (q in op.queryParams.filter { it.required }) {
            sb.appendLine("     * @param ${q.name.snakeToCamelCase()} ${q.description ?: q.name.toHumanReadable()}. Required unless a")
            sb.appendLine("     *   [continuation] is given: it carries the query. Missing with none, a [BasecampException.Usage].")
        }
        if (hasOptionalQuery) {
            sb.appendLine("     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.")
            if (op.queryParams.any { !it.required && it.name == "page" }) {
                sb.appendLine("     *   A positive `page` starts the page reads at that page; zero or negative pins none.")
            }
        }
        sb.appendLine("     * @param continuation The [Page.next] of a previous page of this operation, or null")
        sb.appendLine("     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any")
        sb.appendLine("     *   request unless it is an absolute URL on the configured base URL's origin whose")
        sb.appendLine("     *   path is the one this call's path parameters build.")
        sb.appendLine("     * @param requestOptions Per-call options carried to the transport on the request this call makes")
        sb.appendLine("     */")
        return sb.toString()
    }

    /**
     * Emits the page sibling of a link-paginated operation (SPEC section 8,
     * "Single-Page Reads"): the walking method's name with `Page` appended,
     * its path and required query parameters, its optional query parameters in
     * a `<OperationId>PageOptions` that carries no item cap, and a trailing
     * `continuation`. It reads one page through `requestPage` /
     * `requestPageWrapped` with the same first request the walk sends. On the
     * class it is an `override` (`final override` in an open class) of the
     * `<Name>Api` member.
     */
    private fun generatePageSibling(op: ParsedOperation, serviceName: String, modifier: String): String {
        val sb = StringBuilder()
        val (name, parts, returnType) = pageSiblingSignature(op)
        val isWrapped = op.paginationKey != null && !op.returnsArray
        val entityType = responseModelType(op) ?: "JsonElement"

        sb.appendLine()
        sb.append(pageSiblingKDoc(op))
        if (op.queryParams.any { it.deprecated }) {
            sb.appendLine("    @Suppress(\"DEPRECATION\")")
        }
        // The interface declares the defaults; an override may not repeat them.
        sb.appendLine("    $modifier suspend fun $name(${parts.joinToString(", ").withoutDefaults()}): $returnType {")
        for (q in op.queryParams.filter { it.required }) {
            val camel = q.name.snakeToCamelCase()
            sb.appendLine("        requireUnlessContinuation(continuation, \"$camel\", $camel)")
        }
        appendOperationInfo(sb, op, serviceName)

        val pathExpr = buildPathExpression(op)
        val hasQueryParams = op.queryParams.isNotEmpty()
        if (hasQueryParams) {
            sb.append(generateQueryBuilding(op, "options?.", positivePageOnly = true))
        }
        val pathWithQuery = if (hasQueryParams) withQuery(pathExpr) else pathExpr

        if (isWrapped) {
            appendWrappedPaginatedCall(
                sb, op, pathWithQuery,
                primitive = "requestPageWrapped",
                leadingArg = "continuation, $pathExpr, requestOptions",
                resultClassName = returnType,
                wrapperBodyName = "pageBody",
            )
        } else {
            sb.appendLine("        return requestPage(info, continuation, $pathExpr, requestOptions, {")
            sb.appendLine("            httpGet($pathWithQuery, operationName = info.operation)")
            sb.appendLine("        }) { body ->")
            sb.appendLine("            ${bareArrayDecode(entityType)}")
            sb.appendLine("        }")
        }
        sb.appendLine("    }")
        return sb.toString()
    }

    /**
     * Refuses a link sibling (SPEC.md §24) whose name another method of the
     * service already holds — an id-addressed method, or a second sibling. A
     * collision would either fail to compile or, worse, overload a name so a
     * call resolves to a method the caller did not mean.
     */
    fun checkLinkSiblingNames(service: ServiceDefinition) {
        val taken = service.operations.map { it.methodName }.toMutableSet()
        for (op in service.operations) {
            if (op.linkAction == null) continue
            val sibling = linkSiblingName(op)
            require(taken.add(sibling)) {
                "${service.className}: link sibling $sibling of ${op.operationId} collides with another method of the service"
            }
        }
    }

    private fun linkSiblingName(op: ParsedOperation): String = "${op.methodName}ByLink"

    /**
     * The link sibling's parameters as the interface declares them: the kind's
     * link value in place of every path parameter, the id-addressed method's
     * body parameters, and `requestOptions` with its default. The class
     * override strips the defaults; both come from here, so they cannot drift.
     */
    private fun linkSiblingParams(op: ParsedOperation): String {
        val linkClass = LinkEmitter.className(op.linkAction!!.kind)
        val bodyOnly = op.copy(pathParams = emptyList(), queryParams = emptyList())
        return withRequestOptionsParam((listOf("link: $linkClass") + buildParams(bodyOnly).split(", ").filter { it.isNotEmpty() }).joinToString(", "))
    }

    /** The link sibling's KDoc, shared by the interface member and the class override. */
    private fun linkSiblingKDoc(op: ParsedOperation): String {
        val action = op.linkAction!!
        val linkClass = LinkEmitter.className(action.kind)
        val description = enrichDescription(summaryLine(op.description))
        val sb = StringBuilder()
        sb.appendLine("    /**")
        sb.appendLine("     * $description")
        sb.appendLine("     *")
        sb.appendLine("     * Sent to a server-provided [$linkClass] rather than an id-built path (SPEC.md §24).")
        sb.appendLine("     * The link must be on the configured origin (or its app host), for this account,")
        sb.appendLine("     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.")
        sb.appendLine("     * @param link The ${action.kind} link, as read from a model or persisted")
        if (op.bodyProperties.isNotEmpty() && op.bodyContentType == "json") {
            sb.appendLine("     * @param body Request body")
        }
        sb.appendLine("     * @param requestOptions Per-call options carried to the transport on every request this call makes")
        sb.appendLine("     */")
        return sb.toString()
    }

    /**
     * Emits the link sibling of an operation carrying `x-basecamp-link-action`
     * (SPEC.md §24 "Link Siblings").
     *
     * The kind's link value replaces every path parameter, the account id
     * included; the body parameters are exactly the id-addressed method's; the
     * return type is its return type. The link is validated FIRST, before the
     * OperationInfo exists and so before any hook can fire, and the validated URL
     * then goes through the same `httpX` primitive and `request(info,
     * requestOptions, …)` call the id-addressed method makes — same auth, hooks,
     * retry keyed by the operation id, per-call request options, request
     * executor (SPEC.md §13), error mapping and decoding — with the operation's
     * own OperationInfo. A refused link never reaches the executor.
     * No id is parsed back out of the link, so projectId/resourceId stay null.
     */
    private fun generateLinkSibling(op: ParsedOperation, serviceName: String, extensible: Boolean): String {
        val action = op.linkAction!!
        val sb = StringBuilder()
        // The interface declares the defaults; an override may not repeat them.
        val params = linkSiblingParams(op).withoutDefaults()
        val returnType = buildReturnType(op)
        // `final override` in an open class keeps the sibling as closed as before.
        val modifier = if (extensible) "final override" else "override"

        sb.append(linkSiblingKDoc(op))
        sb.appendLine("    $modifier suspend fun ${linkSiblingName(op)}($params): $returnType {")
        sb.appendLine("        val target = linkTarget(link.url, \"${action.kind}\", \"${action.pathSuffix}\")")
        sb.appendLine("        val info = OperationInfo(")
        sb.appendLine("            service = \"$serviceName\",")
        sb.appendLine("            operation = \"${op.operationId}\",")
        sb.appendLine("            resourceType = \"${op.resourceType}\",")
        sb.appendLine("            isMutation = ${op.isMutation},")
        sb.appendLine("            projectId = null,")
        sb.appendLine("            resourceId = null,")
        sb.appendLine("        )")
        if (op.returnsVoid) {
            sb.appendLine("        request(info, requestOptions, {")
            sb.append(generateHttpCall(op, "target"))
            sb.appendLine("        }) { Unit }")
        } else {
            val entityType = responseModelType(op)
            val decodeType = when {
                entityType != null && op.returnsArray -> "List<$entityType>"
                entityType != null -> entityType
                else -> "JsonElement"
            }
            sb.appendLine("        return request(info, requestOptions, {")
            sb.append(generateHttpCall(op, "target"))
            sb.appendLine("        }) { body ->")
            sb.appendLine("            json.decodeFromString<$decodeType>(body)")
            sb.appendLine("        }")
        }
        sb.appendLine("    }")
        return sb.toString()
    }

    /**
     * The item decoder of a bare-array page, shared by the walk's
     * `requestPaginated` and the page sibling's `requestPage` so both decode
     * alike.
     */
    private fun bareArrayDecode(entityType: String): String = "json.decodeFromString<List<$entityType>>(body)"

    /**
     * Emits the source-compatibility overload for an operation that gained its
     * first optional query parameter.
     *
     * Such an operation used to take `options: PaginationOptions? = null` and now
     * needs an `<Operation>Options` to carry its query parameters. Replacing the
     * parameter outright would be a source break, which the pre-1.0 policy in
     * kotlin/README.md forbids, so the OLD signature is kept verbatim as the
     * defaulted overload and the new options class arrives beside it. Every call
     * shape that compiled before still compiles: `list(id)`, `list(id, null)`,
     * `list(id, PaginationOptions(maxItems = 3))`, and — the reason the parameter
     * stays nullable — `list(id, aPaginationOptionsVariable)` whatever its
     * nullability.
     *
     * The new options class is therefore non-null and undefaulted: two defaulted
     * one-argument candidates would make a bare `list(id)` ambiguous. A caller
     * wanting "no options" uses the compatibility overload, which is what the
     * default already does.
     *
     * Emitted ONLY for the operations that actually made that move, listed in
     * [PAGINATION_OPTIONS_COMPAT_OVERLOADS]. An operation that already had its
     * own options class needs no bridge, and emitting one anyway would leave two
     * applicable one-argument candidates — enough to make an untyped callable
     * reference like `client.bookmarks::listMyBookmarks` ambiguous.
     */
    private fun generatePaginationOptionsOverload(op: ParsedOperation, returnType: String, modifier: String? = null): String {
        if (op.operationId !in PAGINATION_OPTIONS_COMPAT_OVERLOADS) return ""

        val hasOptionalQuery = op.queryParams.any { !it.required }
        val hasPagination = op.hasPagination && op.returnsArray
        val isWrappedPaginated = op.hasPagination && op.paginationKey != null && !op.returnsArray
        if (!hasOptionalQuery || !(hasPagination || isWrappedPaginated)) return ""

        val optionsClassName = "${op.operationId}Options"
        val leading = mutableListOf<String>()
        for (p in op.pathParams) {
            leading += p.name.snakeToCamelCase()
        }
        for (q in op.queryParams.filter { it.required }) {
            leading += q.name.snakeToCamelCase()
        }
        val declared = buildParams(op).split(", ").filter { it.isNotEmpty() }
        // Reuse the primary signature minus its trailing options parameter.
        // On the class (modifier given) it is an override, which may not
        // restate the interface's default.
        val optionsDecl = if (modifier == null) "options: PaginationOptions? = null" else "options: PaginationOptions?"
        val requestOptionsDecl = if (modifier == null) REQUEST_OPTIONS_PARAM else REQUEST_OPTIONS_PARAM.removeSuffix(REQUEST_OPTIONS_DEFAULT)
        val paramDecls = declared.dropLast(1) + optionsDecl + requestOptionsDecl
        // `page` rides across too when the operation declares one: PaginationOptions
        // gained it in #566, and dropping it here would hand the compat overload
        // the exact bug that issue fixed — a pinned page auto-paginating the whole
        // collection because neither the query string nor the pagination options
        // ever saw it.
        val pageArg = if (op.queryParams.any { !it.required && it.name == "page" }) ", page = options?.page" else ""
        val forwarded = (leading + "$optionsClassName(maxItems = options?.maxItems$pageArg)" + "requestOptions").joinToString(", ")

        val sb = StringBuilder()
        sb.appendLine()
        sb.appendLine("    /**")
        sb.appendLine("     * Source-compatibility overload: the signature this operation had before")
        sb.appendLine("     * it gained query parameters of its own.")
        sb.appendLine("     *")
        sb.appendLine("     * Prefer [$optionsClassName], which also carries this operation's query")
        sb.appendLine("     * parameters. This overload forwards maxItems and leaves them unset.")
        sb.appendLine("     *")
        sb.appendLine("     * Because two candidates now apply, an *untyped* callable reference to")
        sb.appendLine("     * [${op.methodName}] needs an expected type to disambiguate.")
        sb.appendLine("     */")
        val prefix = if (modifier == null) "" else "$modifier "
        sb.appendLine("    ${prefix}suspend fun ${op.methodName}(${paramDecls.joinToString(", ")}): $returnType =")
        sb.appendLine("        ${op.methodName}($forwarded)")
        return sb.toString()
    }

    /**
     * How the generated body reaches into `options`: safely for the usual
     * nullable parameter, directly for an operation carrying a
     * PaginationOptions bridge, whose own options class is non-null. A safe call
     * on a non-null receiver is a warning, and the SDK builds with
     * allWarningsAsErrors.
     */
    private fun optionsAccess(op: ParsedOperation): String =
        if (op.operationId in PAGINATION_OPTIONS_COMPAT_OVERLOADS) "options." else "options?."

    /**
     * Generates query string building code that calls BaseService.buildQueryString().
     * E.g.:
     *     val qs = buildQueryString(
     *         "query" to query,
     *         "sort" to options?.sort,
     *     )
     *
     * @param positivePageOnly send an optional `page` only when it is
     *   positive: zero and negative pin no page (SPEC section 8). Set for
     *   every walk and page sibling; an unpaginated read sends `page` as given.
     */
    private fun generateQueryBuilding(
        op: ParsedOperation,
        optionsPrefix: String = optionsAccess(op),
        positivePageOnly: Boolean = false,
    ): String {
        val sb = StringBuilder()
        sb.appendLine("        val qs = buildQueryString(")
        for (q in op.queryParams) {
            val camelName = q.name.snakeToCamelCase()
            val accessor = when {
                q.required -> camelName
                positivePageOnly && q.name == "page" -> "$optionsPrefix$camelName?.takeIf { it > 0 }"
                else -> "$optionsPrefix$camelName"
            }
            sb.appendLine("            \"${q.name}\" to $accessor,")
        }
        sb.appendLine("        )")
        return sb.toString()
    }

    /**
     * The prepared sibling of a raw-body operation's [RequestBody] overload
     * (SPEC §13 "Prepared Requests"): `prepare<Method>`, the same request —
     * path, query, headers, body — built and authorized but not sent, for a
     * transfer service (WorkManager, a background session) to send. Built from
     * the same path expression as the method it shadows, so the two cannot
     * address different routes; the decoder is the operation's own.
     */
    private fun generatePreparedMethod(op: ParsedOperation, serviceName: String): String {
        val sb = StringBuilder()
        val returnType = buildReturnType(op)
        val params = withRequestOptionsParam(buildParams(op, streamingBody = true))
        val name = "prepare" + op.methodName.replaceFirstChar { it.uppercase() }

        sb.appendLine("    /**")
        sb.appendLine("     * Builds the ${op.methodName} request without sending it, for a transfer service to send (SPEC §13 \"Prepared Requests\").")
        for (p in op.pathParams) {
            sb.appendLine("     * @param ${p.name.snakeToCamelCase()} ${p.description ?: "The ${p.name.toHumanReadable()}"}")
        }
        sb.appendLine("     * @param body The file or stream to upload, with its MIME type")
        for (q in op.queryParams.filter { it.required }) {
            sb.appendLine("     * @param ${q.name.snakeToCamelCase()} ${q.description ?: q.name.toHumanReadable()}")
        }
        sb.appendLine("     * @param requestOptions Per-call options; their headers ride on the prepared request")
        sb.appendLine("     */")
        sb.appendLine("    suspend fun $name($params): PreparedRequest<$returnType> {")
        appendOperationInfo(sb, op, serviceName)
        val pathExpr = buildPathExpression(op)
        val pathWithQuery = if (op.queryParams.isNotEmpty()) {
            sb.append(generateQueryBuilding(op))
            "$pathExpr + qs"
        } else {
            pathExpr
        }
        val decoder = if (op.returnsVoid) "{ }" else "{ body -> json.decodeFromString<$returnType>(body) }"
        sb.appendLine("        return prepare(info, requestOptions, \"${op.httpMethod}\", $pathWithQuery, body) $decoder")
        sb.appendLine("    }")
        return sb.toString()
    }

    /**
     * The internal partial sibling of an operation that declares explicit
     * clears (SPEC section 18, Explicit Clears): `<method>Partial`, the same
     * request and the same hook identity as the public method, but its body
     * ([partialBodyClassName], every member optional) sends exactly the members
     * set: no explicit clears, no `explicitClearDefaults` fill, and no required
     * member. A request that sets nothing is sent as it is. Internal, so it is
     * off the `<Name>Api` interface and reachable only from the SDK's own
     * composites (the hand-written service subclasses).
     */
    private fun generatePartialSibling(op: ParsedOperation, serviceName: String): String {
        require(op.httpMethod in setOf("PUT", "POST") && op.bodyContentType == "json" && op.bodyProperties.isNotEmpty()) {
            "${op.operationId}: a partial sibling needs a JSON request body"
        }
        require(op.queryParams.isEmpty()) { "${op.operationId}: a partial sibling with query parameters is not supported" }
        val sb = StringBuilder()
        val returnType = buildReturnType(op)
        val name = partialSiblingName(op)
        val params = (op.pathParams.map { "${it.name.snakeToCamelCase()}: ${it.type}" } +
            "body: ${partialBodyClassName(op)}" +
            "requestOptions: RequestOptions$REQUEST_OPTIONS_DEFAULT").joinToString(", ")
        sb.appendLine("    /**")
        sb.appendLine("     * [${op.methodName}], sending only the members [body] sets: no explicit clears and")
        sb.appendLine("     * no required member. The SDK's update and edit composites send through it.")
        sb.appendLine("     */")
        sb.appendLine("    internal suspend fun $name($params): $returnType {")
        appendOperationInfo(sb, op, serviceName)
        val pathExpr = buildPathExpression(op)
        if (op.returnsVoid) {
            sb.appendLine("        request(info, requestOptions, {")
            sb.append(generateHttpCall(op, pathExpr, partial = true))
            sb.appendLine("        }) { Unit }")
        } else {
            val entityType = responseModelType(op) ?: "JsonElement"
            val decodeType = if (op.returnsArray) "List<$entityType>" else entityType
            sb.appendLine("        return request(info, requestOptions, {")
            sb.append(generateHttpCall(op, pathExpr, partial = true))
            sb.appendLine("        }) { body ->")
            sb.appendLine("            json.decodeFromString<$decodeType>(body)")
            sb.appendLine("        }")
        }
        sb.appendLine("    }")
        return sb.toString()
    }

    private fun generateHttpCall(
        op: ParsedOperation, pathWithQuery: String, streamingBody: Boolean = false, partial: Boolean = false,
    ): String {
        val sb = StringBuilder()

        when (op.httpMethod) {
            "GET" -> sb.appendLine("            httpGet($pathWithQuery, operationName = info.operation)")
            "POST" -> {
                if (op.bodyContentType == "octet-stream" && streamingBody) {
                    sb.appendLine("            httpPostBody($pathWithQuery, body, operationName = info.operation)")
                } else if (op.bodyContentType == "octet-stream") {
                    sb.appendLine("            httpPostBinary($pathWithQuery, data, contentType, operationName = info.operation)")
                } else if (op.bodyContentType == "json" && op.bodyProperties.isNotEmpty()) {
                    sb.appendLine("            httpPost($pathWithQuery, json.encodeToString(${buildBodySerializer(op, partial)}), operationName = info.operation)")
                } else {
                    sb.appendLine("            httpPost($pathWithQuery, operationName = info.operation)")
                }
            }
            "PUT" -> {
                if (op.bodyContentType == "octet-stream" && streamingBody) {
                    sb.appendLine("            httpPutBody($pathWithQuery, body, operationName = info.operation)")
                } else if (op.bodyContentType == "octet-stream") {
                    sb.appendLine("            httpPutBinary($pathWithQuery, data, contentType, operationName = info.operation)")
                } else if (op.bodyContentType == "multipart") {
                    val field = op.multipartFieldName ?: "file"
                    sb.appendLine("            httpPutMultipart($pathWithQuery, \"$field\", data, filename, contentType, operationName = info.operation)")
                } else {
                    val bodyArg = if (op.bodyContentType == "json" && op.bodyProperties.isNotEmpty()) {
                        ", json.encodeToString(${buildBodySerializer(op, partial)})"
                    } else {
                        ""
                    }
                    sb.appendLine("            httpPut($pathWithQuery$bodyArg, operationName = info.operation)")
                }
            }
            "DELETE" -> sb.appendLine("            httpDelete($pathWithQuery, operationName = info.operation)")
            "PATCH" -> {
                val bodyArg = if (op.bodyContentType == "json" && op.bodyProperties.isNotEmpty()) {
                    ", json.encodeToString(${buildBodySerializer(op)})"
                } else {
                    ""
                }
                sb.appendLine("            httpPut($pathWithQuery$bodyArg, operationName = info.operation)")
            }
        }

        return sb.toString()
    }

    /**
     * Appends the built query string `qs` (empty, or `?` and the pairs) to a path
     * expression. A path whose URI already carries a literal query
     * (UngroupTodolistGroup's `?ungroup=true`) joins the pairs with `&`: a second
     * `?` would make the pairs part of the literal's value.
     */
    private fun withQuery(pathExpr: String): String =
        if (pathExpr.contains('?')) "$pathExpr + qs.replaceFirst('?', '&')" else "$pathExpr + qs"

    private fun buildPathExpression(op: ParsedOperation): String {
        // Replace path params like {projectId} with $projectId
        var path = op.path
        for (p in op.pathParams) {
            val name = p.name.snakeToCamelCase()
            val expression = if (p.type == "String") "pathSegment($name)" else name
            path = path.replace("{${p.name}}", "\${$expression}")
        }
        return "\"$path\""
    }

    /**
     * The body builder. [partial]: the `<method>Partial` sibling's, which puts
     * exactly the members set: no explicit clears, and no required member
     * sent unconditionally.
     */
    private fun buildBodySerializer(op: ParsedOperation, partial: Boolean = false): String {
        // Build a JsonObject from the body properties
        val props = op.bodyProperties
        if (props.isEmpty()) return "kotlinx.serialization.json.JsonObject(emptyMap())"

        val sb = StringBuilder()
        sb.appendLine("kotlinx.serialization.json.buildJsonObject {")
        if (partial) {
            for (p in props) {
                val name = p.name.snakeToCamelCase()
                sb.appendLine("                body.$name?.let { put(\"${p.name}\", ${jsonPutExpression(p.type, "it")}) }")
            }
            sb.append("            }")
            return sb.toString()
        }
        // Explicit clears (x-basecamp-write-semantics.explicitClears): an unset
        // listed member goes out as its clear ("", [] or false), or as its
        // default source's value when that is set, so a replace never relies
        // on the server clearing what a body omits. A body with a required
        // member always has one set; without one, a call that set nothing is
        // sent as is (an empty body stays the server's to refuse), so the fill
        // is guarded on any member being set. content_version is a
        // precondition, not something to write, so alone it fills nothing.
        val guarded = op.explicitClears.isNotEmpty() && props.none { it.required }
        if (guarded) {
            val anySet = props.filter { it.name != "content_version" }.joinToString(" || ") { "body.${it.name.snakeToCamelCase()} != null" }
            sb.appendLine("                val fillClears = $anySet")
        }
        for (p in props) {
            val camelName = p.name.snakeToCamelCase()
            val accessor = "body.$camelName"
            when {
                p.name in op.explicitClears -> {
                    // One unconditional put whose value falls back with ?:,
                    // never `?.let { put } ?: put(clear)`: put returns the
                    // previous value (null here), so that elvis would always
                    // fire and the clear would overwrite the caller's value.
                    val source = op.explicitClearDefaults[p.name]?.let { "body.${it.snakeToCamelCase()} ?: " } ?: ""
                    val value = "($accessor ?: $source${explicitClearLiteral(op, p)})"
                    val put = "put(\"${p.name}\", ${jsonPutExpression(p.type, value)})"
                    if (guarded) {
                        sb.appendLine("                if (fillClears) $put")
                    } else {
                        sb.appendLine("                $put")
                    }
                }
                !p.required -> {
                    sb.appendLine("                $accessor?.let { put(\"${p.name}\", ${jsonPutExpression(p.type, "it")}) }")
                }
                else -> {
                    sb.appendLine("                put(\"${p.name}\", ${jsonPutExpression(p.type, accessor)})")
                }
            }
        }
        sb.append("            }")
        return sb.toString()
    }

    /** The clear an unset [p] is sent as: `""`, `[]` or `false` by its type (OperationParser refused any other). */
    private fun explicitClearLiteral(op: ParsedOperation, p: BodyProperty): String = when {
        p.type == "String" -> "\"\""
        p.type == "Boolean" -> "false"
        p.type.startsWith("List<") -> "emptyList()"
        else -> error("${op.operationId}: explicitClears member \"${p.name}\" of type ${p.type} has no clear spelling")
    }

    private fun jsonPutExpression(type: String, accessor: String): String = when (type) {
        "String" -> "kotlinx.serialization.json.JsonPrimitive($accessor)"
        "Int", "Long" -> "kotlinx.serialization.json.JsonPrimitive($accessor)"
        "Boolean" -> "kotlinx.serialization.json.JsonPrimitive($accessor)"
        "Double" -> "kotlinx.serialization.json.JsonPrimitive($accessor)"
        "JsonObject" -> "$accessor"
        ID_CHANGE_TYPE -> "$accessor.toJson()"
        // An open enum sends its raw string, known or not (SPEC.md §10).
        in openEnumNames -> "kotlinx.serialization.json.JsonPrimitive($accessor.value)"
        else -> {
            if (type == "List<JsonObject>") {
                "kotlinx.serialization.json.JsonArray($accessor)"
            } else if (type.startsWith("List<")) {
                "kotlinx.serialization.json.JsonArray($accessor.map { kotlinx.serialization.json.JsonPrimitive(it) })"
            } else {
                "kotlinx.serialization.json.JsonPrimitive($accessor.toString())"
            }
        }
    }

    private fun buildReturnType(op: ParsedOperation): String {
        if (op.returnsVoid) return "Unit"

        // Wrapped pagination returns a result data class
        if (op.hasPagination && op.paginationKey != null && !op.returnsArray) {
            return buildWrappedResultClassName(op)
        }

        val entityType = responseModelType(op)

        return when {
            entityType != null && op.returnsArray && op.hasPagination -> "ListResult<$entityType>"
            entityType != null && op.returnsArray -> "List<$entityType>"
            op.returnsArray && op.hasPagination -> "ListResult<JsonElement>"
            entityType != null -> if (op.mayBeEmpty) "$entityType?" else entityType
            else -> "JsonElement"
        }
    }

    /**
     * Appends the trailing per-call [REQUEST_OPTIONS_PARAM] (SPEC.md §13
     * "Per-Call Request Options") every generated operation takes. Kept out of
     * [buildParams] because the PaginationOptions bridge reuses that list minus
     * its LAST entry, the operation's own options parameter.
     */
    private fun withRequestOptionsParam(params: String): String =
        if (params.isEmpty()) REQUEST_OPTIONS_PARAM else "$params, $REQUEST_OPTIONS_PARAM"

    private fun buildParams(op: ParsedOperation, streamingBody: Boolean = false): String {
        val parts = mutableListOf<String>()

        // Path params
        for (p in op.pathParams) {
            parts += "${p.name.snakeToCamelCase()}: ${p.type}"
        }

        // Body param
        if (op.bodyContentType == "json" && op.bodyProperties.isNotEmpty()) {
            val bodyClassName = buildBodyClassName(op)
            parts += "body: $bodyClassName"
        }

        // Binary upload
        if (op.bodyContentType == "octet-stream" && streamingBody) {
            parts += "body: RequestBody"
        } else if (op.bodyContentType == "octet-stream") {
            parts += "data: ByteArray"
            parts += "contentType: String"
        }

        // Multipart file upload
        if (op.bodyContentType == "multipart") {
            parts += "data: ByteArray"
            parts += "filename: String"
            parts += "contentType: String"
        }

        // Required query params
        for (q in op.queryParams.filter { it.required }) {
            parts += "${q.name.snakeToCamelCase()}: ${q.type}"
        }

        // Optional: query params + pagination
        val hasOptionalQuery = op.queryParams.any { !it.required }
        val hasPagination = op.hasPagination && op.returnsArray
        val isWrappedPaginated = op.hasPagination && op.paginationKey != null && !op.returnsArray
        if (hasOptionalQuery || hasPagination || isWrappedPaginated) {
            val optionsClassName = buildOptionsClassName(op, hasPagination || isWrappedPaginated, hasOptionalQuery)
            // An operation that kept a PaginationOptions bridge keeps the OLD
            // signature — `options: PaginationOptions? = null` — as the defaulted
            // one, so every call shape that compiled before still does, `null`
            // literal and nullable variable alike. Its own options class then has
            // to arrive non-null and undefaulted, or a bare `list(id)` would have
            // two applicable candidates. See generatePaginationOptionsOverload.
            parts += if (op.operationId in PAGINATION_OPTIONS_COMPAT_OVERLOADS) {
                "options: $optionsClassName"
            } else {
                "options: $optionsClassName? = null"
            }
        }

        return parts.joinToString(", ")
    }

    private fun buildBodyClassName(op: ParsedOperation): String =
        "${op.operationId}Body"

    private fun buildOptionsClassName(op: ParsedOperation, hasPagination: Boolean, hasOptionalQuery: Boolean): String =
        when {
            hasPagination && !hasOptionalQuery -> "PaginationOptions"
            else -> "${op.operationId}Options"
        }

    private fun enrichDescription(desc: String): String {
        var result = desc.replace(Regex("""\s*\(returns \d+ [^)]+\)"""), "")
        if (result.startsWith("Trash ", ignoreCase = true) && !result.contains("can be recovered", ignoreCase = true)) {
            result += ". Trashed items can be recovered."
        }
        return result
    }

    private fun hasPageSibling(op: ParsedOperation): Boolean = hasPageSiblingOp(op)

    /**
     * Refuses a service in which a page sibling's name is already taken by a
     * method of a different operation. Kotlin would accept most such pairs as
     * overloads, and a caller asking for one page could then resolve to an
     * unrelated operation, so the generator stops instead. Sibling result and
     * options classes are checked the same way.
     */
    internal fun checkPageSiblingNames(service: ServiceDefinition) {
        for (op in service.operations.filter { hasPageSibling(it) }) {
            val sibling = pageSiblingName(op)
            val clash = service.operations.firstOrNull { it.methodName == sibling }
            require(clash == null) {
                "${service.name}: page sibling ${sibling}() of ${op.operationId} collides with the method of ${clash!!.operationId}"
            }
            val takenClasses = service.operations.flatMap {
                listOf(buildWrappedResultClassName(it), "${it.operationId}Options", "${it.operationId}Body")
            }.toSet()
            val isWrapped = op.paginationKey != null && !op.returnsArray
            val siblingClasses = listOfNotNull(
                buildPageResultClassName(op).takeIf { isWrapped },
                buildPageOptionsClassName(op).takeIf { op.queryParams.any { q -> !q.required } },
            )
            for (cls in siblingClasses) {
                require(cls !in takenClasses) {
                    "${service.name}: page sibling class $cls of ${op.operationId} collides with an existing generated class"
                }
            }
        }
    }

    /** The page sibling's method name: the walking method's, with `Page` appended. */
    internal fun pageSiblingName(op: ParsedOperation): String = "${op.methodName}Page"

    private fun buildPageResultClassName(op: ParsedOperation): String = pageResultClassName(op)

    private fun buildPageOptionsClassName(op: ParsedOperation): String = pageOptionsClassName(op)

    private fun buildWrappedResultClassName(op: ParsedOperation): String = wrappedResultClassName(op)

    /**
     * Generates a data class for wrapped pagination results.
     * Wrapper fields get their resolved types; the pagination key gets ListResult<EntityType>.
     */
    private fun generateWrappedResultClass(op: ParsedOperation, page: Boolean = false): String {
        val sb = StringBuilder()
        val className = if (page) buildPageResultClassName(op) else buildWrappedResultClassName(op)
        val itemsType = if (page) "Page" else "ListResult"
        val schema = api.getSchema(op.responseSchemaRef!!) ?: return ""
        val properties = schema["properties"]?.jsonObject ?: return ""

        val entityType = responseModelType(op) ?: "JsonElement"

        if (page) {
            sb.appendLine("/**")
            sb.appendLine(" * One page of ${op.operationId}: this response's wrapper members, with its")
            sb.appendLine(" * ${op.paginationKey} as a [Page].")
            sb.appendLine(" */")
        }
        sb.appendLine("data class $className(")
        val propNames = properties.keys.sorted()
        for ((i, propName) in propNames.withIndex()) {
            val camelName = propName.snakeToCamelCase()
            val comma = if (i < propNames.size - 1) "," else ""
            if (propName == op.paginationKey) {
                sb.appendLine("    val $camelName: $itemsType<$entityType>$comma")
            } else {
                val propType = resolveWrapperPropertyType(op.responseSchemaRef!!, propName)
                sb.appendLine("    val $camelName: $propType$comma")
            }
        }
        sb.appendLine(")")
        sb.appendLine()

        return sb.toString()
    }

    /**
     * The Kotlin type a response decodes into ([OpenApiParser.responseModelSchema]
     * under its model name), the item type for an array or a paged walk, or null
     * when the response has no model.
     */
    private fun responseModelType(op: ParsedOperation): String? =
        op.responseSchemaRef?.let { api.responseModelSchema(it, op.paginationKey) }?.let { api.modelTypeName(it) }

    /**
     * Refuses an operation with a body that would return untyped `JsonElement`:
     * a response the generator can find no model for. Swift types every such
     * response, and an untyped one enforces no contract at all, so a spec that
     * lies about its shape could not fail in Kotlin (#635).
     */
    fun checkTypedResponse(op: ParsedOperation) {
        val returnType = buildReturnType(op)
        // A wrapped walk's return type is its result class's name, which says
        // nothing of its items, so the model is checked directly as well.
        require(responseModelType(op) != null && "JsonElement" !in returnType) {
            "${op.operationId}: the response ${op.responseSchemaRef} resolves to no model (return type $returnType); " +
                "give it an object model or an array of one in the spec"
        }
    }

    /**
     * The deprecated alias that keeps a renamed result class's former name
     * compiling. The alias is the same type, so an `Api` implementation or a
     * caller written against the old name is unaffected.
     */
    private fun generateRenamedResultAlias(op: ParsedOperation, formerName: String): String {
        val current = buildReturnType(op)
        val model = op.responseSchemaRef?.let { api.responseModelSchema(it) }?.let { api.modelTypeName(it) }
        require(!op.returnsArray && !op.hasPagination && model == current) {
            "${op.operationId}: renamed result $formerName must alias the response's own model, not $current"
        }
        val reason = "Renamed $current, the name every SDK gives this response"
        return "@Deprecated(${kotlinStringLiteral(reason)}, ReplaceWith(${kotlinStringLiteral(current)}, ${kotlinStringLiteral("com.basecamp.sdk.generated.models.$current")}))\n" +
            "typealias $formerName = $current\n\n"
    }

    /**
     * Resolves a wrapper property's type from the response schema.
     * A $ref resolves to its model ([OpenApiParser.modelTypeName]), else JsonElement.
     */
    private fun resolveWrapperPropertyType(schemaRef: String, propName: String): String {
        val schema = api.getSchema(schemaRef) ?: return "JsonElement"
        val propObj = schema["properties"]?.jsonObject?.get(propName)?.jsonObject ?: return "JsonElement"

        // Direct $ref to a model
        val ref = propObj["\$ref"]?.jsonPrimitive?.contentOrNull
        if (ref != null) {
            val refName = api.resolveRef(ref)
            return api.modelTypeName(refName) ?: "JsonElement"
        }

        // Primitive types
        return api.schemaToKotlinType(propObj)
    }
}

private fun String.toHumanReadable(): String {
    if (endsWith("Id")) {
        return removeSuffix("Id")
            .replace(Regex("([a-z])([A-Z])"), "$1 $2")
            .lowercase() + " ID"
    }
    return replace("_", " ")
        .replace(Regex("([a-z])([A-Z])"), "$1 $2")
        .lowercase()
}


/** True for an operation whose walk is generated, so it gets a page sibling too. */
internal fun hasPageSiblingOp(op: ParsedOperation): Boolean =
    op.hasPagination && (op.returnsArray || op.paginationKey != null)

/**
 * The result class name of a wrapped or array-envelope operation.
 * E.g., "GetPersonProgress" → "PersonProgressResult"
 */
internal fun wrappedResultClassName(op: ParsedOperation): String {
    val base = op.operationId
        .removePrefix("Get")
        .removePrefix("List")
    return "${base}Result"
}

/** A wrapped page sibling's result class. E.g. "GetPersonProgress" → "PersonProgressPageResult". */
internal fun pageResultClassName(op: ParsedOperation): String =
    wrappedResultClassName(op).removeSuffix("Result") + "PageResult"

/** A page sibling's options class. E.g. "ListProjects" → "ListProjectsPageOptions". */
internal fun pageOptionsClassName(op: ParsedOperation): String = "${op.operationId}PageOptions"

/** The internal partial sibling of an explicit-clears operation: `replacePartial`, `replaceEntryPartial`. */
internal fun partialSiblingName(op: ParsedOperation): String = "${op.methodName}Partial"

/** The body class of [partialSiblingName]: `ReplaceTodoPartialBody`. */
internal fun partialBodyClassName(op: ParsedOperation): String = "${op.operationId}PartialBody"

/**
 * Refuses a spec in which a page sibling's class name (its `<Op>PageOptions`,
 * or a wrapped sibling's `<Base>PageResult`) is also an ordinary generated
 * name — any operation's `<Op>Options`, `<Op>Body` or result class, or an
 * operation id — or another page sibling's class name.
 *
 * Every generated service class and Types.kt share one package, so the check
 * spans all services. It runs before anything is emitted, from both
 * [ServiceEmitter]'s caller and [TypeEmitter.generateTypes], because the
 * emitters dedupe options classes by name: checking while emitting only works
 * in one order, and in the other an ordinary `<Op>PageOptions` is silently
 * skipped behind the sibling's class of the same name, leaving code that does
 * not compile.
 *
 * Ordinary result names are taken from every operation, not only those that
 * emit one today, so the check does not depend on how a later spec change
 * reclassifies an operation.
 */
internal fun checkPageSiblingClassNames(services: Collection<ServiceDefinition>) {
    val ops = services.flatMap { it.operations }.distinctBy { it.operationId }
    val ordinary = linkedMapOf<String, String>()
    for (op in ops) {
        ordinary.putIfAbsent(op.operationId, "the operation id ${op.operationId}")
        ordinary.putIfAbsent("${op.operationId}Options", "the options class of ${op.operationId}")
        ordinary.putIfAbsent("${op.operationId}Body", "the body class of ${op.operationId}")
        ordinary.putIfAbsent(wrappedResultClassName(op), "the result class of ${op.operationId}")
    }
    val pageNames = linkedMapOf<String, String>()
    for (op in ops.filter(::hasPageSiblingOp)) {
        val names = listOfNotNull(
            pageResultClassName(op).takeIf { op.paginationKey != null && !op.returnsArray },
            pageOptionsClassName(op).takeIf { op.queryParams.any { q -> !q.required } },
        )
        for (name in names) {
            val clash = ordinary[name] ?: pageNames[name]?.let { "the page sibling class of $it" }
            require(clash == null) {
                "page sibling class $name of ${op.operationId} collides with $clash"
            }
            pageNames[name] = op.operationId
        }
    }
}
