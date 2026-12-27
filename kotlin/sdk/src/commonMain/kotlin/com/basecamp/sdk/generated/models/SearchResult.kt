@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant
import com.basecamp.sdk.FlexibleTime
import com.basecamp.sdk.serialization.FlexibleIntSerializer

/**
 * One hit from account-wide search — a polymorphic projection over every
 * searchable recording type.
 *
 * Most result types render the common recording envelope
 * (`recordings/_recording.json.jbuilder`) plus their own recordable partial,
 * but `api_search_result_template_path` special-cases four branches — chat
 * lines, kanban (card table) lists, file attachments and gauge needles — and
 * the file-attachment branch writes its own projection from scratch instead
 * of the envelope. Members are therefore optional unless every branch emits
 * them; the doc comments name the branches that carry each optional member.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class SearchResult(
    /**
     * Always present, always null. `api/searches/show.json.jbuilder` renders the
     * recording's own partial and then unconditionally overwrites `content` with
     * `nil` to strip the large HTML body out of the search payload. The key is
     * therefore guaranteed present on every result — required — and its value is
     * guaranteed null. Read `plain_text_content` instead.
     *
     * BC3 also renders `content_version` on a message or document result. It is
     * left out here on purpose: a version vouches for the content read with it,
     * and a result carries none. Read the message or document before updating it.
     */
    val content: String?,
    /**
     * Always present, always null — the description-attribute counterpart to
     * `content`. Read `plain_text_description` instead.
     */
    val description: String?,
    /**
     * The recording id. Optional only because the file-attachment branch
     * (`searches/_attachment.json.jbuilder`) skips the recording envelope and
     * emits none of the top-level id/title/type/url/app_url keys; every other
     * branch emits all five.
     */
    val id: Long? = null,
    val status: String? = null,
    @SerialName("visible_to_clients") val visibleToClients: Boolean? = null,
    @SerialName("created_at") val createdAt: Instant? = null,
    @SerialName("updated_at") val updatedAt: Instant? = null,
    /**
     * See `id` — omitted by the file-attachment branch, emitted by every other
     * branch.
     */
    val title: String? = null,
    @SerialName("inherits_status") val inheritsStatus: Boolean? = null,
    /**
     * See `id` — omitted by the file-attachment branch, emitted by every other
     * branch. A file-attachment hit is therefore recognizable by the absence
     * of this key (its file keys, `filename` through `app_download_url`, are
     * the positive signal).
     */
    val type: String? = null,
    /**
     * See `id` — omitted by the file-attachment branch, emitted by every other
     * branch.
     */
    val url: String? = null,
    /**
     * See `id` — omitted by the file-attachment branch, emitted by every other
     * branch.
     */
    @SerialName("app_url") val appUrl: String? = null,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    /**
     * Subscription URL, emitted by the common recording envelope for any
     * subscribable result — kanban lists and gauge needles among the special
     * branches, plus subscribable generic-branch types (messages, todos, …).
     */
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    /**
     * URL of the Bubble Up record for this recording (BC5 addition). Optional
     * here because this is a polymorphic projection:
     * `recordings/_recording.json.jbuilder` emits the key only when the caller
     * passes `local_assigns[:bubbleupable]`, and `todolists/_todolist` is the
     * only partial that does. So a Todolist-shaped instance carries it and the
     * other recording types do not.
     */
    @SerialName("bubble_up_url") val bubbleUpUrl: String? = null,
    val parent: RecordingParent? = null,
    val bucket: RecordingBucket? = null,
    val creator: Person? = null,
    /**
     * A highlighted, truncated excerpt of the recording's content — **not** plain
     * text despite the name. `excerpt_and_highlight_matches` converts the rich
     * text with `to_plain_text`, escapes it with `html_escape_once`, then wraps
     * each query match in `<mark class="circled-text"><span></span>…</mark>` and
     * truncates the result to 300 characters. Treat it as an HTML fragment.
     *
     * Optional and non-nullable: emitted only when the underlying recordable
     * responds to `content`, so a result whose type has no content attribute
     * omits the key entirely rather than sending null.
     */
    @SerialName("plain_text_content") val plainTextContent: String? = null,
    /**
     * The description-attribute counterpart to `plain_text_content`, with the
     * same highlighting, escaping, and 300-character truncation. Optional and
     * non-nullable — omitted when the recordable has no description attribute.
     */
    @SerialName("plain_text_description") val plainTextDescription: String? = null,
    /**
     * Rich-text companion arrays carried through the polymorphic search
     * projection. A given result is one recording type, so it carries only
     * the array matching its rich-text attribute (`content_attachments` for a
     * Comment/Message, `description_attachments` for a Todo); a webhook-sourced
     * result carries neither. Optional (no `@required`), non-nullable.
     */
    @SerialName("content_attachments") val contentAttachments: List<RichTextAttachment>? = null,
    /** See `content_attachments` — the description-attribute companion array. */
    @SerialName("description_attachments") val descriptionAttachments: List<RichTextAttachment>? = null,
    /**
     * File attachments on the result, in either of two wire shapes — see
     * `SearchResultAttachment`.
     *
     * For a result whose recordable carries downloadable rich-text
     * attachments, `searches/show.json.jbuilder` emits this key through the
     * same `attachments/_attachment` partial that builds the rich-text
     * companion array above, so it repeats that array's elements. For a chat
     * *upload* line, `chats/lines/_upload.json.jbuilder` instead builds a
     * aggregate inline (a `title` and `url` over the blob's own fields) — and because upload lines have no
     * rich-text attribute, the show template never overwrites it, so that
     * distinct shape survives to the wire.
     */
    val attachments: List<SearchResultAttachment>? = null,
    val subject: String? = null,
    /**
     * Boost count, emitted by the recording envelope when the branch passes
     * `boostable` — chat lines and gauge needles.
     */
    @SerialName("boosts_count") val boostsCount: Int? = null,
    /** See `boosts_count` — the companion URL. */
    @SerialName("boosts_url") val boostsUrl: String? = null,
    /**
     * Language of a code chat line (`chats/lines/_code.json.jbuilder`);
     * validated present on the model, so never null when the key is emitted.
     */
    val language: String? = null,
    /**
     * Image URL of a soundtracked (play-kind) chat line whose sound carries an
     * image; such a line emits `image_url` in place of `content`.
     */
    @SerialName("image_url") val imageUrl: String? = null,
    /** Sound URL of a play-kind chat line; always emitted for that kind. */
    @SerialName("sound_url") val soundUrl: String? = null,
    /** The ID of the line a chat-line reply quotes (BC3 #14407). */
    @SerialName("original_id") val originalId: Long? = null,
    val original: CampfireLineOriginal? = null,
    /** Everyone subscribed to the kanban list, as full Person projections. */
    val subscribers: List<Person>? = null,
    /**
     * Color of a kanban list, gauge needle, to-do list or Docs & Files item.
     * Emitted unconditionally by those partials with a null value when unset, so
     * it is nullable (the enhance pass layers `nullable: true` onto the OpenAPI).
     */
    val color: String? = null,
    /** Number of cards in the kanban list. */
    @SerialName("cards_count") val cardsCount: Int? = null,
    /**
     * Number of cards archived in the kanban list, on hold included
     * (BC3 #14599).
     */
    @SerialName("archived_cards_count") val archivedCardsCount: Int? = null,
    /**
     * Comment count of a kanban list, card or gauge needle (branch-partial key,
     * singular `comment_count` — distinct from the envelope's
     * `comments_count`, which a card and a needle also carry).
     */
    @SerialName("comment_count") val commentCount: Int? = null,
    /** API URL of the kanban list's cards. */
    @SerialName("cards_url") val cardsUrl: String? = null,
    @SerialName("on_hold") val onHold: CardColumnOnHold? = null,
    /**
     * Comment count, emitted by the recording envelope when the branch passes
     * `commentable` — gauge needles among the special branches, plus
     * commentable generic-branch types.
     */
    @SerialName("comments_count") val commentsCount: Int? = null,
    /** See `comments_count` — the companion URL. */
    @SerialName("comments_url") val commentsUrl: String? = null,
    /**
     * Position of the result. Two emitters share the key: the recording
     * envelope emits list position for positioned recordings (kanban lists
     * among the special branches), and the gauge-needle branch overwrites it
     * with the needle's own 0–100 gauge position.
     */
    val position: Int? = null,
    /**
     * Filename of a file-attachment hit. This and the following file keys are
     * emitted only by the file-attachment branch — the one branch that omits
     * the id/title/type/url/app_url envelope keys.
     */
    val filename: String? = null,
    /** MIME type of a file-attachment hit. */
    @SerialName("content_type") val contentType: String? = null,
    /** Size in bytes of a file-attachment hit. */
    @SerialName("byte_size") val byteSize: Long? = null,
    /** Whether the file can be previewed. */
    val previewable: Boolean? = null,
    /**
     * Pixel width, emitted only when the file is previewable. May be
     * float-spelled (`1024.0`) and nullable, like every other blob dimension —
     * see `RichTextAttachment.width` for the cross-SDK typing note.
     */
    @Serializable(with = FlexibleIntSerializer::class)
    val width: Int? = null,
    /**
     * See `width` — same conditional emission and nullable/float-spelled
     * behavior.
     */
    @Serializable(with = FlexibleIntSerializer::class)
    val height: Int? = null,
    /** Full-size preview URL of a file-attachment hit. */
    @SerialName("preview_url") val previewUrl: String? = null,
    /** Thumbnail URL of a file-attachment hit. */
    @SerialName("thumbnail_url") val thumbnailUrl: String? = null,
    /** Authenticated download URL of a file-attachment hit. */
    @SerialName("download_url") val downloadUrl: String? = null,
    /** Web (app-host) download URL of a file-attachment hit. */
    @SerialName("app_download_url") val appDownloadUrl: String? = null,
    /**
     * Whether a to-do, card or subtask is done, or every to-do in a to-do list
     * is. Absent on every other type of result.
     */
    val completed: Boolean? = null,
    /** Whether a schedule entry is all-day. Absent on every other type of result. */
    @SerialName("all_day") val allDay: Boolean? = null,
    /**
     * When a schedule entry starts: a date for an all-day entry, else a
     * timestamp, as ScheduleEntry's `starts_at` describes. Absent on every other
     * type of result.
     */
    @SerialName("starts_at") val startsAt: FlexibleTime? = null,
    /** When a schedule entry ends. See `starts_at`. */
    @SerialName("ends_at") val endsAt: FlexibleTime? = null,
    /**
     * Number of documents directly in a folder. Absent on every other type of
     * result, like the two counts below. The three are not everything in the
     * folder: Google documents and cloud files have no count of their own.
     */
    @SerialName("documents_count") val documentsCount: Int? = null,
    /** Number of uploads directly in a folder. See `documents_count`. */
    @SerialName("uploads_count") val uploadsCount: Int? = null,
    /** Number of folders directly in a folder. See `documents_count`. */
    @SerialName("vaults_count") val vaultsCount: Int? = null,
    /**
     * A schedule entry's title, as ScheduleEntry's `summary`; null when the entry
     * has none. Absent on every other type of result.
     */
    val summary: String? = null,
    /**
     * A to-do list's name, the same text as its `title`. Absent on every other
     * type of result.
     */
    val name: String? = null,
    val category: RecordingCategory? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }

    /** [bubbleUpUrl] as a typed [BubbleUpLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bubbleUpLink: BubbleUpLink? get() = bubbleUpUrl?.let { BubbleUpLink(it) }
}
