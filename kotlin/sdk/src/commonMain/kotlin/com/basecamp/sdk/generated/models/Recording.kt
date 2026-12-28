@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant
import com.basecamp.sdk.CalendarDate

/**
 * Recording entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Recording(
    val id: Long,
    val status: RecordingStatus,
    @SerialName("visible_to_clients") val visibleToClients: Boolean,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val title: String,
    @SerialName("inherits_status") val inheritsStatus: Boolean,
    val type: RecordingType,
    /**
     * The record's address in the API: JSON, for the SDK. To open the record in
     * Basecamp or a browser, use `app_url`. Exception: in the `type=Door` (external-link)
     * projection, `url` is the door's **external destination address** (e.g. the
     * Figma/Dropbox URL) and `app_url` is the Basecamp redirector — see the
     * door-specific `service`/`description` fields below.
     */
    val url: String,
    /** The record's web address, to open in Basecamp or a browser. */
    @SerialName("app_url") val appUrl: String,
    val bucket: RecordingBucket,
    val creator: Person,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    /**
     * URL of the Bubble Up record for this recording (BC5 addition). Optional
     * here because this is a polymorphic projection:
     * `recordings/_recording.json.jbuilder` emits the key only when the caller
     * passes `local_assigns[:bubbleupable]`, and `todolists/_todolist` is the
     * only partial that does. So a Todolist-shaped instance carries it and the
     * other recording types do not.
     */
    @SerialName("bubble_up_url") val bubbleUpUrl: String? = null,
    val content: String? = null,
    /**
     * Rich-text companion arrays carried through the generic recording
     * projection (`to_recordable_partial_path` renders the full type-specific
     * partial). A given recording is one type, so it carries only the array
     * matching its rich-text attribute (`content_attachments` for a
     * Comment/Message, `description_attachments` for a Todo/Card); a
     * webhook-sourced recording (base partial) carries neither. Optional (no
     * `@required`), non-nullable.
     */
    @SerialName("content_attachments") val contentAttachments: List<RichTextAttachment>? = null,
    /** See `content_attachments` — the description-attribute companion array. */
    @SerialName("description_attachments") val descriptionAttachments: List<RichTextAttachment>? = null,
    @SerialName("comments_count") val commentsCount: Int? = null,
    @SerialName("comments_url") val commentsUrl: String? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    /**
     * Boost count/URL. Carried on boostable recordings — notably the account-wide
     * aggregate feeds (`/messages.json`, `/comments.json`), whose type-specific
     * partials render with `boostable: true`. Optional (absent on non-boostable
     * recordings and on the base/webhook partial).
     */
    @SerialName("boosts_count") val boostsCount: Int? = null,
    @SerialName("boosts_url") val boostsUrl: String? = null,
    /**
     * Subtask count/URL. Carried on subtaskable recordings — to-dos and cards,
     * whose type-specific partials render with `subtaskable: true` (BC3
     * #12659). Optional (absent on every other recording type and on the
     * base/webhook partial).
     */
    @SerialName("subtasks_count") val subtasksCount: Int? = null,
    @SerialName("subtasks_completed_count") val subtasksCompletedCount: Int? = null,
    @SerialName("subtasks_url") val subtasksUrl: String? = null,
    /**
     * Message subject. Present on `Message` recordings — notably the account-wide
     * `/messages.json` aggregate feed, whose message partial renders `subject`.
     */
    val subject: String? = null,
    val category: RecordingCategory? = null,
    /**
     * Check-in grouping date (YYYY-MM-DD). Present on automatic check-in answer
     * (`Question::Answer`) recordings — notably the `/checkins.json` aggregate
     * feed, whose answer partial renders `group_on`.
     */
    @SerialName("group_on") val groupOn: CalendarDate? = null,
    /**
     * Sender of an inbox forward. Present on `Inbox::Forward` recordings — notably
     * the `/forwards.json` aggregate feed, whose forward partial renders `from`.
     */
    val from: String? = null,
    /**
     * Reply count/URL for an inbox forward. Present on `Inbox::Forward`
     * recordings — notably the `/forwards.json` aggregate feed.
     */
    @SerialName("replies_count") val repliesCount: Int? = null,
    @SerialName("replies_url") val repliesUrl: String? = null,
    /**
     * Ordinal position within the project's External links section. Present on
     * `Door` (external-link) recordings.
     */
    val position: Int? = null,
    /**
     * Rich-text (HTML) description shown beneath an external link. Present only
     * on `Door` recordings returned by the `type=Door` recordings query (the only
     * endpoint that returns the full door shape). The external destination
     * address is `url` (not this field); `app_url` is the Basecamp redirector.
     * See `spec/api-gaps/external-links-doors.md`.
     */
    val description: String? = null,
    val service: DoorService? = null,
    val parent: RecordingParent? = null,
    /**
     * Present on a message, document or comment (BC3 #15108, #15264): see
     * `Message.content_version`, `Document.content_version` and
     * `Comment.content_version`.
     */
    @SerialName("content_version") val contentVersion: String? = null,
    /** Backlinks only: when this recording was last saved with the link in it. */
    @SerialName("referenced_at") val referencedAt: Instant? = null,
    /**
     * Backlinks only: plain text around the link, up to ten words on each side,
     * with `…` where it was cut. Null when the link's text isn't in the
     * recording's text.
     */
    val excerpt: String? = null,
    /**
     * Backlinks only: the link's text, to highlight in `excerpt`. Match it
     * without regard to case. Null when `excerpt` is.
     */
    @SerialName("excerpt_highlight") val excerptHighlight: String? = null,
    /**
     * Backlinks only: the Ping's name, when this recording is in a Ping. An
     * unnamed Ping is named for the other people in it.
     */
    @SerialName("ping_title") val pingTitle: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [bubbleUpUrl] as a typed [BubbleUpLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bubbleUpLink: BubbleUpLink? get() = bubbleUpUrl?.let { BubbleUpLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
