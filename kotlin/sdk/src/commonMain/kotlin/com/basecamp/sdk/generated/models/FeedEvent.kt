@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * One feed row: a thin pointer, not resource state. Refetch the referenced
 * recording through the canonical resource APIs before acting on it. The same
 * shape rides the inbox (`InboxItem.event`) and, with two transport-only
 * extras, the live stream.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class FeedEvent(
    /** Feed-global event id; the poll lane serves ids in strict ascending order. */
    val id: Long,
    /** Event kind (e.g. `message_created`). */
    val kind: String,
    /** The action that produced the event (e.g. `created`). */
    val action: String,
    /** Cataloged event type (e.g. `message.created`). Only cataloged types are served. */
    @SerialName("event_type") val eventType: String,
    /** The bucket (project or circle) the recording lives in. */
    @SerialName("bucket_id") val bucketId: Long,
    /** The person the action is attributed to. */
    @SerialName("creator_id") val creatorId: Long,
    /** The recording the event references. */
    @SerialName("recording_id") val recordingId: Long,
    @SerialName("created_at") val createdAt: Instant,
    /**
     * The agent that carried out a delegated action; `null` on the wire when the
     * action was performed directly. The effective performer — used by the
     * `performers`/`exclude_performers` filters — is this when present, else
     * `creator_id`.
     */
    @SerialName("performed_by_id") val performedById: Long? = null,
    /**
     * Type-specific details, carried verbatim as a JSON document — present only
     * for the types that publish one, absent (not empty) for every other type.
     * `boost.created` publishes `boost_id`, plus `boosted_event_id` and
     * `boosted_event_type`, both `null` for a boost on the recording itself
     * (`boosted_event_type` also `null` when the boosted event's kind is not
     * cataloged); `card.moved` publishes `column_id` and `previous_column_id`,
     * the containing columns (going on hold within a column reports the same
     * column twice). Verbatim on purpose: the connector's push lane delivers
     * the same object, and a typed projection would drop explicit nulls and
     * any member a newly cataloged type adds, making the two lanes disagree.
     * Go carries it as `json.RawMessage`; TypeScript `unknown`; Python `Any`;
     * Ruby a Hash; Kotlin `JsonElement`; Rust `serde_json::Value`; Swift the
     * SDK's `JSONValue` (numbers as `Double`).
     */
    val details: JsonElement? = null
)
