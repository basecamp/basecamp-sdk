package com.basecamp.sdk.generator

import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlinx.serialization.json.*

/**
 * Pins how `x-basecamp-clearable` (SPEC.md §18) types a request member: an
 * optional int64 becomes an `IdChange`, with a second constructor that still
 * takes a plain `Long?`; a string already spells the `""` clear and keeps its
 * type; anything else is refused by name.
 */
class ClearableIdsTest {

    private fun member(type: String, format: String? = null, clearable: Boolean = true) = buildJsonObject {
        put("type", type)
        if (format != null) put("format", format)
        if (clearable) putJsonObject("x-basecamp-clearable") {}
    }

    private fun service(vararg members: Pair<String, JsonObject>, required: List<String> = emptyList()): Pair<OpenApiParser, ServiceDefinition> {
        val api = OpenApiParser(buildJsonObject {
            putJsonObject("components") {
                putJsonObject("schemas") {
                    putJsonObject("WidgetBody") {
                        put("type", "object")
                        putJsonArray("required") { required.forEach { add(it) } }
                        putJsonObject("properties") { members.forEach { (name, schema) -> put(name, schema) } }
                    }
                }
            }
            putJsonObject("paths") {}
        })
        val op = OperationParser(api, listOf("put")).parseOperation("/widgets.json", "put", buildJsonObject {
            put("operationId", "UpdateWidget")
            putJsonObject("requestBody") {
                putJsonObject("content") {
                    putJsonObject("application/json") {
                        putJsonObject("schema") { put("\$ref", "#/components/schemas/WidgetBody") }
                    }
                }
            }
        })
        return api to ServiceDefinition("Widgets", "WidgetsService", mutableListOf(op), mutableSetOf())
    }

    private val widget = arrayOf(
        "name" to member("string", clearable = false),
        "owner_id" to member("integer", "int64"),
        "shelf_id" to member("integer", "int64", clearable = false),
        "due_on" to member("string", "date"),
    )

    @Test
    fun aClearableIdIsAnIdChangeAndTheOthersKeepTheirTypes() {
        val (api, widgets) = service(*widget, required = listOf("name"))
        val types = TypeEmitter().generateTypes(mapOf("Widgets" to widgets))

        assertContains(types, "import com.basecamp.sdk.IdChange\n")
        assertContains(types, """
            |data class UpdateWidgetBody(
            |    val name: String,
            |    /** Unset leaves it unchanged, [IdChange.To] sets it, and [IdChange.Clear] removes it. */
            |    val ownerId: IdChange? = null,
            |    val shelfId: Long? = null,
            |    val dueOn: String? = null
            |) {
            |    /** Takes [ownerId] as a plain id: an id sets it, and null leaves it unchanged. */
            |    constructor(
            |        name: String,
            |        ownerId: Long?,
            |        shelfId: Long? = null,
            |        dueOn: String? = null
            |    ) : this(name, ownerId?.let { IdChange.To(it) }, shelfId, dueOn)
            |}
        """.trimMargin())
        assertContains(ServiceEmitter(api).generateService(widgets), "body.ownerId?.let { put(\"owner_id\", it.toJson()) }")
    }

    @Test
    fun aBodyWithNoClearableIdIsUnchanged() {
        val (_, widgets) = service("due_on" to member("string", "date"))
        val types = TypeEmitter().generateTypes(mapOf("Widgets" to widgets))

        assertContains(types, "data class UpdateWidgetBody(\n    val dueOn: String? = null\n)\n")
        assertFalse("IdChange" in types, types)
    }

    @Test
    fun aClearableMemberThatCannotSayAllThreeIsRefused() {
        val required = assertFailsWith<IllegalArgumentException> {
            service("owner_id" to member("integer", "int64"), required = listOf("owner_id"))
        }
        assertContains(required.message!!, "WidgetBody.owner_id: x-basecamp-clearable on a required member")

        val boolean = assertFailsWith<IllegalArgumentException> { service("pinned" to member("boolean")) }
        assertContains(boolean.message!!, "WidgetBody.pinned: x-basecamp-clearable is supported on an int64 or a string only")
    }
}
