// The decoder interfaces this delegates through declare experimental members
// (decodeNullableSerializableElement among them).
@file:OptIn(ExperimentalSerializationApi::class)

package com.basecamp.sdk.serialization

import kotlinx.serialization.DeserializationStrategy
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.KSerializer
import kotlinx.serialization.SerializationException
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.encoding.CompositeDecoder
import kotlinx.serialization.encoding.CompositeDecoder.Companion.UNKNOWN_NAME
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.JsonDecoder
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonPrimitive

/**
 * Decodes a person in one pass, labelling a system actor as it reads.
 *
 * BC3 names a system actor (LocalPerson: `"basecamp"`, `"campfire"`) by a
 * non-numeric string where a person's id belongs. The reference reads that id
 * as `0` ([FlexibleLongSerializer]) and, for an object carrying
 * `personable_type`, keeps the string as `system_label`
 * (`coercePersonID`, `go/pkg/basecamp/normalize.go:40-68`). This SDK used to
 * get the label by parsing every response body that mentioned
 * `personable_type` into a tree, rewriting it with [normalizePersonIds], and
 * printing it back out for the real decode — three passes over every such body
 * to change one field on a few objects. Here the person's own serializer does
 * it while the model decodes, so a body is read once, and any caller decoding a
 * stored body onto the model (a response cache, a fixture) gets the same person
 * the SDK would have returned.
 *
 * The rule is the normalizer's, exactly, and it is tested against it row for
 * row (`OnePassPersonDecodeTest`):
 *
 * - The id is read by [FlexibleLongSerializer.fromElement], unchanged: a number
 *   or an integer string is that integer, a range refusal fails the read, a
 *   syntax refusal (the sentinel) is `0`.
 * - A sentinel id on an object whose `personable_type` KEY is present — with
 *   any value, `null` included, as the normalizer tests presence — sets
 *   `system_label` to the id's own text. A `system_label` the body carries is
 *   then never read, in either member order, so the wire cannot choose the
 *   label (and a wrong-typed one cannot fail the read), as in the reference,
 *   where the label is assigned into a map and wins.
 * - Otherwise `system_label` is read as it was: a string, `null` or absent,
 *   and anything else fails the read.
 *
 * Mechanism: [generated] is the plugin's own serializer for the model
 * (`@KeepGeneratedSerializer`), so every other member decodes exactly as it
 * did. It reads through a decoder that passes every call straight to the JSON
 * decoder but two: the `id` element, read as a [JsonElement] once so its text
 * can be seen, and the `system_label` element, held until the end of the
 * object because `personable_type` and `id` may come after it. Nothing is
 * re-encoded and nothing outside the person is touched.
 *
 * Reach: a model the generator marks as a person — one whose `id` is the
 * flexible person id. The normalizer reached any object with
 * `personable_type`, whatever it decoded into; the difference, and why it
 * is the reference's boundary, is SPEC.md "Person Ids Off the Wire".
 */
internal abstract class OnePassPersonSerializer<T>(
    private val generated: KSerializer<T>,
) : KSerializer<T> {
    override val descriptor: SerialDescriptor get() = generated.descriptor

    private val idIndex: Int by lazy {
        val index = descriptor.getElementIndex("id")
        // The id is replaced wholesale by the flexible reader below, so it must
        // BE the flexible reader's field; anything else is generator drift.
        require(index != UNKNOWN_NAME && descriptor.getElementDescriptor(index).serialName ==
            FlexibleLongSerializer.descriptor.serialName) {
            "${descriptor.serialName}: a one-pass person needs a FlexibleLong id"
        }
        index
    }
    private val labelIndex: Int by lazy { descriptor.getElementIndex("system_label") }
    private val typeIndex: Int by lazy { descriptor.getElementIndex("personable_type") }

    /** [value] with its `system_label` replaced; the generated `copy`. */
    protected abstract fun withSystemLabel(value: T, systemLabel: String?): T

    override fun serialize(encoder: Encoder, value: T) = generated.serialize(encoder, value)

    override fun deserialize(decoder: Decoder): T {
        if (decoder !is JsonDecoder) return generated.deserialize(decoder)
        val reading = Reading()
        val value = generated.deserialize(ReadingDecoder(decoder, reading))
        return if (reading.sawLabel || reading.labelsSentinel) {
            withSystemLabel(value, reading.systemLabel())
        } else {
            value
        }
    }

    /** What the pass saw of the three members the label depends on. */
    private class Reading {
        var sawType = false
        var sentinel: String? = null
        var sawLabel = false
        var label: JsonElement = JsonNull

        val labelsSentinel: Boolean get() = sawType && sentinel != null

        fun systemLabel(): String? {
            if (labelsSentinel) return sentinel
            val wire = label
            return when {
                wire is JsonNull -> null
                wire is JsonPrimitive && wire.isString -> wire.content
                // The shape, never the content, as FlexibleLongSerializer does.
                else -> throw SerializationException("system_label: expected a string or null")
            }
        }
    }

    private inner class ReadingDecoder(
        private val inner: Decoder,
        private val reading: Reading,
    ) : Decoder by inner {
        override fun beginStructure(descriptor: SerialDescriptor): CompositeDecoder =
            ReadingComposite(inner.beginStructure(descriptor), reading)
    }

    private inner class ReadingComposite(
        private val inner: CompositeDecoder,
        private val reading: Reading,
    ) : CompositeDecoder by inner {
        override fun decodeElementIndex(descriptor: SerialDescriptor): Int {
            val index = inner.decodeElementIndex(descriptor)
            if (index == typeIndex) reading.sawType = true
            return index
        }

        override fun <V> decodeSerializableElement(
            descriptor: SerialDescriptor,
            index: Int,
            deserializer: DeserializationStrategy<V>,
            previousValue: V?,
        ): V {
            if (index != idIndex) {
                return inner.decodeSerializableElement(descriptor, index, deserializer, previousValue)
            }
            @Suppress("UNCHECKED_CAST")
            return inner.decodeSerializableElement(descriptor, index, IdReader(reading), null) as V
        }

        override fun <V : Any> decodeNullableSerializableElement(
            descriptor: SerialDescriptor,
            index: Int,
            deserializer: DeserializationStrategy<V?>,
            previousValue: V?,
        ): V? {
            if (index != labelIndex) {
                return inner.decodeNullableSerializableElement(descriptor, index, deserializer, previousValue)
            }
            // Held, not judged: whether it is read at all depends on members
            // that may follow it. The model gets it at the end, in deserialize.
            reading.label = inner.decodeSerializableElement(descriptor, index, JsonElement.serializer(), null)
            reading.sawLabel = true
            return null
        }
    }

    /** Reads the id once, noting the sentinel text the label is made from. */
    private class IdReader(private val reading: Reading) : DeserializationStrategy<Long> {
        override val descriptor: SerialDescriptor get() = FlexibleLongSerializer.descriptor

        override fun deserialize(decoder: Decoder): Long {
            val element = (decoder as JsonDecoder).decodeJsonElement()
            // Last one wins, as for every other member of a duplicated key.
            reading.sentinel = if (element is JsonPrimitive && element.isString &&
                parseInt64(element.content) == ParsedInt64.Syntax) element.content else null
            return FlexibleLongSerializer.fromElement(element)
        }
    }
}
