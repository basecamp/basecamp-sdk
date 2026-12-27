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

    /**
     * SPEC.md §18 "Service Test Doubles": the sibling is a member of the Api
     * interface, with the defaults and a throwing body, so a fake can answer a
     * call by link; the class overrides it without restating the defaults.
     */
    @Test
    fun `the link sibling is a member of the Api interface and an override on the class`() {
        val action = op("DeleteWidget", "delete", widgetAction)
        val sibling = "${action.methodName}ByLink"
        val out = ServiceEmitter(api).generateService(service(action))
        val iface = out.substringAfter("interface WidgetsApi {").substringBefore("\n}\n")
        val cls = out.substringAfter("class WidgetsService(")

        assertTrue(
            "    suspend fun $sibling(link: WidgetLink, requestOptions: RequestOptions = RequestOptions.Default): Unit =\n" +
                "        throw NotImplementedError(\"WidgetsApi.$sibling is not faked: override it in your fake\")" in iface,
            iface,
        )
        assertTrue("\n    override suspend fun $sibling(link: WidgetLink, requestOptions: RequestOptions): Unit {" in cls, cls)
    }

    @Test
    fun `in an open service class the link sibling is a final override`() {
        val name = EXTENSIBLE_SERVICES.first()
        val action = op("DeleteWidget", "delete", widgetAction)
        val out = ServiceEmitter(api).generateService(
            ServiceDefinition(name, "${name}Service", mutableListOf(action), mutableSetOf())
        )
        assertTrue("open class ${name}Service(" in out, out)
        assertTrue(
            "\n    final override suspend fun ${action.methodName}ByLink(link: WidgetLink, requestOptions: RequestOptions): Unit {" in out,
            out,
        )
    }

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
    fun `a link action with a required query parameter is refused`() {
        val e = assertFailsWith<IllegalArgumentException> {
            parser.parseOperation("/widgets", "get", buildJsonObject {
                put("operationId", "GetWidget")
                putJsonArray("parameters") {
                    addJsonObject {
                        put("name", "status"); put("in", "query"); put("required", true)
                        putJsonObject("schema") { put("type", "string") }
                    }
                }
                widgetAction()
            })
        }
        assertEquals(
            "GetWidget: a link action takes no required query parameter (the link owns its query), but the operation declares status",
            e.message,
        )
    }
}
