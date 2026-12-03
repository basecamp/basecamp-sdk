package com.basecamp.sdk.generator

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlinx.serialization.json.*

/**
 * Pins the page sibling every link-paginated operation gets (SPEC section 8,
 * "Single-Page Reads"), and the generator's refusal of a sibling whose name is
 * already taken in its service.
 */
class PageSiblingTest {

    private val api = OpenApiParser(
        buildJsonObject {
            putJsonObject("components") { putJsonObject("schemas") {} }
            putJsonObject("paths") {}
        }
    )

    private fun op(
        operationId: String,
        methodName: String,
        pagination: Boolean = true,
        queryParams: List<QueryParam> = emptyList(),
    ) = ParsedOperation(
        operationId = operationId,
        methodName = methodName,
        httpMethod = "GET",
        path = "/widgets.json",
        description = "List widgets",
        pathParams = emptyList(),
        queryParams = queryParams,
        bodySchemaRef = null,
        bodyProperties = emptyList(),
        bodyRequired = false,
        bodyContentType = null,
        responseSchemaRef = null,
        returnsArray = true,
        returnsVoid = false,
        isMutation = false,
        resourceType = "widget",
        hasPagination = pagination,
        paginationKey = null,
        multipartFieldName = null,
    )

    private fun service(vararg ops: ParsedOperation) =
        ServiceDefinition("Widgets", "WidgetsService", ops.toMutableList(), mutableSetOf())

    private val page = QueryParam("page", "Long", required = false, description = null)

    @Test
    fun `a link-paginated operation gets a page sibling beside its walk`() {
        val out = ServiceEmitter(api).generateService(service(op("ListWidgets", "list", queryParams = listOf(page))))

        assertTrue("suspend fun list(options: ListWidgetsOptions? = null): ListResult<JsonElement>" in out, out)
        assertTrue(
            "suspend fun listPage(options: ListWidgetsPageOptions? = null, continuation: String? = null): Page<JsonElement>" in out,
            out,
        )
        assertTrue("return requestPage(info, continuation, {" in out, out)
        assertTrue("operation = \"ListWidgets\"" in out.substringAfter("suspend fun listPage("), "hooks name the walking operation")
    }

    @Test
    fun `an operation with no query parameters gets a sibling that takes only a continuation`() {
        val out = ServiceEmitter(api).generateService(service(op("ListWidgets", "list")))

        assertTrue("suspend fun listPage(continuation: String? = null): Page<JsonElement>" in out, out)
    }

    @Test
    fun `an unpaginated operation gets no sibling`() {
        val out = ServiceEmitter(api).generateService(service(op("GetWidgets", "get", pagination = false)))

        assertFalse("Page(" in out, out)
    }

    @Test
    fun `a sibling name taken by another operation is refused`() {
        val failure = assertFailsWith<IllegalArgumentException> {
            ServiceEmitter(api).generateService(
                service(op("ListWidgets", "list"), op("ListWidgetPages", "listPage", pagination = false))
            )
        }

        assertEquals(
            "Widgets: page sibling listPage() of ListWidgets collides with the method of ListWidgetPages",
            failure.message,
        )
    }

    @Test
    fun `the page options class carries the query parameters and no item cap`() {
        val types = TypeEmitter().generateTypes(mapOf("Widgets" to service(op("ListWidgets", "list", queryParams = listOf(page)))))
        val pageOptions = types.substringAfter("data class ListWidgetsPageOptions(").substringBefore("}")

        assertTrue("val page: Long? = null" in pageOptions, pageOptions)
        assertFalse("maxItems" in pageOptions, pageOptions)
        assertFalse("toPaginationOptions" in pageOptions, pageOptions)
    }
}
