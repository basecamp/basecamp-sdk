package com.basecamp.sdk.serialization

import kotlinx.serialization.KSerializer
import kotlinx.serialization.SerializationException
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.JsonDecoder
import kotlinx.serialization.json.JsonPrimitive
import kotlin.math.abs
import kotlin.math.sign
import kotlin.math.truncate

/**
 * A serializer for Int fields that flexibly handles the BC3 API's
 * float-encoded integer dimensions (e.g. `1024.0`). kotlinx's default Int
 * decoder rejects a JSON number carrying a fractional token, so pixel
 * dimensions like a rich-text attachment's `width`/`height` — which the API
 * may serialize float-spelled — need this bridge. Mirrors
 * [FlexibleLongSerializer] and matches Go's `types.FlexInt`.
 *
 * - JSON number `1024` → `1024`
 * - JSON number `1024.0` → `1024`
 * - JSON string `"1024"` → `1024`
 * - JSON number `752.0000000000001` → `752` (floating-point noise)
 * - JSON number `538.125` → `538`, `1012.5` → `1013` (a real fraction rounds
 *   half away from zero, as Go's `math.Round`)
 * - a value that rounds outside Int range → throws
 *
 * The API serves real fractions for some dimensions (a PDF page size in
 * points, a scaled image, a rich-text attachment's computed size). A
 * dimension is a display hint, so one fraction must not fail the response.
 *
 * A JSON `null` is handled by the nullable field wrapper (`Int?`) before this
 * serializer is invoked, so a null dimension stays null rather than being
 * coerced to a sentinel 0.
 */
object FlexibleIntSerializer : KSerializer<Int> {
    /** How far from an integer a number could sit and still read as it, before every finite number rounded. */
    @Deprecated("Every finite number now rounds to the nearest integer; no tolerance applies.")
    const val TOLERANCE = 1e-6

    override val descriptor: SerialDescriptor =
        PrimitiveSerialDescriptor("FlexibleInt", PrimitiveKind.INT)

    override fun serialize(encoder: Encoder, value: Int) {
        encoder.encodeInt(value)
    }

    override fun deserialize(decoder: Decoder): Int {
        val jsonDecoder = decoder as? JsonDecoder
            ?: return decoder.decodeInt()

        val element = jsonDecoder.decodeJsonElement()
        if (element is JsonPrimitive) {
            val d = element.content.toDoubleOrNull()
                ?: throw SerializationException("FlexibleInt: ${element.content} is not a number")
            // A string spelling "NaN" or "Infinity" parses as a Double; refuse it
            // here, since NaN fails every comparison below and would read as 0.
            if (!d.isFinite()) {
                throw SerializationException("FlexibleInt: $d is not a finite number")
            }
            val n = roundHalfAwayFromZero(d)
            if (n < Int.MIN_VALUE.toDouble() || n > Int.MAX_VALUE.toDouble()) {
                throw SerializationException("FlexibleInt: $d overflows Int")
            }
            return n.toInt()
        }
        throw SerializationException("FlexibleInt: expected a JSON number")
    }

    // kotlin.math.round rounds ties to even (1012.5 → 1012) and roundToInt
    // rounds them up (-752.5 → -752); Go, Rust, Swift and Ruby round them away
    // from zero. floor(d + 0.5) would misread 0.49999999999999994 as 1.
    private fun roundHalfAwayFromZero(d: Double): Double {
        val whole = truncate(d)
        return if (abs(d - whole) >= 0.5) whole + sign(d) else whole
    }
}
