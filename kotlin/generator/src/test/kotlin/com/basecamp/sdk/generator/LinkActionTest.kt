package com.basecamp.sdk.generator

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue
import kotlinx.serialization.json.*

/**
 * Pins the generator's SPEC.md §24 refusals: a link sibling whose name another
 * method holds, and an `x-basecamp-link-action` the sibling could not honour.
 * Each asserts the MESSAGE, so a cast error elsewhere cannot pass for a refusal.
 */
class LinkActionTest {

    private val api = OpenApiParser(
        buildJsonObject {
            putJsonObject("components") { putJsonObject("schemas") {} }
            putJsonObject("paths") {}
        }
    )
    private val parser = OperationParser(api, listOf("get", "post", "put", "delete"))

    private fun op(id: String, method: String = "get", build: JsonObjectBuilder.() -> Unit = {}): ParsedOperation =
        parser.parseOperation("/widgets/{widgetId}", method, buildJsonObject {
            put("operationId", id)
            putJsonArray("parameters") {
                addJsonObject {
                    put("name", "widgetId"); put("in", "path"); put("required", true)
                    putJsonObject("schema") { put("type", "integer"); put("format", "int64") }
                }
            }
            build()
        })

    private fun linkAction(kind: JsonElement, suffix: JsonElement): JsonObjectBuilder.() -> Unit = {
        putJsonObject("x-basecamp-link-action") { put("kind", kind); put("pathSuffix", suffix) }
    }

    private val widgetAction = linkAction(JsonPrimitive("Widget"), JsonPrimitive("widgets/*"))

    private fun service(vararg ops: ParsedOperation) =
        ServiceDefinition("Widgets", "WidgetsService", ops.toMutableList(), mutableSetOf())

    @Test
    fun `a link action is parsed`() {
        assertEquals(LinkAction("Widget", "widgets/*"), op("GetWidget", build = widgetAction).linkAction)
        assertEquals(null, op("GetWidget").linkAction)
    }

    @Test
    fun `a sibling colliding with an id-addressed method is refused`() {
        val e = assertFailsWith<IllegalArgumentException> {
            ServiceEmitter(api).checkLinkSiblingNames(service(op("GetWidget", build = widgetAction), op("GetWidgetByLink")))
        }
        assertEquals(
            "WidgetsService: link sibling widgetByLink of GetWidget collides with another method of the service",
            e.message,
        )
    }

    @Test
    fun `distinct siblings pass`() {
        ServiceEmitter(api).checkLinkSiblingNames(
            service(op("GetWidget", build = widgetAction), op("DeleteWidget", "delete", widgetAction))
        )
    }

    @Test
    fun `a malformed link action is refused by name`() {
        for (bad in listOf<JsonObjectBuilder.() -> Unit>(
            { put("x-basecamp-link-action", "Widget") },
            linkAction(JsonPrimitive("widget"), JsonPrimitive("widgets/*")),
            linkAction(JsonPrimitive(1), JsonPrimitive("widgets/*")),
            linkAction(JsonPrimitive("Widget"), JsonPrimitive("")),
            linkAction(JsonPrimitive("Widget"), JsonPrimitive("widgets//x")),
        )) {
            val e = assertFailsWith<IllegalArgumentException> { op("GetWidget", build = bad) }
            assertTrue(e.message!!.startsWith("GetWidget: x-basecamp-link-action needs"), e.message)
        }
    }

    @Test
    fun `a link action with query parameters is refused`() {
        val e = assertFailsWith<IllegalArgumentException> {
            parser.parseOperation("/widgets", "get", buildJsonObject {
                put("operationId", "GetWidget")
                putJsonArray("parameters") {
                    addJsonObject {
                        put("name", "status"); put("in", "query")
                        putJsonObject("schema") { put("type", "string") }
                    }
                }
                widgetAction()
            })
        }
        assertEquals(
            "GetWidget: a link action takes no query parameters (the link owns its query), but the operation declares status",
            e.message,
        )
    }
}
