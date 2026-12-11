package com.basecamp.sdk

import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respondOk
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.longOrNull
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import kotlin.test.fail

/**
 * The URL resolver's shared conformance vectors (SPEC.md §25 "Conformance"),
 * every case, every field: the outcome, the account, and for a resource its
 * kind, operation, bucket, anchor, unapplied query and each param's name, type,
 * value and order.
 */
class ResolveUrlConformanceTest {

    private val root: File = generateSequence(File("").absoluteFile) { it.parentFile }
        .first { File(it, "openapi.json").isFile && File(it, "conformance/vectors").isDirectory }

    private val vectors = Json.parseToJsonElement(File(root, "conformance/vectors/url-resolution.json").readText()).jsonObject

    @Test
    fun everyVector() {
        val config = vectors["config"]!!.jsonObject
        val client = testBasecampClient {
            accessToken("test")
            baseUrl = config["base_url"]!!.jsonPrimitive.content
            engine = MockEngine { respondOk("") }
        }
        val account = client.forAccount(config["account_id"]!!.jsonPrimitive.content)
        val cases = vectors["cases"]!!.jsonArray.map { it.jsonObject }
        assertTrue(cases.isNotEmpty(), "no cases")

        val failures = mutableListOf<String>()
        for (case in cases) {
            val name = case["name"]!!.jsonPrimitive.content
            runCatching { check(account, case) }.exceptionOrNull()?.let { failures += "$name: ${it.message}" }
        }
        client.close()
        if (failures.isNotEmpty()) {
            fail("${failures.size} of ${cases.size} vectors failed:\n" + failures.joinToString("\n"))
        }
        println("url-resolution: ${cases.size} of ${cases.size} vectors pass")
    }

    /** SPEC.md §25 "Which configuration it reads", one base URL per case. */
    @Test
    fun everyBaseUrlVector() {
        val doc = Json.parseToJsonElement(File(root, "conformance/vectors/url-resolution-base-urls.json").readText()).jsonObject
        val cases = doc["cases"]!!.jsonArray.map { it.jsonObject }
        assertTrue(cases.isNotEmpty(), "no cases")
        val failures = cases.mapNotNull { case ->
            val want = case["expect"]!!.jsonObject.string("outcome")
            val client = runCatching {
                testBasecampClient {
                    accessToken("test")
                    baseUrl = case.string("base_url")!!
                    engine = MockEngine { respondOk("") }
                }
            }.getOrNull()
            // A client that refuses the base URL passes a case expecting foreign
            // (such a base URL contributes no origin) or marked client_may_refuse.
            val got = if (client == null) {
                if (case.string("client_may_refuse") == "true") want else "foreign"
            } else {
                try {
                    when (client.forAccount("1234567").resolveUrl(case.string("url")!!)) {
                        is ResolvedUrl.Resource -> "resource"
                        is ResolvedUrl.OtherAccount -> "other_account"
                        is ResolvedUrl.Unrecognized -> "unrecognized"
                        ResolvedUrl.Foreign -> "foreign"
                        ResolvedUrl.Invalid -> "invalid"
                    }
                } finally {
                    client.close()
                }
            }
            if (got == want) null else "${case.string("name")}: $got, want $want"
        }
        if (failures.isNotEmpty()) fail(failures.joinToString("\n"))
    }

    // Java sees no default arguments: the four-argument constructor and copy
    // it called before hasUnappliedQuery joined ResourceRef must still exist.
    @Test
    fun javaKeepsTheFourArgumentConstructorAndCopy() {
        val four = arrayOf(ResourceKind::class.java, java.lang.Long::class.java, List::class.java, java.lang.Long::class.java)
        val made = ResourceRef::class.java.getConstructor(*four).newInstance(ResourceKind.TimesheetReport, null, emptyList<ResourceParam>(), null)
        assertEquals(false, made.hasUnappliedQuery)
        val flagged = made.copy(hasUnappliedQuery = true)
        val copied = ResourceRef::class.java.getMethod("copy", *four).invoke(flagged, ResourceKind.ProgressReport, null, emptyList<ResourceParam>(), 7L) as ResourceRef
        assertEquals(ResourceRef(ResourceKind.ProgressReport, null, emptyList(), 7L, hasUnappliedQuery = true), copied)
    }

    private fun JsonObject.string(key: String): String? = (this[key] as? JsonPrimitive)?.contentOrNull

    private fun check(account: AccountClient, case: JsonObject) {
        val url = case["url"]!!.jsonPrimitive.content
        val origins = case["origins"]?.jsonArray?.map { it.jsonPrimitive.content } ?: emptyList()
        val expect = case["expect"]!!.jsonObject

        if (expect.string("error") != null) {
            val error = runCatching { account.resolveUrl(url, origins) }.exceptionOrNull()
            assertTrue(error is BasecampException.Usage, "want a usage error, got ${error ?: "a result"}")
            return
        }
        val got = account.resolveUrl(url, origins)
        val accountId = expect.string("account_id")
        val want: ResolvedUrl = when (val outcome = expect.string("outcome")) {
            "resource" -> ResolvedUrl.Resource(
                accountId = accountId!!,
                resource = ResourceRef(
                    kind = ResourceKind.valueOf(expect.string("kind")!!),
                    bucketId = (expect["bucket_id"] as? JsonPrimitive)?.longOrNull,
                    params = expect["params"]!!.jsonArray.map { p ->
                        val o = p.jsonObject
                        val name = o.string("name")!!
                        val value = o["value"]!!.jsonPrimitive
                        if (value.isString) ResourceParam.Date(name, value.content) else ResourceParam.Id(name, value.longOrNull!!)
                    },
                    anchor = (expect["anchor"] as? JsonPrimitive)?.longOrNull,
                    hasUnappliedQuery = (expect["has_unapplied_query"] as? JsonPrimitive)?.booleanOrNull ?: false,
                ),
            )
            "other_account" -> ResolvedUrl.OtherAccount(accountId!!)
            "unrecognized" -> ResolvedUrl.Unrecognized(accountId)
            "foreign" -> ResolvedUrl.Foreign
            "invalid" -> ResolvedUrl.Invalid
            else -> error("unknown outcome $outcome")
        }
        assertEquals(want, got)
        if (got is ResolvedUrl.Resource) assertEquals(expect.string("operation"), got.resource.operation)
        assertEquals(accountId, got.accountId)
    }
}
