package com.basecamp.sdk.generator

import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull

/**
 * The Kotlin identifier for an open-enum wire value: SCREAMING_SNAKE_CASE, with
 * a Ruby namespace separator (`::`) and every camel-case boundary as `_`.
 *
 *   "active"            -> ACTIVE
 *   "company_hq"        -> COMPANY_HQ
 *   "Chat::Lines::Text" -> CHAT_LINES_TEXT
 *   "AutolinkedImage"   -> AUTOLINKED_IMAGE
 *
 * Distinctness is checked per enum by [EnumEmitter.generateEnum], which refuses
 * a collision rather than emitting one constant for two values.
 */
fun enumConstantName(value: String): String {
    val words = value
        .replace("::", "_")
        .replace(Regex("([a-z0-9])([A-Z])"), "$1_$2")
        .replace(Regex("([A-Z]+)([A-Z][a-z])"), "$1_$2")
        .replace(Regex("[^A-Za-z0-9]+"), "_")
        .trim('_')
        .uppercase()
    require(words.isNotEmpty()) { "enum value \"$value\" has no identifier characters" }
    return if (words[0].isDigit()) "_$words" else words
}

/**
 * Generates an open enum (SPEC.md §10, Open Enums) as a final class over the
 * raw wire string, with the known values as companion constants.
 *
 * Why not a sealed class with an Unknown(value) case: the raw string IS the
 * value's identity, so a known value cannot decode as unknown, an unknown one
 * re-encodes byte-for-byte, and a caller can send a value this SDK version
 * does not know (RecordingStatus("new")). A sealed hierarchy would make every
 * when exhaustive over today's list, so each value BC3 adds (a compatible
 * change on the wire) would become a compile error in consumers on the next
 * SDK bump; and Unknown("active") would be a second, unequal spelling of a
 * known value. Comparing against a constant (status == RecordingStatus.ACTIVE)
 * works in when, with an else branch.
 *
 * Why not a @JvmInline value class, which this was first: the JVM artifact is
 * public, and a value class mangles every getter, constructor and copy that
 * touches it (getStatus-9xrl9jU), so Java callers of a model with an enum
 * member stop compiling. A plain class costs one allocation per unknown value
 * decoded (known values are the shared constants), which is noise next to the
 * JSON decode. The constructor is private so that every route in, [of] and
 * the serializer, hands back the shared constant for a known value.
 */
class EnumEmitter(private val api: OpenApiParser) {

    fun generateEnum(name: String, values: List<String>): String {
        val constants = values.map { enumConstantName(it) to it }
        val seen = mutableMapOf<String, String>()
        for ((ident, value) in constants) {
            val prior = seen.put(ident, value)
            require(prior == null) { "open enum $name: \"$prior\" and \"$value\" both map to $ident" }
        }
        require(values.toSet().size == values.size) { "open enum $name lists a value twice" }

        val description = (api.getSchema(name)?.get("description") as? JsonPrimitive)?.contentOrNull
            ?.trim()
            ?.replace("*/", "* /")

        val lines = mutableListOf<String>()
        lines += "package com.basecamp.sdk.generated.models"
        lines += ""
        lines += "import kotlin.jvm.JvmField"
        lines += "import kotlin.jvm.JvmStatic"
        lines += "import kotlinx.serialization.KSerializer"
        lines += "import kotlinx.serialization.Serializable"
        lines += "import kotlinx.serialization.descriptors.PrimitiveKind"
        lines += "import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor"
        lines += "import kotlinx.serialization.descriptors.SerialDescriptor"
        lines += "import kotlinx.serialization.encoding.Decoder"
        lines += "import kotlinx.serialization.encoding.Encoder"
        lines += ""
        lines += "/**"
        if (!description.isNullOrEmpty()) {
            description.lines().forEach { lines += " * $it".trimEnd() }
            lines += " *"
        }
        lines += " * An open enum: the wire value is kept as [value], so a value this SDK"
        lines += " * version does not know decodes without failing and re-encodes unchanged."
        lines += " * The known values are the companion constants, listed in [entries]; test"
        lines += " * with == (or when, with an else branch), and [isKnown] says whether the"
        lines += " * value is one of them. `$name(\"x\")` (Kotlin) or `$name.of(\"x\")`"
        lines += " * (Java) gives the constant for a known value and keeps any other string,"
        lines += " * to send a value the SDK does not list yet."
        lines += " *"
        lines += " * @generated from OpenAPI spec — do not edit directly"
        lines += " */"
        lines += "@Serializable(with = $name.Serializer::class)"
        lines += "class $name private constructor(val value: String) {"
        lines += "    /** Whether [value] is one of the values this SDK version knows ([entries]). */"
        lines += "    val isKnown: Boolean get() = this in entries"
        lines += ""
        lines += "    override fun equals(other: Any?): Boolean = other is $name && other.value == value"
        lines += ""
        lines += "    override fun hashCode(): Int = value.hashCode()"
        lines += ""
        lines += "    /** The raw wire value. */"
        lines += "    override fun toString(): String = value"
        lines += ""
        lines += "    companion object {"
        for ((ident, value) in constants) {
            lines += "        /** " + kotlinStringLiteral(value).replace("*/", "* /") + " */"
            lines += "        @JvmField"
            lines += "        val $ident: $name = $name(${kotlinStringLiteral(value)})"
            lines += ""
        }
        lines += "        /** Every value this SDK version knows, in spec order. */"
        lines += "        @JvmField"
        lines += "        val entries: List<$name> = listOf("
        lines += constants.joinToString(",\n") { "            " + it.first }
        lines += "        )"
        lines += ""
        lines += "        /** The constant for a known [value], or [value] kept as an unknown one. */"
        lines += "        @JvmStatic"
        lines += "        fun of(value: String): $name = entries.firstOrNull { it.value == value } ?: $name(value)"
        lines += ""
        lines += "        /** Kotlin spelling of [of]: `$name(\"x\")`. */"
        lines += "        operator fun invoke(value: String): $name = of(value)"
        lines += "    }"
        lines += ""
        lines += "    /** Serializes as the raw string; decodes through [of], so nothing fails. */"
        lines += "    object Serializer : KSerializer<$name> {"
        lines += "        override val descriptor: SerialDescriptor ="
        lines += "            PrimitiveSerialDescriptor(\"com.basecamp.sdk.generated.models.$name\", PrimitiveKind.STRING)"
        lines += ""
        lines += "        override fun serialize(encoder: Encoder, value: $name) = encoder.encodeString(value.value)"
        lines += ""
        lines += "        override fun deserialize(decoder: Decoder): $name = of(decoder.decodeString())"
        lines += "    }"
        lines += "}"
        lines += ""
        return lines.joinToString("\n")
    }
}
