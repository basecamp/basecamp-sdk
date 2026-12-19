package com.basecamp.sdk.webhooks

/**
 * HMAC-SHA256 webhook signature verification.
 *
 * Basecamp does not sign webhook deliveries: they carry no
 * `X-Basecamp-Signature` header and a webhook has no secret, so this returns
 * `false` for every delivery straight from Basecamp. It verifies a hex-encoded
 * HMAC-SHA256 signature that something of your own (a relay that re-signs each
 * delivery) adds. To authenticate Basecamp's deliveries, put an unguessable
 * token in the registered `payload_url` and check it (SPEC.md §15).
 *
 * ```kotlin
 * val isValid = verifyWebhookSignature(
 *     payload = requestBody,
 *     signature = headers["X-Basecamp-Signature"],
 *     secret = webhookSecret,
 * )
 * ```
 */
expect fun verifyWebhookSignature(payload: ByteArray, signature: String, secret: String): Boolean

/**
 * Computes the HMAC-SHA256 signature for a webhook payload.
 * Useful for testing webhook handlers.
 */
expect fun computeWebhookSignature(payload: ByteArray, secret: String): String

/**
 * Verifies a webhook signature from string payload.
 */
fun verifyWebhookSignature(payload: String, signature: String, secret: String): Boolean {
    if (secret.isBlank() || signature.isBlank()) return false
    return verifyWebhookSignature(payload.encodeToByteArray(), signature, secret)
}

/**
 * Computes the HMAC-SHA256 signature for a string payload.
 */
fun computeWebhookSignature(payload: String, secret: String): String =
    computeWebhookSignature(payload.encodeToByteArray(), secret)
