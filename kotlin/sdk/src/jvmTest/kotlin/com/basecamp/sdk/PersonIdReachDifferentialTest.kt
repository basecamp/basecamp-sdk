package com.basecamp.sdk

import com.basecamp.sdk.serialization.normalizePersonIds
import kotlinx.serialization.KSerializer
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.serializer
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * Where the one-pass person decode reaches, against where the body rewrite did.
 *
 * `BaseService` used to run [normalizePersonIds] over every body before the
 * typed decode, so a sentinel id was rewritten on ANY object carrying
 * `personable_type`, whatever type it decoded into. Now only the generated
 * `Person` labels it (`OnePassPersonSerializer`). This decodes every response
 * body the repo holds — every `spec/fixtures` file and every
 * `conformance/tests` mock body — into every serializable generated type, both
 * ways: the old pipeline (normalize, then decode) and the new one (decode). The
 * outcomes must be equal: both fail, or both succeed with equal values.
 *
 * No body in the corpus carries a sentinel id, so on the bodies as written the
 * normalizer changes nothing and the comparison only shows that nothing else
 * moved. The seeded pass is the one that tests reach: for each object carrying
 * `personable_type`, one at a time, its id becomes `"basecamp"`, and the body is
 * compared again in every type it decodes into. Where they differ, the seeded
 * object is followed down the OpenAPI schema to what it decodes as: a `Person`
 * must never differ; anything else whose id the reference reads as a strict
 * `int64`, or a free-form member, is the narrowing SPEC.md "Person Ids Off the
 * Wire" describes.
 */
class PersonIdReachDifferentialTest {
    // The client's configuration (BasecampClient.json).
    private val json = Json {
        ignoreUnknownKeys = true
        coerceInputValues = true
    }

    private val root: File = generateSequence(File("").absoluteFile) { it.parentFile }
        .first { File(it, "openapi.json").isFile && File(it, "conformance/tests").isDirectory }

    private fun corpus(): List<Pair<String, JsonElement>> {
        val fixtures = File(root, "spec/fixtures").walkTopDown()
            .filter { it.isFile && it.extension == "json" }
            .sortedBy { it.path }
            .map { it.relativeTo(root).path to json.parseToJsonElement(it.readText()) }
            .toList()
        val mocks = File(root, "conformance/tests").listFiles()!!
            .filter { it.extension == "json" }
            .sortedBy { it.name }
            .flatMap { file ->
                val tests = json.parseToJsonElement(file.readText()) as? JsonArray ?: return@flatMap emptyList()
                tests.flatMap { test ->
                    val t = test as JsonObject
                    val name = (t["name"] as JsonPrimitive).content
                    (t["mockResponses"] as? JsonArray).orEmpty().mapIndexedNotNull { i, mock ->
                        (mock as JsonObject)["body"]?.let { "${file.name}: $name #$i" to it }
                    }
                }
            }
        return (fixtures + mocks).filter { it.second is JsonObject || it.second is JsonArray }
    }

    /** Every class under the generated packages that has a plugin serializer. */
    private fun types(): List<Pair<String, KSerializer<Any?>>> {
        val base = "com/basecamp/sdk/generated"
        val dirs = Thread.currentThread().contextClassLoader.getResources(base).toList()
            .filter { it.protocol == "file" }.map { File(it.toURI()) }
        return dirs.flatMap { dir -> dir.walkTopDown().filter { it.isFile && it.extension == "class" }.map { it.relativeTo(dir) } }
            .map { "com.basecamp.sdk.generated." + it.path.removeSuffix(".class").replace(File.separatorChar, '.') }
            .filter { !it.contains("\$\$") && !it.endsWith("\$Companion") }
            .distinct().sorted()
            .mapNotNull { name ->
                val cls = Class.forName(name)
                if (cls.typeParameters.isNotEmpty() || cls.isInterface) return@mapNotNull null
                @Suppress("UNCHECKED_CAST")
                runCatching { serializer(cls) as KSerializer<Any?> }.getOrNull()?.let { name.removePrefix("com.basecamp.sdk.generated.") to it }
            }
    }

    private sealed interface Outcome {
        data class Value(val value: Any?) : Outcome
        data object Failed : Outcome
    }

    private fun decode(type: KSerializer<Any?>, body: JsonElement, text: String): Outcome = try {
        Outcome.Value(if (body is JsonArray) json.decodeFromString(ListSerializer(type), text) else json.decodeFromString(type, text))
    } catch (e: Exception) {
        Outcome.Failed
    }

    private fun both(type: KSerializer<Any?>, body: JsonElement): Pair<Outcome, Outcome> {
        val text = body.toString()
        return decode(type, body, normalizePersonIds(text, json)) to decode(type, body, text)
    }

    /** Paths of the objects carrying `personable_type`, in document order. */
    private fun persons(e: JsonElement, path: String = ""): List<String> = when (e) {
        is JsonObject -> (if ("personable_type" in e) listOf(path) else emptyList()) +
            e.entries.flatMap { (k, v) -> persons(v, "$path/$k") }
        is JsonArray -> e.flatMapIndexed { i, v -> persons(v, "$path/$i") }
        else -> emptyList()
    }

    private fun seed(e: JsonElement, at: String, path: String = ""): JsonElement = when (e) {
        is JsonObject -> JsonObject(e.mapValues { (k, v) -> seed(v, at, "$path/$k") }
            .let { if (path == at) it + ("id" to JsonPrimitive("basecamp")) else it })
        is JsonArray -> JsonArray(e.mapIndexed { i, v -> seed(v, at, "$path/$i") })
        else -> e
    }

    private val schemas: JsonObject by lazy {
        val spec = json.parseToJsonElement(File(root, "openapi.json").readText()) as JsonObject
        (spec["components"] as JsonObject)["schemas"] as JsonObject
    }

    /** What the seeded object decodes as, by the OpenAPI schema it lands on. */
    private enum class Kind { Person, StrictId, FreeForm, Other }

    private fun deref(s: JsonObject): Pair<String?, JsonObject> {
        val ref = (s["\$ref"] as? JsonPrimitive)?.content ?: return null to s
        val name = ref.substringAfterLast('/')
        return name to (schemas[name] as JsonObject)
    }

    /**
     * Walks [type]'s schema down [segments] to the object the seed was put in.
     * A plain-integer id is the reference's strict `int64` (only `Person`'s id
     * is `FlexibleInt64`); a schema with no members is a free-form value.
     */
    private fun landing(type: String, segments: List<String>): Pair<String, Kind> {
        var label = type
        // A request schema `XRequestContent` is generated as `XRequest`.
        var cur = (schemas[type] ?: schemas[type + "Content"]) as? JsonObject ?: return "unmapped $type" to Kind.Other
        for (seg in segments) {
            val (name, s) = deref(cur)
            if (name != null) label = name
            val items = s["items"] as? JsonObject
            val next = items ?: (s["properties"] as? JsonObject)?.get(seg) as? JsonObject
                ?: return "$label (free-form below)" to Kind.FreeForm
            if (items == null) label = "$label.$seg"
            cur = next
        }
        val (name, s) = deref(cur)
        if (name != null) label = name
        val id = (s["properties"] as? JsonObject)?.get("id") as? JsonObject
        return label to when {
            name == "Person" -> Kind.Person
            (s["properties"] as? JsonObject).isNullOrEmpty() && s["items"] == null -> Kind.FreeForm
            id != null && (id["type"] as? JsonPrimitive)?.content == "integer" &&
                (id["x-go-type"] as? JsonPrimitive)?.content?.contains("FlexibleInt64") != true -> Kind.StrictId
            else -> Kind.Other
        }
    }

    /**
     * The narrowing is safe only while no other schema can carry the key the
     * rewrite keyed on. The four plain-id person shapes (UpcomingSchedulePerson,
     * MyAssignmentAssignee, OutOfOfficePerson, TemplateLibraryConfirmationPerson)
     * are BC3's `people/_person_minimal` partial — id, name, avatar_url — which
     * renders no `personable_type`, so the rewrite never reached them on the
     * wire. A schema that gains it must decode through the one pass too.
     */
    @Test
    fun onlyPersonDeclaresPersonableType() {
        val declaring = schemas.filter { (_, s) ->
            ((s as JsonObject)["properties"] as? JsonObject)?.containsKey("personable_type") == true
        }.keys
        assertEquals(setOf("Person"), declaring)
    }

    @Test
    fun theOnePassDecodesEveryCorpusBodyAsTheRewriteDid() {
        val bodies = corpus()
        val types = types()
        var pairs = 0
        val differences = mutableListOf<String>()
        var seededBodies = 0
        var seededPairs = 0
        val seededDifferences = mutableListOf<String>()
        val landings = sortedMapOf<String, Int>()
        val unexplained = mutableListOf<String>()
        for ((name, body) in bodies) {
            val decodes = mutableListOf<KSerializer<Any?>>()
            for ((typeName, type) in types) {
                pairs++
                val (old, new) = both(type, body)
                if (old != new) differences += "$name as $typeName: old=$old new=$new"
                if (old is Outcome.Value || new is Outcome.Value) decodes += type
            }
            for (at in persons(body)) {
                seededBodies++
                val seeded = seed(body, at)
                for (type in decodes) {
                    seededPairs++
                    val (old, new) = both(type, seeded)
                    if (old != new) {
                        val typeName = types.first { it.second === type }.first
                        val segments = at.split('/').drop(if (body is JsonArray) 2 else 1)
                        val (where, kind) = landing(typeName.substringAfterLast('.'), segments)
                        val line = "$name at $at as $typeName lands on $where ($kind): " +
                            "old=${old::class.simpleName} new=${new::class.simpleName}"
                        seededDifferences += line
                        landings.merge("$where ($kind)", 1, Int::plus)
                        if (kind != Kind.StrictId && kind != Kind.FreeForm) unexplained += line
                    }
                }
            }
        }
        println("PERSON-REACH bodies=${bodies.size} types=${types.size} pairs=$pairs differences=${differences.size} " +
            "seededBodies=$seededBodies seededPairs=$seededPairs seededDifferences=${seededDifferences.size}")
        landings.forEach { (where, n) -> println("PERSON-REACH-LANDING $where: $n") }
        unexplained.forEach { println("PERSON-REACH-UNEXPLAINED $it") }
        assertTrue(bodies.size > 400, "corpus shrank: ${bodies.size}")
        assertTrue(types.size > 100, "type discovery shrank: ${types.size}")
        assertEquals(emptyList(), differences, "as written")
        // A sentinel on an object that decodes as a Person must come out as
        // the rewrite gave it. It may differ only where the object decodes as
        // something whose id the reference reads strictly, or as free-form JSON.
        assertEquals(emptyList(), unexplained, "seeded")
        assertTrue(seededDifferences.isNotEmpty(), "the seeded pass reached no narrowed shape: it tests nothing")
    }
}
