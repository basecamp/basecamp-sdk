package com.basecamp.sdk.generator

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonPrimitive
import java.io.File

/**
 * Kotlin SDK code generator.
 *
 * Reads openapi.json + behavior-model.json and generates:
 * - Model data classes (generated/models/)
 * - Service classes (generated/services/)
 * - Service types (body/options classes)
 * - Metadata.kt (per-operation retry config)
 * - ServiceAccessors.kt (AccountClient extension properties)
 *
 * Usage:
 *   ./gradlew :generator:run --args="--openapi ../openapi.json --behavior ../behavior-model.json --output sdk/src/commonMain/kotlin/com/basecamp/sdk/generated"
 */
const val OPTIONS_PARAM_ORDER_FILENAME = "options-param-order.json"

private const val COMMITTED_GENERATED_DIR = "sdk/src/commonMain/kotlin/com/basecamp/sdk/generated"

fun main(args: Array<String>) {
    var openapiPath = "../openapi.json"
    var behaviorPath = "../behavior-model.json"
    var verbsPath = "../spec/generated-verbs.json"
    var outputDir = COMMITTED_GENERATED_DIR
    // Read the constructor-order pin from the COMMITTED tree by default, even
    // when --output points elsewhere: it records the order already shipped, so
    // regenerating into a scratch directory must not reset it.
    var optionsOrderPath = "$COMMITTED_GENERATED_DIR/$OPTIONS_PARAM_ORDER_FILENAME"

    var i = 0
    while (i < args.size) {
        when (args[i]) {
            "--openapi" -> openapiPath = args[++i]
            "--behavior" -> behaviorPath = args[++i]
            "--verbs" -> verbsPath = args[++i]
            "--output" -> outputDir = args[++i]
            "--options-order" -> optionsOrderPath = args[++i]
        }
        i++
    }

    val openapiFile = File(openapiPath)
    require(openapiFile.exists()) { "OpenAPI file not found: ${openapiFile.absolutePath}" }

    val behaviorFile = File(behaviorPath)
    require(behaviorFile.exists()) { "Behavior model file not found: ${behaviorFile.absolutePath}" }

    val json = Json { ignoreUnknownKeys = true }
    val spec = collapseOpenEnums(json.parseToJsonElement(openapiFile.readText()) as JsonObject)
    val behaviorModel = json.parseToJsonElement(behaviorFile.readText()) as JsonObject

    val outputBase = File(outputDir)
    val modelsDir = File(outputBase, "models")
    val servicesDir = File(outputBase, "services")

    // NOTHING IS DELETED UNTIL EVERY FILE'S CONTENT EXISTS.
    //
    // The invariant is not "parse before delete" — that was the first repair and
    // it left the bug behind itself. It is that ANY code path able to refuse must
    // run before anything is destroyed, and parsing is only one such path:
    // semantic validation is another, and every `!!` on a field that might be
    // absent is a third. MetadataEmitter.parse dereferences required retry fields
    // with `!!` and used to run after the clean, so a malformed retry entry threw
    // with the committed tree already erased.
    //
    // Enumerating those paths and hoisting each one is a list that grows by one
    // per review round. Rendering into memory first is the shape that retires the
    // class: every emitter already returns a String, so the whole output can exist
    // before the first delete, and then no failure ANYWHERE in generation — named
    // or not, present or added next year — can destroy the committed tree. This is
    // the shape rust/generator/src/main.rs already uses (render to a
    // BTreeMap<PathBuf, String>, then write).
    val api = OpenApiParser(spec)
    val parser = OperationParser(api, PathItems.generatedVerbs(verbsPath))
    val services = parser.groupOperations()
    val optionsParamOrder = readOptionsParamOrder(File(optionsOrderPath))

    // file -> content, in emission order.
    val rendered = LinkedHashMap<File, String>()

    // 1. Entity models
    val modelEmitter = ModelEmitter(api)
    for ((schemaName, typeName) in TYPE_ALIASES) {
        val code = modelEmitter.generateModel(schemaName, typeName) ?: continue
        rendered[File(modelsDir, "$typeName.kt")] = code
        println("  model: $typeName.kt")
    }

    // Every operation's response model (an entity, or the response envelope
    // itself), then the models those and TYPE_ALIASES reach. Swift emits the
    // same set, so a response Swift types is typed here too.
    val allOperations = services.values.flatMap { it.operations }
    val responseModels = allOperations
        .mapNotNull { op -> op.responseSchemaRef?.let { api.responseModelSchema(it, op.paginationKey) } }
        .filter { it !in TYPE_ALIASES }
        .toSortedSet()
    // A wrapped-pagination envelope is not a model, but its members' models are.
    val scanRoots = TYPE_ALIASES.keys + responseModels + allOperations.mapNotNull { it.responseSchemaRef }
    val supportingModels = responseModels.associateWith { it } + findSupportingModels(api, scanRoots)
    for ((schemaName, typeName) in supportingModels) {
        if (typeName in TYPE_ALIASES.values) continue
        val code = modelEmitter.generateModel(schemaName, typeName) ?: continue
        rendered[File(modelsDir, "$typeName.kt")] = code
        println("  model: $typeName.kt (supporting)")
    }

    val modelCount = rendered.size
    println("Generated $modelCount models")

    // Open enums (SPEC.md §10): one class per enum component, emitted
    // whether or not a model references it (FirstWeekDay is request-only).
    val enumEmitter = EnumEmitter(api)
    val openEnums = api.openEnumSchemas()
    for ((enumName, values) in openEnums) {
        val enumFile = File(modelsDir, "$enumName.kt")
        require(!rendered.containsKey(enumFile)) { "open enum $enumName collides with a model" }
        rendered[enumFile] = enumEmitter.generateEnum(enumName, values)
        println("  enum: $enumName.kt (${values.size} values)")
    }
    println("Generated ${openEnums.size} open enums")

    // Deprecated former names (e.g. CardStep -> Subtask), as typealiases of a
    // model emitted above. One this generator cannot place fails the run, as in
    // every other SDK generator, rather than vanishing from the Kotlin SDK;
    // this is still the render phase, so nothing has been deleted yet.
    var aliasCount = 0
    for ((aliasName, target) in api.deprecatedAliasSchemas()) {
        val targetSchema = api.getSchema(target)
        fun refuse(problem: String): Nothing = error("deprecated alias $aliasName -> $target: $problem")
        when {
            targetSchema == null -> refuse("target schema does not exist")
            api.isDeprecatedAlias(targetSchema) ->
                refuse("target is itself a deprecated alias; point $aliasName at the model directly")
            !api.isObjectModel(targetSchema) -> refuse("target is not an object model")
        }
        val targetTypeName = TYPE_ALIASES[target] ?: supportingModels[target]
        if (targetTypeName == null || !rendered.containsKey(File(modelsDir, "$targetTypeName.kt"))) {
            refuse("target model was not emitted (neither TYPE_ALIASES nor a supporting model)")
        }
        val aliasFile = File(modelsDir, "$aliasName.kt")
        if (rendered.containsKey(aliasFile)) refuse("$aliasName collides with an existing model")
        rendered[aliasFile] = modelEmitter.generateDeprecatedAlias(aliasName, targetTypeName)
        aliasCount++
        println("  model: $aliasName.kt (deprecated alias of $targetTypeName)")
    }
    println("Generated $aliasCount deprecated aliases")

    // 1b. Server-provided link values (SPEC.md §24), one per LinkKind found in
    // the spec. Still the render phase: a malformed or unacted kind refuses here.
    val linkKinds = LinkEmitter.kinds(api, services.values)
    for (kind in linkKinds.keys) {
        val cls = LinkEmitter.className(kind)
        require(cls !in TYPE_ALIASES.values && cls !in supportingModels.values) {
            "link value class $cls collides with a model of the same name"
        }
    }
    val linksFile = File(modelsDir, "ServerLinks.kt")
    require(!rendered.containsKey(linksFile)) { "ServerLinks.kt collides with a model of the same name" }
    rendered[linksFile] = LinkEmitter.generate(linkKinds)
    println("  links: ServerLinks.kt (${linkKinds.size} kinds)")

    // 2. Service classes. Page sibling class names are checked across every
    // service before either emitter writes a line (see checkPageSiblingClassNames).
    checkPageSiblingClassNames(services.values)
    checkModelClassNames(services.values, rendered.keys.filter { it.parentFile == modelsDir }.map { it.nameWithoutExtension }.toSet())
    val serviceEmitter = ServiceEmitter(api)
    allOperations.filter { !it.returnsVoid }.forEach(serviceEmitter::checkTypedResponse)
    var opCount = 0
    for ((_, service) in services) {
        val fileName = "${service.name.toKebabCase()}.kt"
        rendered[File(servicesDir, fileName)] = serviceEmitter.generateService(service)
        opCount += service.operations.size
        println("  service: $fileName (${service.operations.size} operations)")
    }
    println("Generated ${services.size} services with $opCount operations")

    // 3. Body/options types
    val typeEmitter = TypeEmitter(optionsParamOrder, openEnums.map { it.first }.toSet())
    rendered[File(servicesDir, "Types.kt")] = typeEmitter.generateTypes(services)
    println("  types: Types.kt")

    // 3b. Re-pin the options-class constructor order. Written into the output
    // tree so a regenerate-and-diff drift gate compares it like any other
    // generated artifact; read (above) from the committed copy, which is the
    // shipped API's compatibility baseline.
    rendered[File(outputBase, OPTIONS_PARAM_ORDER_FILENAME)] =
        renderOptionsParamOrder(typeEmitter.emittedParamOrder())
    println("  order: $OPTIONS_PARAM_ORDER_FILENAME (${typeEmitter.emittedParamOrder().size} options classes)")

    // 4. Metadata.kt — the one that used to throw after the clean.
    val metadataEmitter = MetadataEmitter()
    val configs = metadataEmitter.parse(behaviorModel)
    rendered[File(outputBase, "Metadata.kt")] = metadataEmitter.generate(configs)
    println("  metadata: Metadata.kt (${configs.size} operations)")

    // 4b. CredentialResponses.kt: the operations whose response carries a
    // credential, which BaseService refuses to describe past a fixed message.
    val credentialOperations = credentialResponseOperations(api, allOperations)
    rendered[File(outputBase, CREDENTIAL_RESPONSES_FILENAME)] = renderCredentialResponses(credentialOperations)
    println("  credentials: $CREDENTIAL_RESPONSES_FILENAME (${credentialOperations.size} operations)")

    // 5. ServiceAccessors.kt
    rendered[File(outputBase, "ServiceAccessors.kt")] = ClientAccessorEmitter().generate(services)
    println("  accessors: ServiceAccessors.kt (${services.size} services)")

    // Everything is rendered. ONLY NOW is anything destroyed.
    modelsDir.mkdirs()
    servicesDir.mkdirs()
    modelsDir.listFiles { f -> f.extension == "kt" }?.forEach { it.delete() }
    servicesDir.listFiles { f -> f.extension == "kt" }?.forEach { it.delete() }
    File(outputBase, "Metadata.kt").delete()
    File(outputBase, "ServiceAccessors.kt").delete()
    File(outputBase, CREDENTIAL_RESPONSES_FILENAME).delete()

    for ((file, code) in rendered) {
        file.writeText(code)
    }

    println("\nDone! Generated to: ${outputBase.absolutePath}")
}

/**
 * Reads the shipped constructor order for options classes. A missing file is
 * not an error — it means no order has been pinned yet, and every class is
 * emitted in natural order and pinned from this run on.
 */
private fun readOptionsParamOrder(file: File): Map<String, List<String>> {
    if (!file.exists()) return emptyMap()
    val root = Json.parseToJsonElement(file.readText()) as JsonObject
    return root.mapValues { (_, v) -> v.jsonArray.map { it.jsonPrimitive.content } }
}

/**
 * Renders the pin. Hand-rolled rather than serialized so the on-disk shape is
 * fixed by this repo, not by kotlinx.serialization's pretty-printer: it is a
 * compatibility record read in diffs, and one array per class keeps a reorder
 * visible as a one-line change.
 */
private fun renderOptionsParamOrder(order: Map<String, List<String>>): String {
    val body = order.entries.joinToString(",\n") { (className, params) ->
        "  ${jsonString(className)}: [${params.joinToString(", ") { jsonString(it) }}]"
    }
    return "{\n$body\n}\n"
}

private fun jsonString(value: String): String = "\"" + value.replace("\\", "\\\\").replace("\"", "\\\"") + "\""

/**
 * Find the models the roots reach that are not roots themselves: every `$ref`
 * of a property, an array property's items, or a nullable `anyOf` union,
 * followed recursively (TodoParent, TodoBucket, PersonCompany, ...). The same
 * walk as Swift's collectEntitySchemas.
 */
internal const val CREDENTIAL_RESPONSES_FILENAME = "CredentialResponses.kt"

/**
 * The operations whose response schema reaches a member marked
 * `x-basecamp-sensitive` with category `credential` (the stream-ticket mint's
 * `ticket` and `url`), through `$ref`, properties, items, additional
 * properties and the `anyOf`/`allOf`/`oneOf` arms. PII categories don't
 * count: nearly every response carries a person's name, and those keep the
 * decoder's message with the body excerpt stripped.
 */
internal fun credentialResponseOperations(api: OpenApiParser, operations: Collection<ParsedOperation>): Set<String> {
    fun isCredential(node: JsonObject): Boolean =
        ((node["x-basecamp-sensitive"] as? JsonObject)?.get("category") as? JsonPrimitive)?.contentOrNull == "credential"

    fun reaches(node: JsonObject, seen: MutableSet<String>): Boolean {
        val ref = (node["\$ref"] as? JsonPrimitive)?.contentOrNull?.let(api::resolveRef)
        val viaRef = ref != null && seen.add(ref) && api.getSchema(ref)?.let { reaches(it, seen) } == true
        val children = ((node["properties"] as? JsonObject)?.values.orEmpty()) +
            listOfNotNull(node["items"], node["additionalProperties"]) +
            listOf("anyOf", "allOf", "oneOf").flatMap { (node[it] as? JsonArray).orEmpty() }
        return isCredential(node) || viaRef || children.any { (it as? JsonObject)?.let { child -> reaches(child, seen) } == true }
    }

    return operations
        .filter { op ->
            val name = op.responseSchemaRef?.let(api::resolveRef)
            name != null && api.getSchema(name)?.let { reaches(it, mutableSetOf(name)) } == true
        }
        .map { it.operationId }
        .toSortedSet()
}

internal fun renderCredentialResponses(operations: Set<String>): String = buildString {
    appendLine("package com.basecamp.sdk.generated")
    appendLine()
    appendLine("/**")
    appendLine(" * The operations whose response carries a credential: a member marked")
    appendLine(" * `x-basecamp-sensitive` with category `credential`. A body of theirs that")
    appendLine(" * does not decode fails with a fixed message and no decoder text, since the")
    appendLine(" * decoder quotes the values it refuses (SPEC §9, §23).")
    appendLine(" *")
    appendLine(" * @generated from openapi.json — do not edit directly")
    appendLine(" */")
    appendLine("internal val CREDENTIAL_RESPONSE_OPERATIONS: Set<String> = setOf(")
    operations.forEach { appendLine("    \"$it\",") }
    appendLine(")")
}

internal fun findSupportingModels(api: OpenApiParser, roots: Collection<String>): Map<String, String> {
    val result = mutableMapOf<String, String>()
    val known = roots.toMutableSet()

    fun refOf(node: JsonElement?): String? =
        ((node as? JsonObject)?.get("\$ref") as? JsonPrimitive)?.content?.let(api::resolveRef)

    fun scanSchema(schemaName: String) {
        val properties = api.getSchema(schemaName)?.get("properties") as? JsonObject ?: return
        for ((_, propValue) in properties) {
            val propObj = propValue as? JsonObject ?: continue
            val refs = listOfNotNull(refOf(propObj), refOf(propObj["items"])) +
                ((propObj["anyOf"] as? JsonArray)?.mapNotNull(::refOf) ?: emptyList())
            for (refName in refs) {
                if (known.add(refName)) {
                    result[refName] = refName
                    scanSchema(refName)
                }
            }
        }
    }

    for (schemaName in roots) {
        scanSchema(schemaName)
    }

    return result
}

/**
 * Refuses a model whose name is also a class the services package declares.
 * Every service file imports both packages whole, so a shared simple name is
 * ambiguous there and fails to compile far from its cause; refuse it by name
 * instead. An options, body or page options name counts whether or not the
 * operation emits it today; a result name only for a wrapped operation, since
 * `Search`'s would-be `SearchResult` is the model its hits decode into.
 */
internal fun checkModelClassNames(services: Collection<ServiceDefinition>, modelNames: Set<String>) {
    for (op in services.flatMap { it.operations }.distinctBy { it.operationId }) {
        val wrapped = op.hasPagination && op.paginationKey != null && !op.returnsArray
        val names = listOf("${op.operationId}Options", "${op.operationId}Body", pageOptionsClassName(op)) +
            listOfNotNull(RENAMED_RESULT_CLASSES[op.operationId]) +
            (if (wrapped) listOf(wrappedResultClassName(op), pageResultClassName(op)) else emptyList())
        for (name in names) {
            require(name !in modelNames) { "model $name collides with a services-package class of ${op.operationId}" }
        }
    }
}
