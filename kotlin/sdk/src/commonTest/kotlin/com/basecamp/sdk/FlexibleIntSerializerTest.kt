package com.basecamp.sdk

import com.basecamp.sdk.serialization.FlexibleIntSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull

class FlexibleIntSerializerTest {
    private val json = Json { ignoreUnknownKeys = true }

    @Serializable
    data class Wrapper(
        @Serializable(with = FlexibleIntSerializer::class)
        val width: Int? = null
    )

    @Test
    fun decodesJsonInteger() {
        assertEquals(1024, json.decodeFromString<Wrapper>("""{"width": 1024}""").width)
    }

    @Test
    fun decodesFloatSpelledInteger() {
        // The BC3 API serializes pixel dimensions float-spelled (1024.0).
        assertEquals(1024, json.decodeFromString<Wrapper>("""{"width": 1024.0}""").width)
    }

    @Test
    fun decodesNumericString() {
        assertEquals(1024, json.decodeFromString<Wrapper>("""{"width": "1024"}""").width)
    }

    @Test
    fun decodesNullAsNull() {
        // A non-image blob's null dimension stays null, not a sentinel 0.
        assertNull(json.decodeFromString<Wrapper>("""{"width": null}""").width)
    }

    @Test
    fun decodesAbsentAsNull() {
        assertNull(json.decodeFromString<Wrapper>("""{}""").width)
    }

    @Test
    fun roundsFloatingPointNoise() {
        // Sentry BC-MCP-K/M: the API served 752.0000000000001 and 496.00000000000006.
        for ((input, expected) in listOf(
            "752.0000000000001" to 752,
            "496.00000000000006" to 496,
            "751.9999999999999" to 752,
            "-752.0000000000001" to -752,
            "752.0000009" to 752,
            "2147483647.0000002" to Int.MAX_VALUE,
            "-2147483648.0000002" to Int.MIN_VALUE,
        )) {
            assertEquals(expected, json.decodeFromString<Wrapper>("{\"width\": $input}").width, input)
        }
    }

    @Test
    fun roundsRealFractionsHalfAwayFromZero() {
        // As served: upload metadata (PDF page sizes in points, scaled images)
        // and rich-text attachment sizes.
        for ((input, expected) in listOf(
            "538.125" to 538,
            "1012.5" to 1013,
            "1188.99" to 1189,
            "1447.619" to 1448,
            "2113.76" to 2114,
            "628.0261175288799" to 628,
            "3413.333333333333" to 3413,
            "214.437" to 214,
            "1078.22" to 1078,
            "752.001" to 752,
            "752.0000011" to 752,
            "752.5" to 753,
            "-752.5" to -753,
            "0.5" to 1,
            "-0.5" to -1,
            "0.49999999999999994" to 0,
            "-538.125" to -538,
            "-1012.5" to -1013,
            "2147483647.4" to Int.MAX_VALUE,
            "-2147483648.4" to Int.MIN_VALUE,
        )) {
            assertEquals(expected, json.decodeFromString<Wrapper>("{\"width\": $input}").width, input)
        }
        assertEquals(1013, json.decodeFromString<Wrapper>("""{"width": "1012.5"}""").width)
    }

    @Test
    fun rejectsValuesThatRoundOutsideInt() {
        for (input in listOf("2147483647.5", "-2147483648.5", "2147483647.9999998", "2147483648", "9007199254740993", "1e20")) {
            assertFailsWith<SerializationException>(input) {
                json.decodeFromString<Wrapper>("{\"width\": $input}")
            }
        }
    }

    @Test
    fun rejectsNonFiniteStrings() {
        for (input in listOf("NaN", "-NaN", "Infinity", "-Infinity")) {
            assertFailsWith<SerializationException>(input) {
                json.decodeFromString<Wrapper>("{\"width\": \"$input\"}")
            }
        }
    }

    @Test
    fun roundsFractionalValue() {
        assertEquals(1025, json.decodeFromString<Wrapper>("""{"width": 1024.5}""").width)
    }

    @Test
    fun rejectsOverflow() {
        // 2^31 overflows Int (max 2147483647).
        assertFailsWith<SerializationException> {
            json.decodeFromString<Wrapper>("""{"width": 2147483648}""")
        }
    }

    @Test
    fun encodesAsNumber() {
        assertEquals("""{"width":42}""", json.encodeToString(Wrapper.serializer(), Wrapper(width = 42)))
    }
}
