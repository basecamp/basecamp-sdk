package com.basecamp.sdk.generator

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlinx.serialization.json.*

/**
 * Pins how a replace fills `x-basecamp-write-semantics.explicitClears`: an
 * unset listed member goes out as its clear (`""`, `[]`, `false`), or as its
 * `explicitClearDefaults` source's value when that is set, a caller-set value
 * always wins, and a body with no required member sends nothing it wasn't
 * given when no member is set. Each refusal asserts its MESSAGE, so a cast
 * error elsewhere cannot pass for one.
 */
class ExplicitClearsTest {

    private val api = OpenApiParser(
        buildJsonObject {
            putJsonObject("components") {
                putJsonObject("schemas") {
                    putJsonObject("WidgetBody") {
                        put("type", "object")
                        putJsonObject("properties") {
                            putJsonObject("name") { put("type", "string") }
                            putJsonObject("notes") { put("type", "string") }
                            putJsonObject("tag_ids") {
                                put("type", "array")
                                putJsonObject("items") { put("type", "integer"); put("format", "int64") }
                            }
                            putJsonObject("active") { put("type", "boolean") }
                            putJsonObject("count") { put("type", "integer") }
                            putJsonObject("starts_on") { put("type", "string") }
                            putJsonObject("due_on") { put("type", "string") }
                            putJsonObject("notify") { put("type", "boolean") }
                        }
                    }
                    putJsonObject("RequiredNameBody") {
                        put("type", "object")
                        putJsonArray("required") { add("name") }
                        putJsonObject("properties") {
                            putJsonObject("name") { put("type", "string") }
                            putJsonObject("notes") { put("type", "string") }
                            putJsonObject("notify") { put("type", "boolean") }
                            putJsonObject("loose") { put("description", "no declared type") }
                        }
                    }
                }
            }
            putJsonObject("paths") {}
        }
    )
    private val parser = OperationParser(api, listOf("get", "post", "put", "delete"))

    private fun op(id: String, schema: String = "WidgetBody", semantics: JsonElement?): ParsedOperation =
        parser.parseOperation("/widgets/{widgetId}", "put", buildJsonObject {
            put("operationId", id)
            putJsonArray("parameters") {
                addJsonObject {
                    put("name", "widgetId"); put("in", "path"); put("required", true)
                    putJsonObject("schema") { put("type", "integer"); put("format", "int64") }
                }
            }
            putJsonObject("requestBody") {
                put("required", true)
                putJsonObject("content") {
                    putJsonObject("application/json") {
                        putJsonObject("schema") { put("\$ref", "#/components/schemas/$schema") }
                    }
                }
            }
            if (semantics != null) put("x-basecamp-write-semantics", semantics)
        })

    private fun semantics(clears: List<String>, defaults: Map<String, String> = emptyMap()) = buildJsonObject {
        put("mode", "replace")
        putJsonArray("explicitClears") { clears.forEach { add(it) } }
        if (defaults.isNotEmpty()) putJsonObject("explicitClearDefaults") { defaults.forEach { (k, v) -> put(k, v) } }
    }

    private fun emit(op: ParsedOperation): String =
        ServiceEmitter(api).generateService(ServiceDefinition("Widgets", "WidgetsService", mutableListOf(op), mutableSetOf()))

    private fun refusal(semantics: JsonElement, schema: String = "WidgetBody"): String =
        assertFailsWith<IllegalArgumentException> { op("ReplaceWidget", schema, semantics) }.message!!

    @Test
    fun `a body with a required member fills each listed member unconditionally, and leaves the rest alone`() {
        val out = emit(op("ReplaceWidget", "RequiredNameBody", semantics(listOf("notes"))))
        assertTrue("put(\"name\", kotlinx.serialization.json.JsonPrimitive(body.name))" in out, out)
        assertTrue("put(\"notes\", kotlinx.serialization.json.JsonPrimitive((body.notes ?: \"\")))" in out, out)
        assertTrue("body.notify?.let { put(\"notify\", kotlinx.serialization.json.JsonPrimitive(it)) }" in out, out)
        assertFalse("fillClears" in out, "a required member is always set, so no guard: $out")
    }

    @Test
    fun `each type is cleared by its own spelling, and a default source falls in before the clear`() {
        val out = emit(
            op(
                "ReplaceWidget",
                semantics = semantics(listOf("notes", "tag_ids", "active", "due_on", "starts_on"), mapOf("due_on" to "starts_on")),
            )
        )
        assertTrue("if (fillClears) put(\"notes\", kotlinx.serialization.json.JsonPrimitive((body.notes ?: \"\")))" in out, out)
        assertTrue(
            "if (fillClears) put(\"tag_ids\", kotlinx.serialization.json.JsonArray((body.tagIds ?: emptyList()).map { kotlinx.serialization.json.JsonPrimitive(it) }))" in out,
            out,
        )
        assertTrue("if (fillClears) put(\"active\", kotlinx.serialization.json.JsonPrimitive((body.active ?: false)))" in out, out)
        assertTrue(
            "if (fillClears) put(\"due_on\", kotlinx.serialization.json.JsonPrimitive((body.dueOn ?: body.startsOn ?: \"\")))" in out,
            out,
        )
        assertTrue("if (fillClears) put(\"starts_on\", kotlinx.serialization.json.JsonPrimitive((body.startsOn ?: \"\")))" in out, out)
        // Unlisted members, the notify directive among them, are never filled.
        assertTrue("body.notify?.let { put(\"notify\", kotlinx.serialization.json.JsonPrimitive(it)) }" in out, out)
        assertTrue("body.count?.let { put(\"count\"" in out, out)
        assertTrue("body.name?.let { put(\"name\"" in out, out)
    }

    @Test
    fun `with no required member the fill is guarded on any member being set, unlisted ones included`() {
        val out = emit(op("ReplaceWidget", semantics = semantics(listOf("notes"))))
        assertTrue(
            "val fillClears = body.name != null || body.notes != null || body.tagIds != null || body.active != null || " +
                "body.count != null || body.startsOn != null || body.dueOn != null || body.notify != null" in out,
            out,
        )
    }

    @Test
    fun `no explicitClears leaves the body builder as it was`() {
        val out = emit(op("ReplaceWidget", semantics = buildJsonObject { put("mode", "replace") }))
        assertFalse("fillClears" in out, out)
        assertTrue("body.notes?.let { put(\"notes\"" in out, out)
        assertEquals(emptyList(), op("ReplaceWidget", semantics = null).explicitClears)
    }

    @Test
    fun `a listed member the body lacks is refused by name`() {
        assertEquals(
            "ReplaceWidget: explicitClears names \"ghost\", which the request body does not have",
            refusal(semantics(listOf("ghost"))),
        )
    }

    @Test
    fun `a listed member with no clear spelling is refused by name`() {
        assertEquals(
            "ReplaceWidget: explicitClears names \"count\" of type Int, which has no clear spelling " +
                "(only String, List and Boolean members can be cleared)",
            refusal(semantics(listOf("count"))),
        )
    }

    @Test
    fun `a member with no declared type is refused, though it maps to String`() {
        assertEquals(
            "ReplaceWidget: explicitClears names \"loose\" of type String, which has no clear spelling " +
                "(only String, List and Boolean members can be cleared)",
            refusal(semantics(listOf("loose")), "RequiredNameBody"),
        )
    }

    @Test
    fun `a required member is refused`() {
        assertEquals(
            "ReplaceWidget: explicitClears names \"name\", a required member, which is always sent",
            refusal(semantics(listOf("name")), "RequiredNameBody"),
        )
    }

    @Test
    fun `a default whose source is missing, of another type, or unlisted is refused`() {
        assertEquals(
            "ReplaceWidget: explicitClearDefaults.due_on names source \"ghost\", which the request body does not have",
            refusal(semantics(listOf("due_on"), mapOf("due_on" to "ghost"))),
        )
        assertEquals(
            "ReplaceWidget: explicitClearDefaults.notes (String) names source \"active\" of another type (Boolean)",
            refusal(semantics(listOf("notes"), mapOf("notes" to "active"))),
        )
        assertEquals(
            "ReplaceWidget: explicitClearDefaults names \"due_on\", which explicitClears does not list",
            refusal(semantics(listOf("notes"), mapOf("due_on" to "starts_on"))),
        )
    }

    @Test
    fun `a malformed trait is refused rather than read as none`() {
        assertEquals(
            "ReplaceWidget: x-basecamp-write-semantics must be an object, got \"replace\"",
            refusal(JsonPrimitive("replace")),
        )
        assertEquals(
            "ReplaceWidget: explicitClears must be an array of member names, got \"notes\"",
            refusal(buildJsonObject { put("explicitClears", "notes") }),
        )
    }

    /** Against the real spec: every declared explicitClears reaches its generated replace. */
    @Test
    fun `every declared explicit clear in the spec is filled by its generated method`() {
        val spec = Json { ignoreUnknownKeys = true }.parseToJsonElement(File("../../openapi.json").readText()) as JsonObject
        val realApi = OpenApiParser(spec)
        val services = OperationParser(realApi, PathItems.generatedVerbs("../../spec/generated-verbs.json")).groupOperations()
        val emitter = ServiceEmitter(realApi)
        val declared = services.values.flatMap { s -> s.operations.filter { it.explicitClears.isNotEmpty() }.map { s to it } }
        assertEquals(
            setOf("ReplaceTodo", "UpdateTodolistOrGroup", "ReplaceDocument", "ReplaceScheduleEntry"),
            declared.map { it.second.operationId }.toSet(),
        )
        for ((service, op) in declared) {
            val source = emitter.generateService(service)
            for (field in op.explicitClears) {
                val camel = field.snakeToCamelCase()
                assertTrue("put(\"$field\", " in source && "(body.$camel ?: " in source, "${op.operationId}.$field is not filled:\n$source")
            }
        }
    }

    // The partial sibling (SPEC section 18, Explicit Clears): what the update
    // and edit composites send through.

    /** The text of the service class's method named [name] in [out], from its signature to its closing brace. */
    private fun method(out: String, name: String): String {
        val start = out.indexOf("suspend fun $name(", out.indexOf("class WidgetsService"))
        assertTrue(start >= 0, "no $name in:\n$out")
        return out.substring(start, out.indexOf("\n    }\n", start))
    }

    @Test
    fun `the partial sibling sends exactly the members set, required ones included, with no clears`() {
        val out = emit(op("ReplaceWidget", "RequiredNameBody", semantics(listOf("notes"))))
        val partial = method(out, "replaceWidgetPartial")
        assertTrue(
            "internal suspend fun replaceWidgetPartial(widgetId: Long, body: ReplaceWidgetPartialBody, " +
                "requestOptions: RequestOptions = RequestOptions.Default)" in out,
            out,
        )
        assertTrue("body.name?.let { put(\"name\", kotlinx.serialization.json.JsonPrimitive(it)) }" in partial, partial)
        assertTrue("body.notes?.let { put(\"notes\", kotlinx.serialization.json.JsonPrimitive(it)) }" in partial, partial)
        assertTrue("body.notify?.let { put(\"notify\", kotlinx.serialization.json.JsonPrimitive(it)) }" in partial, partial)
        assertFalse("?: \"\"" in partial, "the partial sends no clear: $partial")
        assertFalse("fillClears" in partial, partial)
        assertFalse("put(\"name\", kotlinx.serialization.json.JsonPrimitive(body.name))" in partial, partial)
        // The public replace is untouched: the required member is sent, the listed one cleared.
        val replace = method(out, "replaceWidget")
        assertTrue("put(\"name\", kotlinx.serialization.json.JsonPrimitive(body.name))" in replace, replace)
        assertTrue("put(\"notes\", kotlinx.serialization.json.JsonPrimitive((body.notes ?: \"\")))" in replace, replace)
    }

    @Test
    fun `the partial sibling skips the default fill and keeps the replace's hook identity`() {
        val out = emit(
            op("ReplaceWidget", semantics = semantics(listOf("due_on", "starts_on"), mapOf("due_on" to "starts_on"))),
        )
        val partial = method(out, "replaceWidgetPartial")
        assertTrue("body.dueOn?.let { put(\"due_on\", kotlinx.serialization.json.JsonPrimitive(it)) }" in partial, partial)
        assertFalse("body.startsOn ?: " in partial, partial)
        assertTrue("operation = \"ReplaceWidget\"" in partial && "service = \"Widgets\"" in partial, partial)
        assertTrue("isMutation = true" in partial, partial)
        assertTrue("httpPut(\"/widgets/\${widgetId}\"" in partial, partial)
    }

    @Test
    fun `the partial sibling is off the Api interface, and an operation without clears has none`() {
        val out = emit(op("ReplaceWidget", "RequiredNameBody", semantics(listOf("notes"))))
        val api = out.substring(out.indexOf("interface WidgetsApi {"), out.indexOf("\n}\n", out.indexOf("interface WidgetsApi {")))
        assertFalse("Partial" in api, api)
        assertFalse("replaceWidgetPartial" in emit(op("ReplaceWidget", semantics = null)))
    }

    @Test
    fun `the partial body is internal with every member optional`() {
        val types = TypeEmitter().generateTypes(
            mapOf(
                "Widgets" to ServiceDefinition(
                    "Widgets", "WidgetsService",
                    mutableListOf(op("ReplaceWidget", "RequiredNameBody", semantics(listOf("notes")))), mutableSetOf(),
                ),
            ),
        )
        assertTrue("data class ReplaceWidgetBody(\n    val name: String,\n" in types, types)
        assertTrue(
            "internal data class ReplaceWidgetPartialBody(\n    val name: String? = null,\n    val notes: String? = null,\n" in types,
            types,
        )
    }

    /** Against the real spec: each explicit-clears operation gets its partial sibling, and no other operation does. */
    @Test
    fun `every explicit-clears operation in the spec has a partial sibling, and only those`() {
        val spec = Json { ignoreUnknownKeys = true }.parseToJsonElement(File("../../openapi.json").readText()) as JsonObject
        val realApi = OpenApiParser(spec)
        val services = OperationParser(realApi, PathItems.generatedVerbs("../../spec/generated-verbs.json")).groupOperations()
        val emitter = ServiceEmitter(realApi)
        val names = mutableSetOf<String>()
        for (service in services.values) {
            val source = emitter.generateService(service)
            for (op in service.operations) {
                val has = "internal suspend fun ${op.methodName}Partial(" in source
                assertEquals(op.explicitClears.isNotEmpty(), has, "${op.operationId}: partial sibling ${if (has) "unexpected" else "missing"}")
                if (has) names += "${service.name}.${op.methodName}Partial"
            }
        }
        assertEquals(
            setOf("Todos.replacePartial", "Todolists.replacePartial", "Documents.replacePartial", "Schedules.replaceEntryPartial"),
            names,
        )
    }
}
