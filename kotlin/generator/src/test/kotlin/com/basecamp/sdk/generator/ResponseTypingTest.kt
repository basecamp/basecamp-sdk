package com.basecamp.sdk.generator

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.serialization.json.*

/**
 * Pins how the generator types a response, the rule Swift's generator follows:
 * a `$ref` types as its target, an array as its items, and an inline object
 * envelope as itself, named `<Op>ResponseContent`. A response that resolves to
 * no model is refused rather than emitted as `JsonElement` (#635).
 */
class ResponseTypingTest {

    private fun ref(name: String) = buildJsonObject { put("\$ref", "#/components/schemas/$name") }

    private fun objectSchema(vararg props: Pair<String, JsonElement>) = buildJsonObject {
        put("type", "object")
        putJsonObject("properties") { props.forEach { (k, v) -> put(k, v) } }
    }

    private val integer = buildJsonObject { put("type", "integer") }

    private val api = OpenApiParser(
        buildJsonObject {
            putJsonObject("paths") {}
            putJsonObject("components") {
                putJsonObject("schemas") {
                    put("Widget", objectSchema("id" to integer, "gadget" to ref("Gadget")))
                    put("Gadget", objectSchema("id" to integer))
                    put("Sprocket", objectSchema("id" to integer))
                    put(
                        "Holder",
                        objectSchema(
                            "sprocket" to buildJsonObject {
                                putJsonArray("anyOf") {
                                    add(ref("Sprocket"))
                                    addJsonObject { put("type", "null") }
                                }
                            },
                        ),
                    )
                    put("GetWidgetResponseContent", ref("Widget"))
                    put(
                        "ListWidgetsResponseContent",
                        buildJsonObject {
                            put("type", "array")
                            put("items", ref("Widget"))
                        },
                    )
                    put(
                        "GetDashboardResponseContent",
                        objectSchema(
                            "widgets" to buildJsonObject {
                                put("type", "array")
                                put("items", ref("Widget"))
                            },
                            "count" to integer,
                        ),
                    )
                    put("GetBlobResponseContent", buildJsonObject { put("type", "object") })
                    put("NotFoundErrorResponseContent", objectSchema("error" to buildJsonObject { put("type", "string") }))
                    put("GetUpcomingScheduleResponseContent", objectSchema("count" to integer))
                }
            }
        }
    )

    private fun op(
        operationId: String,
        responseSchemaRef: String?,
        returnsArray: Boolean = false,
        hasPagination: Boolean = false,
        paginationKey: String? = null,
    ) = ParsedOperation(
        operationId = operationId,
        methodName = operationId.replaceFirstChar { it.lowercase() },
        httpMethod = "GET",
        path = "/widgets.json",
        description = "Widgets",
        pathParams = emptyList(),
        queryParams = emptyList(),
        bodySchemaRef = null,
        bodyProperties = emptyList(),
        bodyRequired = false,
        bodyContentType = null,
        responseSchemaRef = responseSchemaRef,
        returnsArray = returnsArray,
        returnsVoid = false,
        isMutation = false,
        resourceType = "widget",
        hasPagination = hasPagination,
        paginationKey = paginationKey,
        multipartFieldName = null,
    )

    private fun service(vararg ops: ParsedOperation) =
        ServiceDefinition("Widgets", "WidgetsService", ops.toMutableList(), mutableSetOf())

    private fun emit(op: ParsedOperation) = ServiceEmitter(api).generateService(service(op))

    @Test
    fun `a ref response types as its target, with no TYPE_ALIASES entry`() {
        assertEquals("Widget", api.responseModelSchema("GetWidgetResponseContent"))
        val out = emit(op("GetWidget", "GetWidgetResponseContent"))
        assertTrue("): Widget =" in out, out)
        assertTrue("json.decodeFromString<Widget>(body)" in out, out)
    }

    @Test
    fun `an array response types as a list of its items`() {
        assertEquals("Widget", api.responseModelSchema("ListWidgetsResponseContent"))
        val out = emit(op("ListWidgets", "ListWidgetsResponseContent", returnsArray = true))
        assertTrue("): List<Widget> =" in out, out)
        assertTrue("json.decodeFromString<List<Widget>>(body)" in out, out)
    }

    @Test
    fun `an inline object envelope types as itself`() {
        assertEquals("GetDashboardResponseContent", api.responseModelSchema("GetDashboardResponseContent"))
        val out = emit(op("GetDashboard", "GetDashboardResponseContent"))
        assertTrue("): GetDashboardResponseContent =" in out, out)
    }

    @Test
    fun `a wrapped page types as its items, never as the envelope`() {
        assertNull(api.responseModelSchema("GetBlobResponseContent", paginationKey = "widgets"))
        assertEquals("Widget", api.responseModelSchema("GetDashboardResponseContent", paginationKey = "widgets"))
    }

    @Test
    fun `an error body and a property-less object are not models`() {
        assertNull(api.modelTypeName("NotFoundErrorResponseContent"))
        assertNull(api.modelTypeName("GetBlobResponseContent"))
        for ((schema, alias) in TYPE_ALIASES) assertEquals(alias, api.modelTypeName(schema))
    }

    @Test
    fun `a response with no model is refused by name`() {
        val failure = assertFailsWith<IllegalArgumentException> {
            ServiceEmitter(api).checkTypedResponse(op("GetBlob", "GetBlobResponseContent"))
        }
        assertTrue(failure.message!!.startsWith("GetBlob: the response GetBlobResponseContent resolves to no model"), failure.message)
        // And a typed one passes.
        ServiceEmitter(api).checkTypedResponse(op("GetDashboard", "GetDashboardResponseContent"))
    }

    @Test
    fun `a wrapped walk with no item model is refused, though its result class names none`() {
        val untyped = op("ListBlobs", "GetBlobResponseContent", hasPagination = true, paginationKey = "widgets")
        val failure = assertFailsWith<IllegalArgumentException> { ServiceEmitter(api).checkTypedResponse(untyped) }
        assertTrue(failure.message!!.startsWith("ListBlobs: the response GetBlobResponseContent resolves to no model"), failure.message)
        // A wrapped walk over modelled items passes.
        ServiceEmitter(api).checkTypedResponse(op("ListDashboardWidgets", "GetDashboardResponseContent", hasPagination = true, paginationKey = "widgets"))
    }

    @Test
    fun `supporting models follow refs, array items and anyOf unions`() {
        val found = findSupportingModels(api, listOf("Widget", "Holder")).keys
        assertEquals(setOf("Gadget", "Sprocket"), found)
    }

    @Test
    fun `a model named like a services-package class is refused`() {
        val failure = assertFailsWith<IllegalArgumentException> {
            checkModelClassNames(listOf(service(op("GetWidget", "GetWidgetResponseContent"))), setOf("GetWidgetOptions"))
        }
        assertEquals("model GetWidgetOptions collides with a services-package class of GetWidget", failure.message)
        assertFailsWith<IllegalArgumentException> {
            checkModelClassNames(
                listOf(service(op("GetUpcomingSchedule", "GetUpcomingScheduleResponseContent"))),
                setOf("UpcomingScheduleResult"),
            )
        }
        // A result name counts only for a wrapped walk, which declares one.
        checkModelClassNames(listOf(service(op("Search", "ListWidgetsResponseContent", returnsArray = true))), setOf("SearchResult"))
    }

    @Test
    fun `a renamed result keeps its former name as a deprecated alias`() {
        val out = emit(op("GetUpcomingSchedule", "GetUpcomingScheduleResponseContent"))
        assertTrue(
            "@Deprecated(\"Renamed GetUpcomingScheduleResponseContent, the name every SDK gives this response\", " +
                "ReplaceWith(\"GetUpcomingScheduleResponseContent\", \"com.basecamp.sdk.generated.models.GetUpcomingScheduleResponseContent\"))\n" +
                "typealias UpcomingScheduleResult = GetUpcomingScheduleResponseContent" in out,
            out,
        )
    }
}
