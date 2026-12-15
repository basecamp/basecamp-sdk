package com.basecamp.sdk

import io.ktor.http.Headers
import kotlin.test.Test
import kotlin.test.assertTrue

/**
 * [ExecutorResponse] grew [ExecutorResponse.walkTag] (SPEC.md §13 "Page
 * walks") as a last parameter with a default. Code compiled against an
 * earlier SDK links to the constructor it was compiled against, or to that
 * constructor's default-arguments bridge (`…, int, DefaultConstructorMarker`):
 * both shapes from before must still be emitted.
 */
class ExecutorResponseSurfaceTest {
    private val marker = Class.forName("kotlin.jvm.internal.DefaultConstructorMarker")
    private val int = Int::class.javaPrimitiveType!!
    private val boolean = Boolean::class.javaPrimitiveType!!

    private fun has(vararg types: Class<*>): Boolean =
        ExecutorResponse::class.java.declaredConstructors.any { it.parameterTypes.contentEquals(arrayOf(*types)) }

    @Test
    fun everyEarlierConstructorShapeIsStillEmitted() {
        val before = arrayOf(int, Headers::class.java, ByteArray::class.java, String::class.java)
        for (shape in listOf(before, before + boolean)) {
            assertTrue(has(*shape), "the constructor ${shape.map { it.simpleName }}")
            assertTrue(has(*shape, int, marker), "the default-arguments bridge of ${shape.map { it.simpleName }}")
        }
        assertTrue(has(*before, boolean, String::class.java), "the constructor with walkTag")
    }
}
