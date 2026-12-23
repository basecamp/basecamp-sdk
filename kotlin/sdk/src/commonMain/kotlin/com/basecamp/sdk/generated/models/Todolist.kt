@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * A to-do list, or a group inside one. There is only this shape.
 *
 * BC3 has no group model: a "group" is a `Todolist` whose parent is another
 * `Todolist` (`Todolist.group?`), there is no `Todolist::Group` class, and
 * `todolists/groups/index.json.jbuilder` and `show.json.jbuilder` both render
 * `todolists/_todolist.json.jbuilder` — the same partial the list routes use.
 * So a group reports `"type": "Todolist"` (the shared recording partial emits
 * `recordable_type`) and carries `description`/`description_attachments` like
 * any other list. Every operation that returns a list or a group returns this
 * structure: the polymorphic GET/PUT, the todoset-scoped list, and the
 * group list, group create and group get.
 *
 * Discriminate STRUCTURALLY, never on `type` — which reads `"Todolist"` for
 * both variants. `_todolist.json.jbuilder` branches on `recording.parent.todoset?`
 * and emits exactly one of:
 *
 * - `groups_url` — a to-do list; its `parent` is a Todoset.
 * - `group_position_url` — a group; its `parent` is a Todolist.
 *
 * The two are mutually exclusive and exactly one is always present.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Todolist(
    val id: Long,
    val status: RecordingStatus,
    @SerialName("visible_to_clients") val visibleToClients: Boolean,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val title: String,
    @SerialName("inherits_status") val inheritsStatus: Boolean,
    val type: String,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    /**
     * URL of the Bubble Up record for this recording (BC5 addition). Required:
     * `todolists/_todolist.json.jbuilder` renders the shared recording partial
     * with `bubbleupable: true` unconditionally, and every list, show, and group
     * path renders that partial — so the key is present on every projection of
     * this shape.
     */
    @SerialName("bubble_up_url") val bubbleUpUrl: String,
    val parent: TodoParent,
    val bucket: TodoBucket,
    val creator: Person,
    /**
     * Rich text description (HTML). Required and never null: the shared rich-text
     * partial emits the key unconditionally, and `format_api_content` funnels a
     * blank or absent rich text through `call_pipeline`, which returns `""` rather
     * than nil. A list with no description carries `""`, not `null`, and a group
     * carries it too — `todolists/groups/{index,show}.json.jbuilder` render the
     * same partial.
     */
    val description: String,
    /**
     * Downloadable files embedded in `description`. Required and never null:
     * the partial emits `rich_text&.downloadable_attachments.to_a`, so the value
     * is `[]` when there is no description and when there are no attachments.
     */
    @SerialName("description_attachments") val descriptionAttachments: List<RichTextAttachment>,
    val name: String,
    /**
     * Color of the list or group, one of BC3's `Colored` enum values
     * (`white red orange yellow green blue aqua purple gray pink brown`). For a
     * top-level list a hill-chart dot color takes precedence over the recording's
     * own.
     *
     * **Required and nullable.** The key is always present and the value is often
     * `null`. `_todolist.json.jbuilder` calls `json.color` in both branches of its
     * `todolist_group?` conditional, so no projection of this shape omits it;
     * `recordings.color` is a nullable integer column, so the value is JSON `null`
     * whenever it is unset — which, for a group, is the ordinary case.
     *
     * Smithy expresses neither half natively here, so both are layered onto the
     * OpenAPI projection through `jsonAdd` in `spec/smithy-build.json`: the
     * `["string", "null"]` union for the value, the same treatment
     * `SearchResult.content` and `SearchType.key` get, and an append to
     * `Todolist.required` for the presence.
     *
     * The member stays natively optional because `@required` collides with this
     * shape's `@examples` (`GetTodolistOrGroup`): Smithy cannot express a `null`
     * in an example for a `String` shape, so requiring the member would force the
     * group example to advertise a color that uncolored groups do not have —
     * trading a faithful example for a type the projection can state anyway. The
     * sibling shapes that carry the same field (`Wormhole`, `Folder`,
     * `FolderWithProjects`) are natively `@required` because none of them carries
     * examples. Nullability is not the weaker claim about presence: absence and
     * `null` are different wire facts, and BC3 only ever sends the second.
     */
    val color: String?,
    /**
     * In-app (non-API) URL for this recording's comments, alongside the API-host
     * `comments_url`. Required and never null: `_todolist.json.jbuilder` emits
     * `json.comments_app_url` unconditionally, from the
     * `bucket_recording_comments_url` route helper — which returns a String or
     * raises, and has no nil path. Native `@required` is enough here precisely
     * because the value is never null, so it costs the examples a real URL rather
     * than a fiction.
     */
    @SerialName("comments_app_url") val commentsAppUrl: String,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    @SerialName("comments_count") val commentsCount: Int? = null,
    @SerialName("comments_url") val commentsUrl: String? = null,
    val position: Int? = null,
    val completed: Boolean? = null,
    @SerialName("completed_ratio") val completedRatio: String? = null,
    @SerialName("todos_url") val todosUrl: String? = null,
    /**
     * API URL for this list's groups. The to-do-list half of the structural
     * discriminator: emitted only when `parent` is a Todoset, and mutually
     * exclusive with `group_position_url`.
     */
    @SerialName("groups_url") val groupsUrl: String? = null,
    /**
     * API URL for repositioning this group within its parent list. The group half
     * of the structural discriminator: emitted only when `parent` is a Todolist,
     * and mutually exclusive with `groups_url`.
     */
    @SerialName("group_position_url") val groupPositionUrl: String? = null,
    /**
     * The list's description as plain text. Expanded reads only
     * (`GetTodolistOrGroup` with `expanded`), and only when the list has a
     * description.
     */
    @SerialName("plain_text_description") val plainTextDescription: String? = null,
    /**
     * The list's own to-dos that are still open, in position order. Expanded
     * reads only; on a group too.
     */
    @SerialName("remaining_todos") val remainingTodos: List<Todo>? = null,
    /**
     * The list's groups, each expanded (it carries its own `remaining_todos`
     * and `plain_text_description`). Expanded reads of a to-do list only: a
     * group has no groups, since BC3 nests lists one level deep.
     */
    val groups: List<Todolist>? = null,
    /**
     * Up to three of the most recently completed to-dos in the list and its
     * groups, most recent first. Expanded reads of a to-do list only.
     */
    @SerialName("recently_completed_todos") val recentlyCompletedTodos: List<Todo>? = null,
    /**
     * In-app (non-API) URL for this record's to-dos, alongside the API-host
     * `todos_url`.
     */
    @SerialName("app_todos_url") val appTodosUrl: String? = null,
    @SerialName("boosts_count") val boostsCount: Int? = null,
    @SerialName("boosts_url") val boostsUrl: String? = null,
    /**
     * What the current user can do from this recording's menu in Basecamp
     * (BC3 #14599). Emitted only by the endpoints whose view asks for it
     * (`permissions: true`), such as this resource's own read. Absent
     * elsewhere, so absence means "not reported", not "no".
     * These answer for the user only, not for the recording's `status`.
     * A to-do list group also carries these three.
     */
    @SerialName("can_move") val canMove: Boolean? = null,
    /** See `can_move`. */
    @SerialName("can_archive_or_trash") val canArchiveOrTrash: Boolean? = null,
    /** See `can_move`. */
    @SerialName("can_share_publicly") val canSharePublicly: Boolean? = null,
    /**
     * To-dos archived in this list, groups' to-dos included (BC3 #14599).
     * Top-level to-do lists only: a group has neither archive count.
     */
    @SerialName("archived_todos_count") val archivedTodosCount: Int? = null,
    /** Groups archived in this list. Top-level to-do lists only. */
    @SerialName("archived_groups_count") val archivedGroupsCount: Int? = null
) {
    /** [bubbleUpUrl] as a typed [BubbleUpLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bubbleUpLink: BubbleUpLink get() = BubbleUpLink(bubbleUpUrl)

    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
