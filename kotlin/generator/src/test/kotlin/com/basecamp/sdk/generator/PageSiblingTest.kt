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
        paginationKey: String? = null,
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
        returnsArray = paginationKey == null,
        returnsVoid = false,
        isMutation = false,
        resourceType = "widget",
        hasPagination = pagination,
        paginationKey = paginationKey,
        multipartFieldName = null,
    )

    private fun service(vararg ops: ParsedOperation) = service("Widgets", *ops)

    private fun service(name: String, vararg ops: ParsedOperation) =
        ServiceDefinition(name, "${name}Service", ops.toMutableList(), mutableSetOf())

    private val page = QueryParam("page", "Long", required = false, description = null)
    private val status = QueryParam("status", "String", required = false, description = null)

    /** The walk with a page sibling, and an ordinary operation named `<walk>Page` whose options class takes the sibling's name. */
    private val walk = op("ListWidgets", "list", queryParams = listOf(page))
    private val ordinaryNamedPage = op("ListWidgetsPage", "listPaged", pagination = false, queryParams = listOf(status))

    private fun assertOptionsCollisionRefused(services: Map<String, ServiceDefinition>) {
        val failure = assertFailsWith<IllegalArgumentException> { TypeEmitter().generateTypes(services) }
        assertEquals(
            "page sibling class ListWidgetsPageOptions of ListWidgets collides with the options class of ListWidgetsPage",
            failure.message,
        )
    }

    @Test
    fun `a link-paginated operation gets a page sibling beside its walk`() {
        val out = ServiceEmitter(api).generateService(service(op("ListWidgets", "list", queryParams = listOf(page))))

        assertTrue(
            "suspend fun list(options: ListWidgetsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): " +
                "ListResult<JsonElement>" in out,
            out,
        )
        assertTrue(
            "suspend fun listPage(options: ListWidgetsPageOptions? = null, continuation: String? = null, " +
                "requestOptions: RequestOptions = RequestOptions.Default): Page<JsonElement>" in out,
            out,
        )
        // The first request's path goes along, for the continuation's path check (SPEC section 8, step 2c).
        // ...and the call's request options, as the walk passes its own (SPEC section 13).
        assertTrue("return requestPage(info, continuation, \"/widgets.json\", requestOptions, {" in out, out)
        assertTrue("operation = \"ListWidgets\"" in out.substringAfter("suspend fun listPage("), "hooks name the walking operation")
    }

    @Test
    fun `an operation with no query parameters gets a sibling that takes only a continuation`() {
        val out = ServiceEmitter(api).generateService(service(op("ListWidgets", "list")))

        assertTrue(
            "suspend fun listPage(continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): " +
                "Page<JsonElement>" in out,
            out,
        )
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
    fun `a page options class taken by an ordinary options class is refused when the walk emits first`() {
        assertOptionsCollisionRefused(mapOf("Widgets" to service(walk, ordinaryNamedPage)))
    }

    @Test
    fun `a page options class taken by an ordinary options class is refused when the ordinary operation emits first`() {
        assertOptionsCollisionRefused(mapOf("Widgets" to service(ordinaryNamedPage, walk)))
    }

    @Test
    fun `a page options class is checked across services in either order`() {
        assertOptionsCollisionRefused(mapOf("A" to service("A", walk), "B" to service("B", ordinaryNamedPage)))
        assertOptionsCollisionRefused(mapOf("A" to service("A", ordinaryNamedPage), "B" to service("B", walk)))
    }

    @Test
    fun `a page result class taken by an ordinary result class is refused in either order`() {
        val wrapped = op("GetGadgets", "gadgets", paginationKey = "events")
        val ordinary = op("GetGadgetsPage", "gadgetsPaged", pagination = false)
        for (ops in listOf(listOf(wrapped, ordinary), listOf(ordinary, wrapped))) {
            val failure = assertFailsWith<IllegalArgumentException> {
                checkPageSiblingClassNames(listOf(service(*ops.toTypedArray())))
            }
            assertEquals(
                "page sibling class GadgetsPageResult of GetGadgets collides with the result class of GetGadgetsPage",
                failure.message,
            )
        }
    }

    @Test
    fun `a page options class equal to an operation id is refused`() {
        val failure = assertFailsWith<IllegalArgumentException> {
            checkPageSiblingClassNames(listOf(service(walk, op("ListWidgetsPageOptions", "odd", pagination = false))))
        }
        assertEquals(
            "page sibling class ListWidgetsPageOptions of ListWidgets collides with the operation id ListWidgetsPageOptions",
            failure.message,
        )
    }

    @Test
    fun `the walk and the sibling send page only when positive and the sibling documents that a continuation wins`() {
        // The class, past the Api interface, which carries the same KDoc but no bodies.
        val cls = ServiceEmitter(api).generateService(service(walk)).substringAfter("class WidgetsService(")
        val sibling = cls.substringAfter("— one page.")
        val walkBody = cls.substringBefore("— one page.")

        assertTrue("\"page\" to options?.page?.takeIf { it > 0 }," in sibling, sibling)
        assertTrue("\"page\" to options?.page?.takeIf { it > 0 }," in walkBody, walkBody)
        assertFalse("\"page\" to options?.page," in walkBody, walkBody)
        assertTrue("A non-empty [continuation] wins" in sibling, sibling)
        assertTrue("An\n     * empty or null continuation reads the first page" in sibling, sibling)
    }

    @Test
    fun `an unpaginated read sends page as given`() {
        val out = ServiceEmitter(api).generateService(service(op("GetWidgetReadings", "readings", pagination = false, queryParams = listOf(page))))

        assertTrue("\"page\" to options?.page," in out, out)
        assertFalse("takeIf" in out, out)
    }

    @Test
    fun `the page options class carries the query parameters and no item cap`() {
        val types = TypeEmitter().generateTypes(mapOf("Widgets" to service(op("ListWidgets", "list", queryParams = listOf(page)))))
        val pageOptions = types.substringAfter("data class ListWidgetsPageOptions(").substringBefore("}")

        assertTrue("val page: Long? = null" in pageOptions, pageOptions)
        assertFalse("maxItems" in pageOptions, pageOptions)
        assertFalse("toPaginationOptions" in pageOptions, pageOptions)
    }

    @Test
    fun `the page sibling is a member of the Api interface and an override on the class`() {
        val out = ServiceEmitter(api).generateService(service(walk))
        val iface = out.substringAfter("interface WidgetsApi {").substringBefore("\n}\n")
        val cls = out.substringAfter("class WidgetsService(")

        // A fake can answer a page read: the member has a throwing body and the defaults.
        assertTrue(
            "    suspend fun listPage(options: ListWidgetsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<JsonElement> =\n" +
                "        throw NotImplementedError(\"WidgetsApi.listPage is not faked: override it in your fake\")" in iface,
            iface,
        )
        // The class overrides it without restating the defaults.
        assertTrue(
            "\n    override suspend fun listPage(options: ListWidgetsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<JsonElement> {" in cls,
            cls,
        )
    }

    @Test
    fun `a walk-required query parameter stays nullable and defaulted on the interface member only`() {
        val query = QueryParam("query", "String", required = true, description = null)
        val out = ServiceEmitter(api).generateService(service(op("SearchWidgets", "search", queryParams = listOf(query))))
        val iface = out.substringAfter("interface WidgetsApi {").substringBefore("\n}\n")

        assertTrue("    suspend fun searchPage(query: String? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<JsonElement> =" in iface, iface)
        assertTrue("\n    override suspend fun searchPage(query: String?, continuation: String?, requestOptions: RequestOptions): Page<JsonElement> {" in out, out)
    }

    @Test
    fun `in an open service class the page sibling is a final override like its walk`() {
        val name = EXTENSIBLE_SERVICES.first()
        val out = ServiceEmitter(api).generateService(service(name, walk))

        assertTrue("open class ${name}Service(" in out, out)
        assertTrue("\n    final override suspend fun list(options: ListWidgetsOptions?, requestOptions: RequestOptions): ListResult<JsonElement> {" in out, out)
        assertTrue(
            "\n    final override suspend fun listPage(options: ListWidgetsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<JsonElement> {" in out,
            out,
        )
    }
}
