package com.basecamp.sdk

import com.basecamp.sdk.generated.models.Person
import com.basecamp.sdk.serialization.normalizePersonIds
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.test.fail

/**
 * The one-pass person decode against the pipeline it replaced.
 *
 * `BaseService` used to rewrite every body that mentioned `personable_type`
 * with [normalizePersonIds] and then decode it with the plugin's serializer.
 * [Person]'s serializer now labels a sentinel while it decodes. The oracle
 * here is that old pipeline, run for real: normalize the text, then decode
 * with [Person.generatedSerializer] — the plugin's serializer, untouched — and
 * the new path must give the same person, or fail where it failed, on every
 * body.
 */
@OptIn(ExperimentalSerializationApi::class)
class OnePassPersonDecodeTest {
    // The client's configuration (BasecampClient.json).
    private val json = Json {
        ignoreUnknownKeys = true
        coerceInputValues = true
    }

    private val plugin: KSerializer<Person> = Person.generatedSerializer()

    /** The 74 inputs of the person-id corpus (FlexibleLongSerializerTest). */
    private val corpus = listOf(
        "7",
        "0",
        "-0",
        "+0",
        "+7",
        "-7",
        "007",
        "+007",
        "-007",
        "0009223372036854775807",
        "0000000000000000000000009",
        "",
        " ",
        "+",
        "-",
        " 7",
        "7 ",
        " 7 ",
        "\n7",
        "7\n",
        "\t7",
        "7\t",
        "1_0",
        "1_2",
        "0x10",
        "0b11",
        "0o17",
        "010",
        "0X1F",
        "7x",
        "x7",
        "12.0",
        "1e3",
        "12,3",
        "basecamp",
        "campfire",
        "LocalPerson",
        "１２３",
        "７",
        "٠١٢",
        "৭",
        "۷",
        "9223372036854775806",
        "9223372036854775807",
        "9223372036854775808",
        "9223372036854775809",
        "-9223372036854775807",
        "-9223372036854775808",
        "-9223372036854775809",
        "18446744073709551614",
        "18446744073709551615",
        "18446744073709551616",
        "18446744073709551615x",
        "18446744073709551616x",
        "1844674407370955161x",
        "-18446744073709551615x",
        "-18446744073709551616x",
        "99999999999999999999999",
        "99999999999999999999999x",
        "00000000000000000000018446744073709551616",
        "0000000000000000000009223372036854775807",
        "9007199254740991",
        "9007199254740992",
        "9007199254740993",
        "90071992547409931",
        "-9007199254740993",
        "+9223372036854775807",
        "+9223372036854775808",
        "00",
        "0000",
        "-00",
        "٠",
        "৭7",
        "7৭",
    )

    private fun quoted(raw: String): String = JsonPrimitive(raw).toString()

    // Every spelling of the id: each corpus string quoted, bare literals that
    // pass and fail the number path, the shapes that are not ids, and none.
    private val ids: List<String?> = corpus.map(::quoted) + listOf(
        "7", "-7", "0", "9223372036854775807", "9223372036854775808", "7.0", "1e3",
        "null", "true", "[]", "{}", null,
    )
    private val types: List<String?> = listOf("\"User\"", "\"LocalPerson\"", "null", "5", null)
    private val labels: List<String?> = listOf("\"spoofed\"", "null", "5", "{}", null)

    private fun body(id: String?, type: String?, label: String?, labelFirst: Boolean): String {
        val members = mutableListOf("\"name\":\"x\"")
        if (label != null && labelFirst) members += "\"system_label\":$label"
        if (id != null) members += "\"id\":$id"
        if (type != null) members += "\"personable_type\":$type"
        if (label != null && !labelFirst) members += "\"system_label\":$label"
        return members.joinToString(",", "{", "}")
    }

    private fun <T> outcome(block: () -> T): Result<T> = try {
        Result.success(block())
    } catch (e: SerializationException) {
        Result.failure(e)
    }

    private fun <T> assertSameOutcome(old: Result<T>, new: Result<T>, context: String) {
        when {
            old.isSuccess && new.isSuccess -> assertEquals(old.getOrThrow(), new.getOrThrow(), context)
            old.isFailure && new.isFailure -> Unit
            old.isSuccess -> fail("$context: the old pipeline read ${old.getOrNull()}, the one pass failed: ${new.exceptionOrNull()}")
            else -> fail("$context: the old pipeline failed (${old.exceptionOrNull()}), the one pass read ${new.getOrNull()}")
        }
    }

    @Test
    fun theOnePassReadsEveryBodyAsNormalizeThenDecodeDid() {
        var compared = 0
        for (id in ids) for (type in types) for (label in labels) for (labelFirst in listOf(true, false)) {
            if (label == null && !labelFirst) continue
            val text = body(id, type, label, labelFirst)
            val old = outcome { json.decodeFromString(plugin, normalizePersonIds(text, json)) }
            val new = outcome { json.decodeFromString(Person.serializer(), text) }
            assertSameOutcome(old, new, text)
            compared++
        }
        assertEquals(ids.size * types.size * (labels.size * 2 - 1), compared)
    }

    /** The same, a level down and in a list, where a response carries people. */
    @Serializable
    private data class Envelope(val creator: Person, val people: List<Person> = emptyList())

    @Test
    fun nestedPeopleReadAsTheyDid() {
        for (raw in corpus) {
            val person = """{"id":${quoted(raw)},"name":"x","personable_type":"User"}"""
            val untyped = """{"id":${quoted(raw)},"name":"y"}"""
            val text = """{"creator":$person,"people":[$untyped,$person,{"id":7,"name":"z","personable_type":"User"}]}"""
            val old = outcome {
                json.decodeFromString(Envelope.serializer(), normalizePersonIds(text, json))
            }
            val new = outcome { json.decodeFromString(Envelope.serializer(), text) }
            assertSameOutcome(old, new, text)
        }
        val list = """[{"id":"basecamp","name":"Basecamp","personable_type":"LocalPerson"},{"id":"7","name":"A"}]"""
        val people = json.decodeFromString(ListSerializer(Person.serializer()), list)
        assertEquals(listOf(0L, 7L), people.map { it.id })
        assertEquals(listOf("basecamp", null), people.map { it.systemLabel })
    }

    @Test
    fun aSentinelIsLabelledWithoutAnyRewrite() {
        val person = json.decodeFromString(
            Person.serializer(),
            """{"id":"campfire","name":"Campfire","personable_type":"LocalPerson"}""",
        )
        assertEquals(0L, person.id)
        assertEquals("campfire", person.systemLabel)
        // No personable_type, no label: the reader's 0 alone, as before.
        val untyped = json.decodeFromString(Person.serializer(), """{"id":"campfire","name":"Campfire"}""")
        assertEquals(0L, untyped.id)
        assertNull(untyped.systemLabel)
    }

    @Test
    fun aRangeRefusalStillFailsTheRead() {
        assertFailsWith<SerializationException> {
            json.decodeFromString(
                Person.serializer(),
                """{"id":"9223372036854775808","name":"x","personable_type":"User"}""",
            )
        }
    }

    /** Encoding is the plugin's, so a decoded person writes back what it read. */
    @Test
    fun aLabelledPersonRoundTrips() {
        val person = json.decodeFromString(
            Person.serializer(),
            """{"id":"basecamp","name":"Basecamp","personable_type":"LocalPerson"}""",
        )
        val text = json.encodeToString(Person.serializer(), person)
        assertTrue(text.contains("\"system_label\":\"basecamp\""), text)
        assertEquals(person, json.decodeFromString(Person.serializer(), text))
    }
}
