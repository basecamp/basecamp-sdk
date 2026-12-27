package com.basecamp.sdk

import com.basecamp.sdk.generated.Metadata
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.boolean
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.long
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * The retry table as it is once built, against the behavior model it comes from: every
 * operation, no other name, and the same config for each.
 */
class OperationMetadataTest {

    private fun behaviorModel(): JsonObject {
        var dir: File? = File(".").absoluteFile
        while (dir != null && !File(dir, "behavior-model.json").isFile) dir = dir.parentFile
        val root = requireNotNull(dir) { "could not locate behavior-model.json from " + File(".").absolutePath }
        return Json.parseToJsonElement(File(root, "behavior-model.json").readText()).jsonObject
    }

    @Test
    fun holdsEveryOperationWithItsOwnConfig() {
        val expected = behaviorModel().getValue("operations").jsonObject.mapValues { (_, operation) ->
            val retry = operation.jsonObject["retry"]?.jsonObject
            Metadata.OperationConfig(
                idempotent = operation.jsonObject["idempotent"]?.jsonPrimitive?.boolean ?: false,
                retry = retry?.let {
                    Metadata.RetryConfig(
                        maxRetries = it.getValue("max").jsonPrimitive.int,
                        baseDelayMs = it.getValue("base_delay_ms").jsonPrimitive.long,
                        backoff = it.getValue("backoff").jsonPrimitive.content,
                        retryOn = it.getValue("retry_on").jsonArray.map { status -> status.jsonPrimitive.int }.toSet(),
                    )
                },
            )
        }

        assertTrue(expected.size > 300, "the behavior model lists only ${expected.size} operations")
        assertEquals(expected, Metadata.operations)
    }
}
