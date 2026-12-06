package com.basecamp.sdk.generator

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlinx.serialization.json.*

/**
 * Pins which operations BaseService treats as carrying a credential: those
 * whose response reaches a member marked `x-basecamp-sensitive` with category
 * `credential`, however deep, and not those reaching only PII.
 */
class CredentialResponsesTest {

    private fun ref(name: String) = buildJsonObject { put("\$ref", "#/components/schemas/$name") }

    private fun sensitive(category: String) = buildJsonObject {
        put("type", "string")
        putJsonObject("x-basecamp-sensitive") { put("category", category); put("redact", true) }
    }

    private fun objectSchema(vararg props: Pair<String, JsonElement>) = buildJsonObject {
        put("type", "object")
        putJsonObject("properties") { props.forEach { (k, v) -> put(k, v) } }
    }

    private val api = OpenApiParser(
        buildJsonObject {
            putJsonObject("paths") {}
            putJsonObject("components") {
                putJsonObject("schemas") {
                    put("Ticket", objectSchema("ticket" to sensitive("credential")))
                    put("Person", objectSchema("name" to sensitive("pii"), "self" to ref("Person")))
                    put("MintResponseContent", objectSchema("ticket" to sensitive("credential")))
                    put("GetPersonResponseContent", ref("Person"))
                    put(
                        "ListTicketsResponseContent",
                        buildJsonObject { put("type", "array"); put("items", ref("Ticket")) },
                    )
                    put("WrapperResponseContent", objectSchema("any" to buildJsonObject { putJsonArray("anyOf") { add(ref("Ticket")) } }))
                }
            }
        },
    )

    private fun op(id: String, response: String?) = ParsedOperation(
        operationId = id, methodName = id, httpMethod = "GET", path = "/", description = "",
        pathParams = emptyList(), queryParams = emptyList(), bodySchemaRef = null, bodyProperties = emptyList(),
        bodyRequired = false, bodyContentType = null, responseSchemaRef = response, returnsArray = false,
        returnsVoid = response == null, isMutation = false, resourceType = "x", hasPagination = false,
        paginationKey = null, multipartFieldName = null,
    )

    @Test
    fun aCredentialMemberMarksItsOperationsAndPiiDoesNot() {
        val ops = listOf(
            op("Mint", "MintResponseContent"),
            op("GetPerson", "GetPersonResponseContent"),
            op("ListTickets", "ListTicketsResponseContent"),
            op("Wrapped", "WrapperResponseContent"),
            op("Delete", null),
        )

        assertEquals(setOf("ListTickets", "Mint", "Wrapped"), credentialResponseOperations(api, ops))
    }

    @Test
    fun theRenderedSetListsEachOperationOnce() {
        val rendered = renderCredentialResponses(sortedSetOf("Mint"))

        assertEquals(1, Regex("\"Mint\",").findAll(rendered).count(), rendered)
    }
}
