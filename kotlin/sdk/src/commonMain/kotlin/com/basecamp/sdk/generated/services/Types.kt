package com.basecamp.sdk.generated.services

import com.basecamp.sdk.IdChange
import com.basecamp.sdk.PaginationOptions
import com.basecamp.sdk.generated.models.AdmissionsPolicy
import com.basecamp.sdk.generated.models.DevicePlatform
import com.basecamp.sdk.generated.models.FirstWeekDay
import com.basecamp.sdk.generated.models.GoogleDocumentType
import com.basecamp.sdk.generated.models.ProjectPurpose
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonObject

/*
 * Request body and options classes for generated service methods.
 *
 * @generated from OpenAPI spec — do not edit directly
 */

/** Request body for UpdateAccountName. */
data class UpdateAccountNameBody(
    val name: String
)

/** Request body for CreateDirectUpload. */
data class CreateDirectUploadBody(
    val blob: JsonObject
)

/** Options for ListMyBookmarks. */
data class ListMyBookmarksOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListMyBookmarks: its query parameters, with no item cap. */
data class ListMyBookmarksPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for UpdateBoost. */
data class UpdateBoostBody(
    val content: String
)

/** Options for ListRecordingBoosts. */
data class ListRecordingBoostsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListRecordingBoosts: its query parameters, with no item cap. */
data class ListRecordingBoostsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateRecordingBoost. */
data class CreateRecordingBoostBody(
    val content: String
)

/** Options for ListEventBoosts. */
data class ListEventBoostsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListEventBoosts: its query parameters, with no item cap. */
data class ListEventBoostsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateEventBoost. */
data class CreateEventBoostBody(
    val content: String
)

/** Request body for CreateBubbleUp. */
data class CreateBubbleUpBody(
    /**
     * Timing for the bubble-up. `"now"` bubbles up immediately; a scheduling
     * keyword (`"today"`, `"tomorrow"`, `"weekend"`, `"next_week"`) or an ISO8601
     * date (e.g. `"2026-09-10"`) schedules it to resurface later. bc3 requires a
     * value — omitting `at` errors server-side (`Date.iso8601(nil)`) — so send
     * `"now"` for the immediate case.
     */
    val at: String? = null
)

/** Request body for UpdateCalendar. */
data class UpdateCalendarBody(
    val calendar: JsonObject
)

/** Request body for CreateChatbot. */
data class CreateChatbotBody(
    val serviceName: String,
    val commandUrl: String? = null
)

/** Request body for UpdateChatbot. */
data class UpdateChatbotBody(
    val serviceName: String,
    val commandUrl: String? = null
)

/** Options for ListCampfires. */
data class ListCampfiresOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListCampfires: its query parameters, with no item cap. */
data class ListCampfiresPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for ListCampfireLines. */
data class ListCampfireLinesOptions(
    /** created_at|updated_at */
    val sort: String? = null,
    /** asc|desc */
    val direction: String? = null,
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListCampfireLines: its query parameters, with no item cap. */
data class ListCampfireLinesPageOptions(
    /** created_at|updated_at */
    val sort: String? = null,
    /** asc|desc */
    val direction: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateCampfireLine. */
data class CreateCampfireLineBody(
    /** The message. Required unless `type` is `upload`, which ignores it. */
    val content: String? = null,
    val contentType: String? = null,
    /**
     * The ID of the line this one replies to. It must be a line in the same
     * Campfire (or Ping) that is not trashed or deleted, or the create answers
     * 422 (BC3 #14461).
     */
    val originalId: Long? = null,
    /**
     * The part of the original line being replied to, kept with the reply.
     * Only used with `original_id`.
     */
    val excerpt: String? = null,
    /**
     * A unique string the caller generates for this line, up to 255
     * characters. Repeating a create with the same `uuid` and `content_type`
     * answers 201 with the line the first attempt created, instead of creating
     * another; lines are matched per person within a Campfire for one day.
     * While the first attempt is still running, a repeat can answer 422; send
     * it again. Without a `uuid`, every request creates a line.
     */
    val uuid: String? = null,
    /**
     * What to post, when it isn't text: `upload` for one line of files already
     * uploaded, or `integration_command` for a chatbot's command. Leave it out
     * for text.
     */
    val type: String? = null,
    /**
     * The label of a line of files, such as "2 images". Required with a `type`
     * of `upload`, and only used with it.
     */
    val name: String? = null,
    /**
     * The `attachable_sgid` of each file, from CreateAttachment. Only used with
     * a `type` of `upload`. A file that can't be used is left off; when none
     * can, the create answers 422.
     */
    val sgid: List<String>? = null,
    /**
     * The chatbot's name. Required with a `type` of `integration_command`, and
     * only used with it. `content` is then the message as typed, such as
     * "!deploy beta".
     */
    val serviceName: String? = null,
    /**
     * The words after the chatbot's name, such as "beta" in "!deploy beta".
     * Only used with a `type` of `integration_command`.
     */
    val command: String? = null
)

/** Request body for UpdateCampfireLine. */
data class UpdateCampfireLineBody(
    /** The new line content, interpreted as rich text (HTML) */
    val content: String
)

/** Options for ListCampfireUploads. */
data class ListCampfireUploadsOptions(
    /** created_at|updated_at */
    val sort: String? = null,
    /** asc|desc */
    val direction: String? = null,
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListCampfireUploads: its query parameters, with no item cap. */
data class ListCampfireUploadsPageOptions(
    /** created_at|updated_at */
    val sort: String? = null,
    /** asc|desc */
    val direction: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for CreateCampfireUpload. */
data class CreateCampfireUploadOptions(
    /** A unique string the caller generates for this upload, up to 255 characters, as on CreateCampfireLine: the line carries it back, and repeating the upload with it within a day answers with the line the first attempt created. */
    val uuid: String? = null
) {
}

/** Request body for SetCardColumnColor. */
data class SetCardColumnColorBody(
    /** Valid colors: white, red, orange, yellow, green, blue, aqua, purple, gray, pink, brown */
    val color: String
)

/** Request body for UpdateCardColumn. */
data class UpdateCardColumnBody(
    val title: String? = null,
    val description: String? = null
)

/** Request body for CreateCardColumn. */
data class CreateCardColumnBody(
    val title: String,
    val description: String? = null
)

/** Request body for MoveCardColumn. */
data class MoveCardColumnBody(
    /** The column to move. */
    val sourceId: Long,
    /**
     * The card table the column moves within: the same id as `cardTableId`.
     * Basecamp refuses any other destination, a column included, with 422.
     */
    val targetId: Long,
    /**
     * 1-based slot among the card table's columns, not counting Triage,
     * Not Now or Done. 1 puts the column first; a slot past the last puts it
     * last. Default: 1.
     */
    val position: Int? = null
)

/** Request body for RepositionCardStep. */
data class RepositionCardStepBody(
    val sourceId: Long,
    /**
     * The 1-based position to move it to (1 = top), the same `reposition_to`
     * a to-do uses. bc3's doc said "Zero indexed" until BC3 #12659 corrected
     * it; the server never was.
     */
    val position: Int
)

/** Request body for CreateCardStep. */
data class CreateCardStepBody(
    val title: String,
    val dueOn: String? = null,
    val assigneeIds: List<Long>? = null
)

/** Request body for UpdateCardStep. */
data class UpdateCardStepBody(
    val title: String? = null,
    val dueOn: String? = null,
    val assigneeIds: List<Long>? = null
)

/** Request body for SetCardStepCompletion. */
data class SetCardStepCompletionBody(
    /** Set to "on" to complete the step, "" (empty) to uncomplete */
    val completion: String
)

/** Request body for UpdateCard. */
data class UpdateCardBody(
    val title: String? = null,
    val content: String? = null,
    val dueOn: String? = null,
    val assigneeIds: List<Long>? = null,
    /**
     * Notify people newly assigned through assignee_ids in this same request.
     * Off unless true, and has no effect without assignee_ids: people already
     * assigned are not notified again.
     */
    val notify: Boolean? = null
)

/** Request body for AssignCard. */
data class AssignCardBody(
    /**
     * The id of the person to assign, as a string, or `me` for the current
     * person. Replaces everyone assigned to the card now.
     */
    val assigneeId: String
)

/** Request body for MoveCard. */
data class MoveCardBody(
    /**
     * Any column in the card's project, on this or another card table, or a
     * wormhole id to send the card to another project.
     */
    val columnId: Long,
    /** 1-indexed position within the destination column. Defaults to 1 (top). */
    val position: Int? = null
)

/** Options for ListCards. */
data class ListCardsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListCards: its query parameters, with no item cap. */
data class ListCardsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateCard. */
data class CreateCardBody(
    val title: String,
    val content: String? = null,
    val dueOn: String? = null,
    /**
     * People to assign to the new card. BC3 keeps only the ids it finds among
     * the card table's reachable people and silently drops the rest.
     */
    val assigneeIds: List<Long>? = null,
    /** Notify the people assigned through assignee_ids. Off unless true. */
    val notify: Boolean? = null
)

/** Options for GetQuestionReminders. */
data class GetQuestionRemindersOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetQuestionReminders: its query parameters, with no item cap. */
data class GetQuestionRemindersPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for UpdateAnswer. */
data class UpdateAnswerBody(
    val content: String,
    val groupOn: String? = null
)

/** Options for ListQuestions. */
data class ListQuestionsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListQuestions: its query parameters, with no item cap. */
data class ListQuestionsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateQuestion. */
data class CreateQuestionBody(
    val title: String,
    val schedule: JsonObject,
    val visibleToClients: Boolean? = null
)

/** Request body for UpdateQuestion. */
data class UpdateQuestionBody(
    /** The question text. An update carries a title, a schedule or both. */
    val title: String? = null,
    val schedule: JsonObject? = null
)

/** Options for ListAnswers. */
data class ListAnswersOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListAnswers: its query parameters, with no item cap. */
data class ListAnswersPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateAnswer. */
data class CreateAnswerBody(
    val content: String,
    val groupOn: String? = null
)

/** Options for GetAnswersByPerson. */
data class GetAnswersByPersonOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetAnswersByPerson: its query parameters, with no item cap. */
data class GetAnswersByPersonPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for UpdateQuestionNotificationSettings. */
data class UpdateQuestionNotificationSettingsBody(
    /**
     * Whether the authenticated user is asked this question. Omit to leave it unchanged.
     * Turning it on also subscribes the user unless `subscribed: false` is sent with it.
     */
    val responding: Boolean? = null,
    /** Whether the authenticated user is notified when someone answers. Omit to leave it unchanged. */
    val subscribed: Boolean? = null
)

/** Options for ListClientApprovals. */
data class ListClientApprovalsOptions(
    /** created_at|updated_at */
    val sort: String? = null,
    /** asc|desc */
    val direction: String? = null,
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListClientApprovals: its query parameters, with no item cap. */
data class ListClientApprovalsPageOptions(
    /** created_at|updated_at */
    val sort: String? = null,
    /** asc|desc */
    val direction: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for ListClientCorrespondences. */
data class ListClientCorrespondencesOptions(
    /** created_at|updated_at */
    val sort: String? = null,
    /** asc|desc */
    val direction: String? = null,
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListClientCorrespondences: its query parameters, with no item cap. */
data class ListClientCorrespondencesPageOptions(
    /** created_at|updated_at */
    val sort: String? = null,
    /** asc|desc */
    val direction: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for ListClientReplies. */
data class ListClientRepliesOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListClientReplies: its query parameters, with no item cap. */
data class ListClientRepliesPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for SetClientVisibility. */
data class SetClientVisibilityBody(
    val visibleToClients: Boolean
)

/** Request body for CreateCloudFile. */
data class CreateCloudFileBody(
    val url: String,
    /**
     * Short identifier for the external service — "dropbox", "google_doc",
     * "figma", "other", … Derived from the CloudFile::Service subclass name, so it
     * is always present. `other` accepts any well-formed HTTPS URL.
     */
    val service: String,
    val title: String? = null,
    val description: String? = null,
    val subscriptions: List<Long>? = null,
    /**
     * Whether the cloud file is visible to the project's clients. Applies only
     * when creating directly in the tool's vault — an item created inside a
     * folder inherits the folder's visibility and ignores this. A client caller
     * always creates client-visible records regardless of what is sent.
     */
    val visibleToClients: Boolean? = null
)

/** Request body for UpdateCloudFile. */
data class UpdateCloudFileBody(
    val url: String,
    /**
     * Short identifier for the external service — "dropbox", "google_doc",
     * "figma", "other", … Derived from the CloudFile::Service subclass name, so it
     * is always present. `other` accepts any well-formed HTTPS URL.
     */
    val service: String,
    val title: String? = null,
    val description: String? = null,
    val subscriptions: List<Long>? = null
)

/** Options for ListCloudFiles. */
data class ListCloudFilesOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListCloudFiles: its query parameters, with no item cap. */
data class ListCloudFilesPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for UpdateComment. */
data class UpdateCommentBody(
    val content: String,
    /**
     * The `content_version` of the read this update is based on. When the
     * comment has been edited since, Basecamp answers 409
     * (ContentVersionConflictError) and saves nothing. Send the version you read,
     * never one fetched just to send: a fresh version always matches, and the
     * update then erases the edit it should have stopped at. Omitted, the update
     * goes through unchecked.
     */
    val contentVersion: String? = null
)

/** Options for ListComments. */
data class ListCommentsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListComments: its query parameters, with no item cap. */
data class ListCommentsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateComment. */
data class CreateCommentBody(
    val content: String,
    /**
     * The ID of the comment this one replies to. It must be another comment on
     * the same recording that is not trashed or deleted, or the create answers
     * 404 and posts nothing (BC3 #14768).
     */
    val originalId: Long? = null,
    /**
     * The part of the original comment being replied to, as plain text, kept
     * with the reply and shown instead of the whole original. Basecamp stores it
     * as sent, without checking that the original contains it. Only used with
     * `original_id`.
     */
    val excerpt: String? = null
)

/** Request body for ReplaceDocument. */
data class ReplaceDocumentBody(
    val title: String? = null,
    val content: String? = null,
    /**
     * The `content_version` of the read this update is based on. When the
     * document's title or content has been edited since, Basecamp answers 409
     * (ContentVersionConflictError) and saves nothing. Send the version you read,
     * never one fetched just to send: a fresh version always matches, and the
     * update then erases the edit it should have stopped at. Omitted, the update
     * goes through unchecked.
     */
    val contentVersion: String? = null
)

/** Request body for the partial sibling of ReplaceDocument: only the members set are sent. */
internal data class ReplaceDocumentPartialBody(
    val title: String? = null,
    val content: String? = null,
    /**
     * The `content_version` of the read this update is based on. When the
     * document's title or content has been edited since, Basecamp answers 409
     * (ContentVersionConflictError) and saves nothing. Send the version you read,
     * never one fetched just to send: a fresh version always matches, and the
     * update then erases the edit it should have stopped at. Omitted, the update
     * goes through unchecked.
     */
    val contentVersion: String? = null
)

/** Options for ListDocuments. */
data class ListDocumentsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListDocuments: its query parameters, with no item cap. */
data class ListDocumentsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateDocument. */
data class CreateDocumentBody(
    val title: String,
    val content: String? = null,
    /** active|drafted */
    val status: String? = null,
    val subscriptions: List<Long>? = null,
    val visibleToClients: Boolean? = null
)

/** Request body for CreateDoor. */
data class CreateDoorBody(
    val door: JsonObject,
    /**
     * Whether the project's clients can see the external link. Omitted means
     * false: the link is private to the team. A client caller always creates a
     * client-visible link regardless of what is sent.
     */
    val visibleToClients: Boolean? = null
)

/** Request body for UpdateDoor. */
data class UpdateDoorBody(
    val door: JsonObject? = null,
    /**
     * Whether the project's clients can see the external link. Omitted keeps
     * the current visibility.
     */
    val visibleToClients: Boolean? = null
)

/** Options for ListMyDrafts. */
data class ListMyDraftsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListMyDrafts: its query parameters, with no item cap. */
data class ListMyDraftsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateEmbed. */
data class CreateEmbedBody(
    /** The URL of the content to embed. */
    val url: String
)

/** Request body for CreateLinkPreview. */
data class CreateLinkPreviewBody(
    /** The address of the page. */
    val url: String
)

/** Options for PollEvents. */
data class PollEventsOptions(
    /** Entry point: a decimal event id (start after it; `0` replays served history back to the epoch), or the literal `now` (skip history). Mutually exclusive with `position` in practice; omit both to enter at the present. */
    val since: String? = null,
    /** Resume token from a previous page's `position`. Opaque and signed; never constructed or parsed client-side. */
    val position: String? = null,
    /** Comma-separated event types from the catalog (e.g. `message.created,comment.created`). */
    val types: String? = null,
    /** Comma-separated bucket (project) ids, at most 100. */
    val buckets: String? = null,
    /** Comma-separated creator person ids, at most 100. */
    val creators: String? = null,
    /** Comma-separated effective-performer ids (the agent on a delegated action, else the creator), at most 100. The literal `self` means the request's own effective actor and is resolved server-side before filtering. */
    val performers: String? = null,
    /** Comma-separated effective-performer ids to exclude, at most 100; `self` as on `performers`. `exclude_performers=self` is the loop guard for an agent that acts on what it hears. */
    val excludePerformers: String? = null,
    /** Comma-separated actor kinds: `agent`, `person`, or both. A filter, not a default — agent activity is real account activity. */
    val actorTypes: String? = null
) {
}

/** Options for PollInbox. */
data class PollInboxOptions(
    /** Entry point: `0` (earliest retained), `now` (present), or a decimal item id to start after. */
    val since: String? = null,
    /** Resume token from a previous inbox page's `position`. */
    val position: String? = null,
    /** Comma-separated addressing reasons: `mentioned`, `assigned`, `subscribed`, `watched`, `pinged`, `boosted`. */
    val reasons: String? = null,
    /** Comma-separated event types, as a narrowing filter. */
    val types: String? = null,
    /** Comma-separated bucket ids, as a narrowing filter (at most 100). */
    val buckets: String? = null
) {
}

/** Options for ListEvents. */
data class ListEventsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListEvents: its query parameters, with no item cap. */
data class ListEventsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetEverythingCompletedCards. */
data class GetEverythingCompletedCardsOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetEverythingCompletedCards: its query parameters, with no item cap. */
data class GetEverythingCompletedCardsPageOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetEverythingNoDueDateCards. */
data class GetEverythingNoDueDateCardsOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetEverythingNoDueDateCards: its query parameters, with no item cap. */
data class GetEverythingNoDueDateCardsPageOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetEverythingNotNowCards. */
data class GetEverythingNotNowCardsOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetEverythingNotNowCards: its query parameters, with no item cap. */
data class GetEverythingNotNowCardsPageOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetEverythingOpenCards. */
data class GetEverythingOpenCardsOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetEverythingOpenCards: its query parameters, with no item cap. */
data class GetEverythingOpenCardsPageOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetEverythingOverdueCards. */
data class GetEverythingOverdueCardsOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null
) {
}

/** Options for GetEverythingUnassignedCards. */
data class GetEverythingUnassignedCardsOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetEverythingUnassignedCards: its query parameters, with no item cap. */
data class GetEverythingUnassignedCardsPageOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetEverythingCheckins. */
data class GetEverythingCheckinsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetEverythingCheckins: its query parameters, with no item cap. */
data class GetEverythingCheckinsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetEverythingComments. */
data class GetEverythingCommentsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetEverythingComments: its query parameters, with no item cap. */
data class GetEverythingCommentsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetEverythingFiles. */
data class GetEverythingFilesOptions(
    /** Filter by file kind: all (default), images, pdfs, documents, or videos. */
    val kind: String? = null,
    /** Restrict to files created by the given people (repeatable). */
    val peopleIds: List<Long>? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetEverythingFiles: its query parameters, with no item cap. */
data class GetEverythingFilesPageOptions(
    /** Filter by file kind: all (default), images, pdfs, documents, or videos. */
    val kind: String? = null,
    /** Restrict to files created by the given people (repeatable). */
    val peopleIds: List<Long>? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetEverythingForwards. */
data class GetEverythingForwardsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetEverythingForwards: its query parameters, with no item cap. */
data class GetEverythingForwardsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetEverythingMessages. */
data class GetEverythingMessagesOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetEverythingMessages: its query parameters, with no item cap. */
data class GetEverythingMessagesPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetEverythingCompletedTodos. */
data class GetEverythingCompletedTodosOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetEverythingCompletedTodos: its query parameters, with no item cap. */
data class GetEverythingCompletedTodosPageOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetEverythingNoDueDateTodos. */
data class GetEverythingNoDueDateTodosOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetEverythingNoDueDateTodos: its query parameters, with no item cap. */
data class GetEverythingNoDueDateTodosPageOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetEverythingOpenTodos. */
data class GetEverythingOpenTodosOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetEverythingOpenTodos: its query parameters, with no item cap. */
data class GetEverythingOpenTodosPageOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetEverythingOverdueTodos. */
data class GetEverythingOverdueTodosOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null
) {
}

/** Options for GetEverythingUnassignedTodos. */
data class GetEverythingUnassignedTodosOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetEverythingUnassignedTodos: its query parameters, with no item cap. */
data class GetEverythingUnassignedTodosPageOptions(
    /** Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered. */
    val assigneeIds: List<Long>? = null,
    /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
    val due: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateFolder. */
data class CreateFolderBody(
    /** The folder's name. Defaults to `New folder` when blank, null, or omitted. */
    val name: String? = null,
    /**
     * IDs of the projects to file into the folder — the same ids the folder
     * reports back as `bucket_ids` and expands as `projects`. This does not
     * round-trip under its own name. Omit it, or send null or an empty array,
     * for an empty folder.
     */
    val projectIds: List<Long>? = null
)

/** Request body for UpdateFolder. */
data class UpdateFolderBody(
    /**
     * The folder's new name. Blank is rejected with 422 — unlike create, update
     * does not fall back to a default name.
     */
    val name: String
)

/** Options for ListForwardReplies. */
data class ListForwardRepliesOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListForwardReplies: its query parameters, with no item cap. */
data class ListForwardRepliesPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for ListForwards. */
data class ListForwardsOptions(
    /** created_at|updated_at */
    val sort: String? = null,
    /** asc|desc */
    val direction: String? = null,
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListForwards: its query parameters, with no item cap. */
data class ListForwardsPageOptions(
    /** created_at|updated_at */
    val sort: String? = null,
    /** asc|desc */
    val direction: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for UpdateGaugeNeedle. */
data class UpdateGaugeNeedleBody(
    val gaugeNeedle: JsonObject
)

/** Request body for ToggleGauge. */
data class ToggleGaugeBody(
    val gauge: JsonObject
)

/** Options for ListGaugeNeedles. */
data class ListGaugeNeedlesOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListGaugeNeedles: its query parameters, with no item cap. */
data class ListGaugeNeedlesPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateGaugeNeedle. */
data class CreateGaugeNeedleBody(
    val gaugeNeedle: JsonObject,
    /**
     * Who to notify: "everyone", "default" (the project's existing
     * subscribers), or "custom" (the people in `subscriptions`). Omit for
     * nobody: bc3 defaults `notify` to "custom", which with no `subscriptions`
     * notifies no one, and any unrecognized value (`Subscribers#find_subscribers`
     * accepts exactly these three) falls through to nobody as well.
     */
    val notify: String? = null,
    /** Array of people IDs to notify (only used when notify is "custom") */
    val subscriptions: List<Long>? = null
)

/** Options for ListGauges. */
data class ListGaugesOptions(
    /** Comma-separated list of project IDs. When provided, results are returned in the order specified instead of by risk level. */
    val bucketIds: String? = null,
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListGauges: its query parameters, with no item cap. */
data class ListGaugesPageOptions(
    /** Comma-separated list of project IDs. When provided, results are returned in the order specified instead of by risk level. */
    val bucketIds: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateGoogleDocument. */
data class CreateGoogleDocumentBody(
    val url: String,
    val documentType: GoogleDocumentType,
    val title: String? = null,
    val description: String? = null,
    /** active|drafted — defaults to drafted */
    val status: String? = null,
    val subscriptions: List<Long>? = null,
    /**
     * Whether the document is visible to the project's clients. Applies only
     * when creating directly in the tool's vault — an item created inside a
     * folder inherits the folder's visibility and ignores this. A client caller
     * always creates client-visible records regardless of what is sent.
     */
    val visibleToClients: Boolean? = null
)

/** Request body for UpdateGoogleDocument. */
data class UpdateGoogleDocumentBody(
    val url: String,
    val documentType: GoogleDocumentType,
    val title: String? = null,
    val description: String? = null,
    /** active|drafted */
    val status: String? = null,
    val subscriptions: List<Long>? = null
)

/** Options for ListGoogleDocuments. */
data class ListGoogleDocumentsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListGoogleDocuments: its query parameters, with no item cap. */
data class ListGoogleDocumentsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for UpdateHillChartSettings. */
data class UpdateHillChartSettingsBody(
    val tracked: List<Long>? = null,
    val untracked: List<Long>? = null
)

/** Options for ListHillChartVersions. */
data class ListHillChartVersionsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListHillChartVersions: its query parameters, with no item cap. */
data class ListHillChartVersionsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateHillChartVersion. */
data class CreateHillChartVersionBody(
    /** A note about the update, as rich text (HTML). */
    val description: String? = null,
    /**
     * Todolists to move, each with its ID and new position. Todolists left
     * out keep their current position.
     */
    val dots: List<JsonObject>? = null,
    /**
     * People to notify of the update and subscribe to it. If absent, nobody
     * else is notified.
     */
    val subscriptions: List<Long>? = null
)

/** Request body for CreateDevice. */
data class CreateDeviceBody(
    /** The device's name as the person would recognize it ("Annie's iPhone"). */
    val name: String,
    /** The push token APNs or FCM issued for this install. */
    val token: String,
    /** Which push service `token` belongs to. */
    val platform: DevicePlatform,
    /** A stable identifier the app keeps for this install; the upsert key. */
    val uuid: String
) {
    /** Renders every redacted member as [REDACTED] (SPEC.md §9). */
    override fun toString(): String =
        "CreateDeviceBody(name=${name}, token=${if (token.isEmpty()) token else "[REDACTED]"}, platform=${platform}, uuid=${uuid})"
}

/** Request body for UpdateDevice. */
data class UpdateDeviceBody(
    /** The device's name as the person would recognize it. */
    val name: String? = null,
    /** The push token APNs or FCM issued for this install. */
    val token: String? = null,
    /** Which push service `token` belongs to. */
    val platform: DevicePlatform? = null,
    /** The install's stable identifier, the key CreateDevice upserts on. */
    val uuid: String? = null
) {
    /** Renders every redacted member as [REDACTED] (SPEC.md §9). */
    override fun toString(): String =
        "UpdateDeviceBody(name=${name}, token=${if (token.isNullOrEmpty()) token else "[REDACTED]"}, platform=${platform}, uuid=${uuid})"
}

/** Request body for CreateReply. */
data class CreateReplyBody(
    /** The reply's text: the new comment's content, or the new chat line's. */
    val content: String
)

/** Options for GetNavigationPings. */
data class GetNavigationPingsOptions(
    /** How many recent Pings to return, 1 to 100. BC3 uses 10 when absent or out of range. */
    val limit: Long? = null
) {
}

/** Request body for CreateLineupMarker. */
data class CreateLineupMarkerBody(
    val name: String,
    val date: String
)

/** Request body for UpdateLineupMarker. */
data class UpdateLineupMarkerBody(
    val name: String? = null,
    val date: String? = null
)

/** Request body for CreateMessageType. */
data class CreateMessageTypeBody(
    val name: String,
    val icon: String
)

/** Request body for UpdateMessageType. */
data class UpdateMessageTypeBody(
    val name: String? = null,
    val icon: String? = null
)

/** Options for ListMessages. */
data class ListMessagesOptions(
    /** created_at|updated_at */
    val sort: String? = null,
    /** asc|desc */
    val direction: String? = null,
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListMessages: its query parameters, with no item cap. */
data class ListMessagesPageOptions(
    /** created_at|updated_at */
    val sort: String? = null,
    /** asc|desc */
    val direction: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateMessage. */
data class CreateMessageBody(
    val subject: String,
    val content: String? = null,
    /** active|drafted */
    val status: String? = null,
    val categoryId: Long? = null,
    val subscriptions: List<Long>? = null,
    val visibleToClients: Boolean? = null
)

/** Request body for UpdateMessage. */
data class UpdateMessageBody(
    val subject: String? = null,
    val content: String? = null,
    /** active|drafted */
    val status: String? = null,
    /** Unset leaves it unchanged, [IdChange.To] sets it, and [IdChange.Clear] removes it. */
    val categoryId: IdChange? = null,
    /**
     * The `content_version` of the read this update is based on. When the
     * message's subject or content has been edited since, Basecamp answers 409
     * (ContentVersionConflictError) and saves nothing. Send the version you read,
     * never one fetched just to send: a fresh version always matches, and the
     * update then erases the edit it should have stopped at. Omitted, the update
     * goes through unchecked.
     */
    val contentVersion: String? = null
) {
    /** Takes [categoryId] as a plain id: an id sets it, and null leaves it unchanged. */
    constructor(
        subject: String? = null,
        content: String? = null,
        status: String? = null,
        categoryId: Long?,
        contentVersion: String? = null
    ) : this(subject, content, status, categoryId?.let { IdChange.To(it) }, contentVersion)
}

/** Options for ListMyCompletedAssignings. */
data class ListMyCompletedAssigningsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListMyCompletedAssignings: its query parameters, with no item cap. */
data class ListMyCompletedAssigningsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetMyDueAssignments. */
data class GetMyDueAssignmentsOptions(
    /** Filter by due date range: overdue, due_today, due_tomorrow, due_later_this_week, due_next_week, due_later */
    val scope: String? = null
) {
}

/** Request body for PrioritizeAssignment. */
data class PrioritizeAssignmentBody(
    /** The recording id to prioritize. */
    val id: Long
)

/** Request body for ReorderUpNext. */
data class ReorderUpNextBody(
    /** The recording id to move, chosen the same way as when prioritizing. */
    val sourceId: Long,
    /** The 1-based position to move it to. */
    val position: Int
)

/** Request body for UpdateMyNote. */
data class UpdateMyNoteBody(
    val note: JsonObject
)

/** Request body for UpdateMyNotificationSettings. */
data class UpdateMyNotificationSettingsBody(
    /** Whether Pings sort above other notifications. */
    val sortPingsFirst: Boolean
)

/** Request body for SnoozeMyNotifications. */
data class SnoozeMyNotificationsBody(
    /** How long to snooze for, in seconds. */
    val duration: Int
)

/** Options for GetMyNotifications. */
data class GetMyNotificationsOptions(
    /** Page number for paginating through read items. Defaults to 1. This operation is not auto-paginated in any SDK, so a page is returned as asked for and later pages are not followed. */
    val page: Long? = null,
    /** Set to true to cap `bubble_ups` at 2 current bubble-ups and omit the `scheduled_bubble_ups` key entirely. Defaults to false. Use the dedicated bubble-ups endpoint (GetBubbleUps) to page through all current and scheduled bubble-ups. */
    val limitBubbleUps: Boolean? = null
) {
}

/** Options for GetBubbleUps. */
data class GetBubbleUpsOptions(
    /** Page number. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetBubbleUps: its query parameters, with no item cap. */
data class GetBubbleUpsPageOptions(
    /** Page number. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for MarkAsRead. */
data class MarkAsReadBody(
    /**
     * Array of readable_sgid values identifying the items to mark as read.
     * At most 500 per request.
     */
    val readables: List<String>
)

/** Options for ListProjectAutocompletables. */
data class ListProjectAutocompletablesOptions(
    /** `users` for everyone, clients included, or `team_users` to leave out clients. Omitted or unrecognized, `users`. */
    val peopleScope: String? = null,
    /** Follow the people with the account's groups that have someone among them. */
    val includeGroups: Boolean? = null,
    /** Leave out agents. */
    val excludeAgents: Boolean? = null,
    /** Picking people to mention: a project template, where mentions aren't allowed, answers an empty list. */
    val mentionable: Boolean? = null
) {
}

/** Request body for UpdateMyPreferences. */
data class UpdateMyPreferencesBody(
    val person: JsonObject
)

/** Request body for UpdateMyProfile. */
data class UpdateMyProfileBody(
    val name: String? = null,
    /**
     * The person's login address. A Basecamp API token (`bc_at_…`) can't change
     * it: a different address is refused with 403 and nothing is saved. Change it
     * in Basecamp on the web.
     */
    val emailAddress: String? = null,
    val title: String? = null,
    val bio: String? = null,
    val location: String? = null,
    val timeZoneName: String? = null,
    val firstWeekDay: FirstWeekDay? = null,
    val timeFormat: String? = null
)

/** Options for ListPeople. */
data class ListPeopleOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListPeople: its query parameters, with no item cap. */
data class ListPeoplePageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for EnableOutOfOffice. */
data class EnableOutOfOfficeBody(
    val outOfOffice: JsonObject
)

/** Options for ListProjectPeople. */
data class ListProjectPeopleOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListProjectPeople: its query parameters, with no item cap. */
data class ListProjectPeoplePageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for UpdateProjectClientAccess. */
data class UpdateProjectClientAccessBody(
    /** Existing client people IDs to add to the project. */
    val grant: List<Long>? = null,
    /** Client people IDs to remove from the project. */
    val revoke: List<Long>? = null,
    /** New clients to invite by email. */
    val create: List<JsonObject>? = null
)

/** Request body for UpdateProjectAccess. */
data class UpdateProjectAccessBody(
    val grant: List<Long>? = null,
    val revoke: List<Long>? = null,
    val create: List<JsonObject>? = null
)

/** Options for ListPingAutocompletables. */
data class ListPingAutocompletablesOptions(
    /** Leave out existing Pings; groups of the offered people stay. False or omitted includes them. */
    val peopleOnly: Boolean? = null,
    /** Offer existing group Pings as `circle` entries and add `rank` to every entry. */
    val includeCircleEntries: Boolean? = null,
    /** With include_circle_entries, also offer group Pings nobody has named. */
    val includeUnnamedCircles: Boolean? = null
) {
}

/** Request body for CreatePing. */
data class CreatePingBody(
    /**
     * Person ids of the people to ping. People the caller cannot reach are
     * dropped.
     */
    val userIds: List<Long>,
    /** Create a new group even when a Ping with exactly these people exists. */
    val newGroup: Boolean? = null
)

/** Options for ListProjects. */
data class ListProjectsOptions(
    /** active|archived|trashed */
    val status: String? = null,
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListProjects: its query parameters, with no item cap. */
data class ListProjectsPageOptions(
    /** active|archived|trashed */
    val status: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateProject. */
data class CreateProjectBody(
    val name: String,
    val description: String? = null,
    /**
     * The project's color, used for it on calendars: white, red, orange,
     * yellow, green, blue, aqua, purple, gray, pink or brown. Omitted, Basecamp
     * derives one from the project's name. Basecamp answers a value outside the enum
     * with a server error, not a validation error.
     */
    val color: String? = null,
    /**
     * What kind of project it is: `topic` (a regular project, the default),
     * `team`, or `company_hq` (the account's Company HQ, at most one per
     * account; a second answers 422). BC3's enum also has `guide`, which marks
     * a project as a sample nobody can edit afterwards, so it isn't offered.
     */
    val purpose: ProjectPurpose? = null,
    val admissions: AdmissionsPolicy? = null,
    /**
     * Turn on the project's timesheet. Basecamp ignores this when the caller
     * can't use timesheets (the account lacks them, or the caller is a client).
     */
    val timesheetEnabled: Boolean? = null,
    /**
     * How a wallpaper uploaded later is laid out. UpdateProjectWallpaper
     * uploads one.
     */
    val wallpaperMode: String? = null
)

/** Options for ListProjectsDirectory. */
data class ListProjectsDirectoryOptions(
    /** Only projects whose name contains this fragment. */
    val nameFilter: String? = null,
    /** Include archived and trashed projects alongside active ones. Ignored when `view` is `inactive`. */
    val showArchivedAndTrashed: Boolean? = null,
    /** `inactive` lists only archived and trashed projects, whatever `show_archived_and_trashed` says. Omit it for the default listing. */
    val view: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListProjectsDirectory: its query parameters, with no item cap. */
data class ListProjectsDirectoryPageOptions(
    /** Only projects whose name contains this fragment. */
    val nameFilter: String? = null,
    /** Include archived and trashed projects alongside active ones. Ignored when `view` is `inactive`. */
    val showArchivedAndTrashed: Boolean? = null,
    /** `inactive` lists only archived and trashed projects, whatever `show_archived_and_trashed` says. Omit it for the default listing. */
    val view: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for UpdateProject. */
data class UpdateProjectBody(
    val name: String,
    val description: String? = null,
    val admissions: AdmissionsPolicy? = null,
    val scheduleAttributes: JsonObject? = null,
    /**
     * How the project's wallpaper is laid out. Changes only the layout of a
     * wallpaper already attached; UpdateProjectWallpaper uploads one.
     */
    val wallpaperMode: String? = null,
    /**
     * The project's color, used for it on calendars: white, red, orange,
     * yellow, green, blue, aqua, purple, gray, pink or brown. An empty string clears
     * it, and Basecamp derives one from the project's name again. A value
     * outside the enum answers a server error, not a validation error. The
     * `color` a project read returns is something else: the caller's own color
     * for the project on their home screen, null unless they set one.
     */
    val color: String? = null,
    /**
     * What kind of project it is: `topic` (a regular project), `team`, or
     * `company_hq` (the account's Company HQ). Changing a `topic` to anything
     * else deletes the project's start and end dates. An account has at most
     * one `company_hq`; asking for a second answers 422. BC3's enum also has
     * `guide`, which marks a project as a sample nobody can edit afterwards,
     * so it isn't offered.
     */
    val purpose: ProjectPurpose? = null,
    /**
     * Turn the project's timesheet on or off. Basecamp ignores this when the
     * caller can't use timesheets (the account lacks them, or the caller is a
     * client).
     */
    val timesheetEnabled: Boolean? = null
)

/** Options for UpdateProjectWallpaper. */
data class UpdateProjectWallpaperOptions(
    /** How the wallpaper is laid out. Omitted, the project's current mode is kept. */
    val mode: String? = null
) {
}

/** Options for ListRecordings. */
data class ListRecordingsOptions(
    val bucket: String? = null,
    /** active|archived|trashed */
    val status: String? = null,
    /** created_at|updated_at */
    val sort: String? = null,
    /** asc|desc */
    val direction: String? = null,
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListRecordings: its query parameters, with no item cap. */
data class ListRecordingsPageOptions(
    val bucket: String? = null,
    /** active|archived|trashed */
    val status: String? = null,
    /** created_at|updated_at */
    val sort: String? = null,
    /** asc|desc */
    val direction: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CopyRecording. */
data class CopyRecordingBody(
    /**
     * The container to copy into, chosen as for MoveRecording's
     * filing_destination_id: a container of the kind the recording sits in now,
     * such as a to-do list, in this project or another, for a to-do. For a dock
     * tool, the destination project's dock. Give this or destination_project_id.
     */
    val filingDestinationId: Long? = null,
    /**
     * The project to copy a dock tool to. Applies to tools only, and wins over
     * filing_destination_id when a request for a tool gives both.
     */
    val destinationProjectId: Long? = null,
    /** When copying into a vault, a folder inside it to put the copy in. */
    val parentId: Long? = null,
    /** Copy the recording's comments too. Defaults to false. */
    val includeComments: Boolean? = null
)

/** Request body for MoveRecordingToVault. */
data class MoveRecordingToVaultBody(
    /**
     * The destination vault. The recording's current vault keeps it where it is
     * and changes only its position.
     */
    val parentId: Long,
    /**
     * 1-indexed position within the destination vault. Defaults to 1 (first); a
     * position past the end places it last.
     */
    val position: Int? = null
)

/** Request body for MoveRecording. */
data class MoveRecordingBody(
    /**
     * The container to move into, of the kind the recording sits in now: a card
     * table for a card, a message board for a message, a vault for a document,
     * upload, cloud file, Google document or folder, a schedule for a schedule
     * entry, a questionnaire for a check-in question, a question, in this project
     * or another, for a check-in answer, an inbox for an email forward, a to-do
     * set for a to-do list, and a to-do list, in this project or another, for a
     * to-do or to-do list group. For a dock tool, the
     * destination project's dock. Give this or destination_project_id.
     */
    val filingDestinationId: Long? = null,
    /**
     * The project to move a dock tool to. Applies to tools only, and wins over
     * filing_destination_id when a request for a tool gives both.
     */
    val destinationProjectId: Long? = null,
    /** When moving into a vault, a folder inside it to put the recording in. */
    val parentId: Long? = null
)

/** Options for GetMyUpcomingSchedule. */
data class GetMyUpcomingScheduleOptions(
    /** IANA zone name (`America/Los_Angeles`) whose midnights bound the window for timed entries and occurrences; UTC when absent or empty, 400 when unknown. */
    val timeZone: String? = null
) {
}

/** Options for GetProgressReport. */
data class GetProgressReportOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null,
    /** The day to read (YYYY-MM-DD), from midnight to midnight UTC. Defaults to today; `page` pages within the day. To read several days, send `since` instead. The server reads an unparseable date as today. */
    val date: String? = null,
    /** Only events in these projects. When omitted, events from every project the caller can access. Projects the caller can't access are left out, so if they can't access any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it. */
    val projectIds: List<Long>? = null,
    /** Only events created by these people. When omitted, events by everyone. People the caller can't see are left out, so if they can't see any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it. */
    val peopleIds: List<Long>? = null,
    /** The mode of the web's activity page: everything|people|projects|starred_projects. It doesn't change which events come back: `starred_projects` doesn't limit the feed to starred projects, so send their IDs in `project_ids[]` instead. The server reads an unrecognised value as `everything`. */
    val filter: String? = null,
    /** The first day of a range to read instead of a single `date` (YYYY-MM-DD). Both ends are included in full, from midnight to midnight UTC, and `page` pages across the whole range, newest events first. The range can span up to three months; to go further back, read one range at a time. The server answers 400 when `since` or `until` isn't a real date, when `since` is after `until`, when they're more than three months apart, or when either is sent with `date`. */
    val since: String? = null,
    /** The last day of the range that `since` starts (YYYY-MM-DD). Defaults to today; the server answers 400 when it's sent without `since`. New events go at the top of the feed, so while you page through a range that includes today, an event can move to the next page and show up twice: skip IDs you've already seen, or end the range yesterday. */
    val until: String? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetProgressReport: its query parameters, with no item cap. */
data class GetProgressReportPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    /** The day to read (YYYY-MM-DD), from midnight to midnight UTC. Defaults to today; `page` pages within the day. To read several days, send `since` instead. The server reads an unparseable date as today. */
    val date: String? = null,
    /** Only events in these projects. When omitted, events from every project the caller can access. Projects the caller can't access are left out, so if they can't access any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it. */
    val projectIds: List<Long>? = null,
    /** Only events created by these people. When omitted, events by everyone. People the caller can't see are left out, so if they can't see any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it. */
    val peopleIds: List<Long>? = null,
    /** The mode of the web's activity page: everything|people|projects|starred_projects. It doesn't change which events come back: `starred_projects` doesn't limit the feed to starred projects, so send their IDs in `project_ids[]` instead. The server reads an unrecognised value as `everything`. */
    val filter: String? = null,
    /** The first day of a range to read instead of a single `date` (YYYY-MM-DD). Both ends are included in full, from midnight to midnight UTC, and `page` pages across the whole range, newest events first. The range can span up to three months; to go further back, read one range at a time. The server answers 400 when `since` or `until` isn't a real date, when `since` is after `until`, when they're more than three months apart, or when either is sent with `date`. */
    val since: String? = null,
    /** The last day of the range that `since` starts (YYYY-MM-DD). Defaults to today; the server answers 400 when it's sent without `since`. New events go at the top of the feed, so while you page through a range that includes today, an event can move to the next page and show up twice: skip IDs you've already seen, or end the range yesterday. */
    val until: String? = null
) {
}

/** Options for GetUpcomingSchedule. */
data class GetUpcomingScheduleOptions(
    /** IANA zone name (`America/Los_Angeles`) whose midnights bound the window for timed entries and occurrences; UTC when absent or empty, 400 when unknown. */
    val timeZone: String? = null
) {
}

/** Options for GetAssignedTodos. */
data class GetAssignedTodosOptions(
    /** Group by "bucket" or "date" */
    val groupBy: String? = null
) {
}

/** Options for GetOverdueTodos. */
data class GetOverdueTodosOptions(
    /** Page number for paginating through results. Defaults to 1. This operation is not auto-paginated in any SDK, so a page is returned as asked for and later pages are not followed. */
    val page: Long? = null
) {
}

/** Options for GetPersonProgress. */
data class GetPersonProgressOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetPersonProgress: its query parameters, with no item cap. */
data class GetPersonProgressPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for ReplaceScheduleEntry. */
data class ReplaceScheduleEntryBody(
    val summary: String? = null,
    /**
     * The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
     * full timestamp otherwise. Same rule as CreateScheduleEntry: send it
     * verbatim, never parsed and re-rendered.
     */
    val startsAt: String,
    /** The entry's end. See starts_at for the date-vs-timestamp rule. */
    val endsAt: String,
    val description: String? = null,
    /**
     * Replaces the entry's participants.
     *
     * Omitting this member preserves the current participants; sending an empty
     * array clears them. That guarantee is BC3-side and recent: until
     * basecamp/bc3#12425, `Schedules::EntriesController#update` called
     * `replace_participants` unconditionally, so any update omitting the key —
     * including the shape in BC3's own "Update a schedule entry" doc example —
     * silently removed every participant and notified each one. The controller
     * now guards on the request actually addressing participants.
     */
    val participantIds: List<Long>? = null,
    /**
     * Whether the entry occupies whole days rather than a time range.
     *
     * Omitting it keeps it. `schedule_entries.all_day` is NOT NULL with a
     * `false` default, and the SDK's replace sends an unset one as false, which
     * turns an all-day entry into a midnight-to-midnight timed one.
     *
     * Sending an explicit null is worse than omitting it: the column rejects
     * NULL, so BC3 raises rather than falling back to the default. The same is
     * true of highlighted.
     */
    val allDay: Boolean? = null,
    val notify: Boolean? = null,
    /**
     * The entry's join link — a video-call URL or similar, up to 2500
     * characters, validated as a URL when present.
     *
     * Omitting this member preserves the current join link; sending an empty
     * string clears it. Read it back as `join_url`, never as `url`: the entry's
     * `url` is its own Basecamp API URL, written by a partial that renders
     * before this one, so BC3 emits the join link under a non-colliding key.
     * Echoing the response's `url` into this member would write the API URL into
     * the join link.
     */
    val url: String? = null,
    /**
     * Whether the entry is highlighted on the schedule.
     *
     * Omitting this member preserves the current highlight; sending false
     * removes it. Preserved on omission because until basecamp/bc3#12502 the
     * field was writable but never returned, so no caller could resend it.
     */
    val highlighted: Boolean? = null
)

/** Request body for the partial sibling of ReplaceScheduleEntry: only the members set are sent. */
internal data class ReplaceScheduleEntryPartialBody(
    val summary: String? = null,
    /**
     * The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
     * full timestamp otherwise. Same rule as CreateScheduleEntry: send it
     * verbatim, never parsed and re-rendered.
     */
    val startsAt: String? = null,
    /** The entry's end. See starts_at for the date-vs-timestamp rule. */
    val endsAt: String? = null,
    val description: String? = null,
    /**
     * Replaces the entry's participants.
     *
     * Omitting this member preserves the current participants; sending an empty
     * array clears them. That guarantee is BC3-side and recent: until
     * basecamp/bc3#12425, `Schedules::EntriesController#update` called
     * `replace_participants` unconditionally, so any update omitting the key —
     * including the shape in BC3's own "Update a schedule entry" doc example —
     * silently removed every participant and notified each one. The controller
     * now guards on the request actually addressing participants.
     */
    val participantIds: List<Long>? = null,
    /**
     * Whether the entry occupies whole days rather than a time range.
     *
     * Omitting it keeps it. `schedule_entries.all_day` is NOT NULL with a
     * `false` default, and the SDK's replace sends an unset one as false, which
     * turns an all-day entry into a midnight-to-midnight timed one.
     *
     * Sending an explicit null is worse than omitting it: the column rejects
     * NULL, so BC3 raises rather than falling back to the default. The same is
     * true of highlighted.
     */
    val allDay: Boolean? = null,
    val notify: Boolean? = null,
    /**
     * The entry's join link — a video-call URL or similar, up to 2500
     * characters, validated as a URL when present.
     *
     * Omitting this member preserves the current join link; sending an empty
     * string clears it. Read it back as `join_url`, never as `url`: the entry's
     * `url` is its own Basecamp API URL, written by a partial that renders
     * before this one, so BC3 emits the join link under a non-colliding key.
     * Echoing the response's `url` into this member would write the API URL into
     * the join link.
     */
    val url: String? = null,
    /**
     * Whether the entry is highlighted on the schedule.
     *
     * Omitting this member preserves the current highlight; sending false
     * removes it. Preserved on omission because until basecamp/bc3#12502 the
     * field was writable but never returned, so no caller could resend it.
     */
    val highlighted: Boolean? = null
)

/** Request body for ReplaceScheduleEntryOccurrence. */
data class ReplaceScheduleEntryOccurrenceBody(
    /** Left out, it is cleared, and the entry reads back as "Untitled". */
    val summary: String? = null,
    /**
     * The occurrence's new start, as a bare date for an all-day entry or a full
     * timestamp otherwise. Same rule as CreateScheduleEntry: send it verbatim.
     */
    val startsAt: String,
    /** The occurrence's new end. See starts_at for the date-vs-timestamp rule. */
    val endsAt: String,
    /** Left out, it is cleared. */
    val description: String? = null,
    /**
     * The people taking part. Left out, everyone is removed. They are subscribed
     * to what the change applies to; with apply_edits_to_future they become its
     * only subscribers.
     */
    val participantIds: List<Long>? = null,
    /**
     * Whether it occupies whole days rather than a time range. Left out, it is
     * false.
     */
    val allDay: Boolean? = null,
    /**
     * The join link, read back as `join_url`, never as `url`. Left out, it is
     * cleared.
     */
    val url: String? = null,
    /** Whether it is highlighted on the schedule. Left out, it is false. */
    val highlighted: Boolean? = null,
    /**
     * Apply the change to every later occurrence too. Defaults to this one alone.
     * Send recurrence_schedule with it, or the series stops recurring here.
     */
    val applyEditsToFuture: Boolean? = null,
    val recurrenceSchedule: JsonObject? = null,
    /**
     * The date the recurrence ends, as `YYYY-MM-DD`. Used only with
     * recurrence_schedule. Left out, the series recurs indefinitely, also when
     * it had an end date before.
     */
    val recursUntil: String? = null
)

/** Request body for UpdateScheduleSettings. */
data class UpdateScheduleSettingsBody(
    val includeDueAssignments: Boolean
)

/** Options for ListScheduleEntries. */
data class ListScheduleEntriesOptions(
    /** active|archived|trashed */
    val status: String? = null,
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListScheduleEntries: its query parameters, with no item cap. */
data class ListScheduleEntriesPageOptions(
    /** active|archived|trashed */
    val status: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateScheduleEntry. */
data class CreateScheduleEntryBody(
    val summary: String,
    /**
     * The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
     * full timestamp ("2026-06-01T09:00:00Z") otherwise — the same two forms the
     * response renders, and the same two ReplaceScheduleEntry accepts.
     *
     * Create and replace share one permit list:
     * `Schedules::Entries::BaseController#base_schedule_entry_params` is what
     * both `new_schedule_entry_params` and `update_schedule_entry_params` call,
     * and Schedule::Entry does no format-specific parsing of either bound, so
     * whatever one operation takes the other takes too.
     *
     * Treat the value as opaque and send it verbatim. Parsing it into a
     * date-time type and re-rendering rewrites an all-day entry's bounds into
     * midnight timestamps, which is why every SDK models it as a string.
     */
    val startsAt: String,
    /** The entry's end. See starts_at for the date-vs-timestamp rule. */
    val endsAt: String,
    val description: String? = null,
    val participantIds: List<Long>? = null,
    val allDay: Boolean? = null,
    val notify: Boolean? = null,
    /**
     * The entry's join link — a video-call URL or similar, up to 2500
     * characters, validated as a URL when present. A scheme-less value is
     * normalized to `https://`.
     *
     * Spell it `url` on the way in and read it back as `join_url`: the response
     * key `url` is the entry's own Basecamp API URL, written by a partial that
     * renders before this field, so BC3 emits the join link under a
     * non-colliding name. Sending `join_url` instead is silently dropped by
     * strong parameters — the create succeeds with no join link.
     *
     * Accepted on create since long before it was documented:
     * `Schedules::Entries::BaseController#base_schedule_entry_params` permits it
     * and `new_schedule_entry_params` passes it through unchanged for API
     * requests. Modeling it only on ReplaceScheduleEntry forced callers into a
     * three-request read-modify-write for a field the create already took — and
     * create is the notifying write, so participants learned about a video call
     * before its link existed.
     */
    val url: String? = null,
    /**
     * Whether the entry is highlighted on the schedule. Defaults to false.
     *
     * Do not send an explicit null: `schedule_entries.highlighted` is NOT NULL,
     * so BC3 raises rather than falling back to the default. Omit it instead —
     * every SDK's request compactor already drops unset members.
     */
    val highlighted: Boolean? = null,
    /**
     * Publication state at creation — `active|drafted`, defaulting to `active`
     * for an API create.
     *
     * A top-level parameter, not part of the entry's attributes: `status` is a
     * Recording column, so `wrap_parameters` leaves it outside the
     * `schedule_entry` envelope and `Recording::StatusParam#status_param` reads
     * it directly. On create it accepts `drafted`, `active`, `archived` or
     * `trashed` and raises `ActionController::BadRequest` — a 400, not a 422 —
     * for anything else; the two documented values are the two worth sending.
     *
     * Unlike messages and documents, schedule-entry drafts are not listed by
     * GetMyDrafts.
     */
    val status: String? = null,
    val subscriptions: List<Long>? = null,
    val visibleToClients: Boolean? = null,
    val recurrenceSchedule: JsonObject? = null,
    /**
     * The date the recurrence ends, as `YYYY-MM-DD`. Omit it to
     * recur indefinitely. A top-level parameter beside recurrence_schedule, not
     * a member of it; it reads back as `recurrence_schedule.end_date`.
     */
    val recursUntil: String? = null,
    /**
     * The time zone a recurring timed entry recurs in, so its occurrences keep
     * their wall-clock time across daylight-saving changes. A Rails name
     * ("Central Time (US & Canada)") or an IANA identifier ("America/Chicago"),
     * which BC3 maps to the matching Rails zone. Defaults to the creator's
     * time zone.
     *
     * It anchors the recurrence, not the bounds: starts_at and ends_at are
     * instants on an API request whatever this says, and the zone decides
     * which local hour and minute recurrence_schedule repeats. BC3 clears it
     * on an all-day entry, stores it with no effect the API shows on a timed
     * one-off, and a name it doesn't recognize is dropped without
     * an error, falling back to the default
     * (`Schedule::Entry::Recurrable#time_zone_name=` through
     * `TimeZoneIdentifier.normalize`, then
     * `Schedules::EntriesController#new_schedule_entry`).
     *
     * Permitted by `Schedules::Entries::BaseController#base_schedule_entry_params`
     * but not yet in BC3's API docs, and not in the response: read the zone's
     * effect back from recurrence_schedule.hour and minute.
     */
    val timeZoneName: String? = null
)

/** Options for Search. */
data class SearchOptions(
    /** Recording types to include. Use `key` values from the metadata endpoint's `recording_search_types`. Available since Basecamp 5. */
    val typeNames: List<String>? = null,
    /** Project IDs to filter by. Available since Basecamp 5. */
    val bucketIds: List<Long>? = null,
    /** Creator person IDs to filter by. Available since Basecamp 5. */
    val creatorIds: List<Long>? = null,
    /** Filter attachments by type. Use `key` values from the metadata endpoint's `file_search_types`. */
    val fileType: String? = null,
    /** Set to true to exclude chat results. */
    val excludeChat: Boolean? = null,
    /** last_7_days|last_30_days|last_90_days|last_12_months|custom|forever */
    val since: String? = null,
    /** best_match|recency */
    val sort: String? = null,
    @Deprecated("prefer type_names[].")
    val type: String? = null,
    @Deprecated("prefer bucket_ids[].")
    val bucketId: Long? = null,
    @Deprecated("prefer creator_ids[].")
    val creatorId: Long? = null,
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    /** With `since=custom`, the first day of the range (`YYYY-MM-DD`, UTC, included in full). The `since` presets match when a recording was last updated; `custom` matches when it was created, between `from` and `to`. If `from` or `to` is missing or unreadable, the search covers all time (BC3 #14236). */
    val from: String? = null,
    /** With `since=custom`, the last day of the range (`YYYY-MM-DD`, UTC, included in full). Reversed dates are swapped, and dates after today are treated as today. */
    val to: String? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of Search: its query parameters, with no item cap. */
data class SearchPageOptions(
    /** Recording types to include. Use `key` values from the metadata endpoint's `recording_search_types`. Available since Basecamp 5. */
    val typeNames: List<String>? = null,
    /** Project IDs to filter by. Available since Basecamp 5. */
    val bucketIds: List<Long>? = null,
    /** Creator person IDs to filter by. Available since Basecamp 5. */
    val creatorIds: List<Long>? = null,
    /** Filter attachments by type. Use `key` values from the metadata endpoint's `file_search_types`. */
    val fileType: String? = null,
    /** Set to true to exclude chat results. */
    val excludeChat: Boolean? = null,
    /** last_7_days|last_30_days|last_90_days|last_12_months|custom|forever */
    val since: String? = null,
    /** best_match|recency */
    val sort: String? = null,
    @Deprecated("prefer type_names[].")
    val type: String? = null,
    @Deprecated("prefer bucket_ids[].")
    val bucketId: Long? = null,
    @Deprecated("prefer creator_ids[].")
    val creatorId: Long? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    /** With `since=custom`, the first day of the range (`YYYY-MM-DD`, UTC, included in full). The `since` presets match when a recording was last updated; `custom` matches when it was created, between `from` and `to`. If `from` or `to` is missing or unreadable, the search covers all time (BC3 #14236). */
    val from: String? = null,
    /** With `since=custom`, the last day of the range (`YYYY-MM-DD`, UTC, included in full). Reversed dates are swapped, and dates after today are treated as today. */
    val to: String? = null
) {
}

/** Options for GetSubscription. */
data class GetSubscriptionOptions(
    /** Which page of `subscribers` to read, 50 to a page. Defaults to 1. A page past the last one has none. */
    val page: Long? = null
) {
}

/** Request body for UpdateSubscription. */
data class UpdateSubscriptionBody(
    val subscriptions: List<Long>? = null,
    val unsubscriptions: List<Long>? = null
)

/** Options for ListSubtasks. */
data class ListSubtasksOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListSubtasks: its query parameters, with no item cap. */
data class ListSubtasksPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateSubtask. */
data class CreateSubtaskBody(
    val title: String,
    val dueOn: String? = null,
    val assigneeIds: List<Long>? = null
)

/** Request body for UpdateSubtask. */
data class UpdateSubtaskBody(
    val title: String? = null,
    val dueOn: String? = null,
    val assigneeIds: List<Long>? = null
)

/** Request body for RepositionSubtask. */
data class RepositionSubtaskBody(
    /** The 1-based position to move it to */
    val position: Int
)

/** Request body for CreateTemplatification. */
data class CreateTemplatificationBody(
    /** What to call the template. Defaults to the source recording's own title. */
    val templateName: String? = null,
    /** Carry the comments across. */
    val copyComments: Boolean? = null,
    /**
     * Carry assignees and the people involved across, adding them to the library
     * if they are not already there.
     */
    val copyAssignments: Boolean? = null,
    /** Gather the cards into Triage. Card tables only, and ignored otherwise. */
    val moveCardsToTriage: Boolean? = null
)

/** Request body for CreateTemplateLibraryCardTable. */
data class CreateTemplateLibraryCardTableBody(
    /** The template's name. Write-only: the response carries it as `title`. */
    val name: String
)

/** Request body for CreateTemplateLibraryCopy. */
data class CreateTemplateLibraryCopyBody(
    /** The to-do list or card table in the library to copy. */
    val templateRecordingId: Long,
    /**
     * The destination project. Basecamp resolves the container from the
     * template's kind, so a caller naming a project needs to know nothing about
     * docks or to-do sets. Supply this or destination_parent_id; if both are
     * sent, destination_parent_id wins.
     */
    val destinationProjectId: Long? = null,
    /**
     * The container to copy into, for a caller that already holds one: the
     * project's to-do set for a to-do list template, or its dock for a card
     * table. A caller who may not edit it gets 404, not 403.
     */
    val destinationParentId: Long? = null,
    /** Confirm granting destination-project access to people referenced by the template. */
    val addingPeopleConfirmed: Boolean? = null
)

/** Request body for CreateTemplateLibraryTodolist. */
data class CreateTemplateLibraryTodolistBody(
    /** What to call the template. */
    val name: String,
    /** Rich text describing the template. */
    val description: String? = null
)

/** Options for ListTemplates. */
data class ListTemplatesOptions(
    /** active|archived|trashed */
    val status: String? = null,
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListTemplates: its query parameters, with no item cap. */
data class ListTemplatesPageOptions(
    /** active|archived|trashed */
    val status: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateTemplate. */
data class CreateTemplateBody(
    val name: String,
    val description: String? = null
)

/** Request body for UpdateTemplate. */
data class UpdateTemplateBody(
    val name: String? = null,
    val description: String? = null
)

/** Request body for CreateProjectFromTemplate. */
data class CreateProjectFromTemplateBody(
    val project: JsonObject
)

/** Options for GetProjectTimeline. */
data class GetProjectTimelineOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetProjectTimeline: its query parameters, with no item cap. */
data class GetProjectTimelinePageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetProjectTimesheet. */
data class GetProjectTimesheetOptions(
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetProjectTimesheet: its query parameters, with no item cap. */
data class GetProjectTimesheetPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Options for GetRecordingTimesheet. */
data class GetRecordingTimesheetOptions(
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of GetRecordingTimesheet: its query parameters, with no item cap. */
data class GetRecordingTimesheetPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateTimesheetEntry. */
data class CreateTimesheetEntryBody(
    val date: String,
    val hours: String,
    val description: String? = null,
    val personId: Long? = null
)

/** Options for GetTimesheetReport. */
data class GetTimesheetReportOptions(
    /** First day of the report, `YYYY-MM-DD`; requires end_date, and BC3 answers 400 without it or for a date it can't parse. Omit both for the last month. */
    val startDate: String? = null,
    /** Last day of the report, `YYYY-MM-DD`; read only with start_date, and ignored without it. */
    val endDate: String? = null,
    /** Only entries for these people: team members (not clients) the caller can see. Other ids are dropped, and if none remain the report is not filtered by person. */
    val peopleIds: List<Long>? = null,
    /** Only entries in these projects. Ids the caller can't see are dropped, and if none remain the report is not filtered by project. */
    val bucketIds: List<Long>? = null
) {
}

/** Request body for UpdateTimesheetEntry. */
data class UpdateTimesheetEntryBody(
    val date: String? = null,
    val hours: String? = null,
    val description: String? = null,
    val personId: Long? = null
)

/** Request body for UpdateTodolistGroup. */
data class UpdateTodolistGroupBody(
    /** The group's color: white, red, orange, yellow, green, blue, aqua, purple, gray, pink or brown, or "" to clear it. Anything else is a 422. */
    val color: String,
    /** The group's new name. Omitted, the name and description stay as they are. Sent, it erases the group's description. */
    val name: String? = null
)

/** Request body for RepositionTodolistGroup. */
data class RepositionTodolistGroupBody(
    /** 1-based index among the list's groups */
    val position: Int,
    /**
     * A to-do list in the same project to move the group into instead of the list
     * that holds it. Omitted, the group stays in its list. 422 when it isn't one.
     * An archived list answers 204 too, and the group isn't moved.
     */
    val parentId: Long? = null
)

/** Options for ListTodolistGroups. */
data class ListTodolistGroupsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListTodolistGroups: its query parameters, with no item cap. */
data class ListTodolistGroupsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateTodolistGroup. */
data class CreateTodolistGroupBody(
    val name: String,
    /** The group's color: white, red, orange, yellow, green, blue, aqua, purple, gray, pink or brown. Anything else is a 422. */
    val color: String? = null
)

/** Options for UngroupTodolistGroup. */
data class UngroupTodolistGroupOptions(
    /** Another to-do list, or a group, in the same project to move the to-dos into instead of the list that holds the group. BC3 looks it up among the project's to-do lists, groups included, and answers 404 when it isn't one. */
    val parentId: Long? = null
) {
}

/** Options for GetTodolistOrGroup. */
data class GetTodolistOrGroupOptions(
    /** When true, the response also carries what the list holds, so one request renders a whole list: `remaining_todos`, `plain_text_description` (when the list has a description), and, for a to-do list but not a group, its `groups` (each expanded the same way) and `recently_completed_todos`. Only this read honors it: BC3's `todolists#show` casts `expanded` to a boolean, and no other route that renders a Todolist passes it. */
    val expanded: Boolean? = null
) {
}

/** Request body for UpdateTodolistOrGroup. */
data class UpdateTodolistOrGroupBody(
    /** Name - presence-validated server-side, so an empty one is a 422. Required on replace; an update that omits it keeps the name */
    val name: String,
    /** Description (rich text HTML) - writable for a todolist group as well as a todolist. "" clears it. Basecamp keeps it when a body omits it, which the SDK's update does when it is unset; the SDK's replace sends "" for an unset one, clearing it */
    val description: String? = null,
    /**
     * true plots the list on the project's hill chart, false takes it off, and
     * omitting it leaves the list as it is. Write-only: no response says whether
     * a list is tracked. Ignored for a group, and where there is no hill chart or
     * one the caller can't change.
     */
    val trackTodolist: Boolean? = null
)

/** Request body for the partial sibling of UpdateTodolistOrGroup: only the members set are sent. */
internal data class UpdateTodolistOrGroupPartialBody(
    /** Name - presence-validated server-side, so an empty one is a 422. Required on replace; an update that omits it keeps the name */
    val name: String? = null,
    /** Description (rich text HTML) - writable for a todolist group as well as a todolist. "" clears it. Basecamp keeps it when a body omits it, which the SDK's update does when it is unset; the SDK's replace sends "" for an unset one, clearing it */
    val description: String? = null,
    /**
     * true plots the list on the project's hill chart, false takes it off, and
     * omitting it leaves the list as it is. Write-only: no response says whether
     * a list is tracked. Ignored for a group, and where there is no hill chart or
     * one the caller can't change.
     */
    val trackTodolist: Boolean? = null
)

/** Request body for RepositionTodolist. */
data class RepositionTodolistBody(
    /** 1-based index among the lists `show_completed` counts, the moved list left out */
    val position: Int,
    /**
     * Which lists `position` counts: true counts every list, completed ones
     * included. Omitted or false, it counts only incomplete lists. (Omitted on a
     * request that carries a web session's cookie, it follows that session's "show
     * completed lists" setting.)
     */
    val showCompleted: Boolean? = null,
    /**
     * The to-do set, or a to-do list, in the same project to move the list under
     * instead of its current parent. Omitted, the list stays where it is. 422 when
     * it is neither. An archived list answers 204 too, and nothing moves. For a
     * to-do list group, the project's to-do set turns the group into a to-do list
     * of its own.
     */
    val parentId: Long? = null
)

/** Options for ListTodolists. */
data class ListTodolistsOptions(
    /** active|archived|trashed */
    val status: String? = null,
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListTodolists: its query parameters, with no item cap. */
data class ListTodolistsPageOptions(
    /** active|archived|trashed */
    val status: String? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateTodolist. */
data class CreateTodolistBody(
    val name: String,
    val description: String? = null,
    val visibleToClients: Boolean? = null,
    /**
     * true plots the new list on the project's hill chart. Omitted, the list is
     * not tracked. Ignored where there is no hill chart, or one the caller can't
     * change. The response doesn't say whether the list is tracked.
     */
    val trackTodolist: Boolean? = null
)

/** Options for ListTodosetTodos. */
data class ListTodosetTodosOptions(
    /** active|archived|trashed */
    val status: String? = null,
    val completed: Boolean? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListTodosetTodos: its query parameters, with no item cap. */
data class ListTodosetTodosPageOptions(
    /** active|archived|trashed */
    val status: String? = null,
    val completed: Boolean? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateTodosetTodo. */
data class CreateTodosetTodoBody(
    val content: String,
    val description: String? = null,
    val assigneeIds: List<Long>? = null,
    val completionSubscriberIds: List<Long>? = null,
    val notify: Boolean? = null,
    val dueOn: String? = null,
    val startsOn: String? = null,
    val repetitionScheduleAttributes: JsonObject? = null
)

/** Options for ListTodos. */
data class ListTodosOptions(
    /** active|archived|trashed */
    val status: String? = null,
    val completed: Boolean? = null,
    val maxItems: Int? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListTodos: its query parameters, with no item cap. */
data class ListTodosPageOptions(
    /** active|archived|trashed */
    val status: String? = null,
    val completed: Boolean? = null,
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateTodo. */
data class CreateTodoBody(
    val content: String,
    val description: String? = null,
    val assigneeIds: List<Long>? = null,
    val completionSubscriberIds: List<Long>? = null,
    val notify: Boolean? = null,
    val dueOn: String? = null,
    val startsOn: String? = null,
    val repetitionScheduleAttributes: JsonObject? = null
)

/** Request body for ReplaceTodo. */
data class ReplaceTodoBody(
    val content: String,
    val description: String? = null,
    val assigneeIds: List<Long>? = null,
    val completionSubscriberIds: List<Long>? = null,
    val notify: Boolean? = null,
    val dueOn: String? = null,
    val startsOn: String? = null,
    val repetitionScheduleAttributes: JsonObject? = null
)

/** Request body for the partial sibling of ReplaceTodo: only the members set are sent. */
internal data class ReplaceTodoPartialBody(
    val content: String? = null,
    val description: String? = null,
    val assigneeIds: List<Long>? = null,
    val completionSubscriberIds: List<Long>? = null,
    val notify: Boolean? = null,
    val dueOn: String? = null,
    val startsOn: String? = null,
    val repetitionScheduleAttributes: JsonObject? = null
)

/** Request body for RepositionTodo. */
data class RepositionTodoBody(
    val position: Int,
    /**
     * A to-do list, or the project's to-do set, in the same project, to move the
     * todo into instead of its current parent. 422 when it is neither.
     */
    val parentId: Long? = null
)

/** Request body for CreateTool. */
data class CreateToolBody(
    /** Tool type to add to the project dock. Values: Chat::Transcript|Inbox|Kanban::Board|Message::Board|Questionnaire|Schedule|Todoset|Vault. */
    val toolType: String,
    /** Title for the new tool. When omitted, Basecamp assigns the next available default title for the tool type. */
    val title: String? = null,
    /** Create the tool already visible to clients. Honored only for tool types that manage their own client visibility (Chat::Transcript, Kanban::Board), which otherwise start hidden; every other tool type ignores it and inherits the project default. */
    val visibleToClients: Boolean? = null
)

/** Request body for UpdateTool. */
data class UpdateToolBody(
    val title: String
)

/** Request body for RepositionTool. */
data class RepositionToolBody(
    val position: Int
)

/** Request body for UpdateUpload. */
data class UpdateUploadBody(
    val description: String? = null,
    val baseName: String? = null
)

/** Request body for CreateUploadVersion. */
data class CreateUploadVersionBody(
    val attachableSgid: String,
    /** Omit to keep the uploaded file's own name. Sending "" also keeps it. */
    val baseName: String? = null,
    /**
     * Presence-aware: omit to carry the previous version's description forward,
     * send "" to clear it, send a value to set it.
     */
    val description: String? = null,
    /**
     * Who to notify: "default", "everyone", or "custom" (the people in subscriptions).
     *
     * Omit both this and subscriptions to notify nobody. A subscriptions array sent
     * without notify is read as "custom".
     */
    val notify: String? = null,
    /** People to notify about the replacement and subscribe to the upload. */
    val subscriptions: List<Long>? = null
)

/** Options for ListUploads. */
data class ListUploadsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListUploads: its query parameters, with no item cap. */
data class ListUploadsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateUpload. */
data class CreateUploadBody(
    val attachableSgid: String,
    val description: String? = null,
    val baseName: String? = null,
    /** People to notify about the new upload and subscribe to it. */
    val subscriptions: List<Long>? = null,
    val visibleToClients: Boolean? = null,
    /**
     * Who to notify: "default" (the project's subscribers, without clients),
     * "everyone" (everyone on the project who can see it), or "custom" (the people
     * in subscriptions). "default" and "everyone" leave out the caller.
     *
     * Omit both this and subscriptions to notify nobody. A subscriptions array sent
     * without notify is read as "custom".
     */
    val notify: String? = null
)

/** Request body for UpdateVault. */
data class UpdateVaultBody(
    val title: String? = null
)

/** Options for ListVaults. */
data class ListVaultsOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null,
    val maxItems: Int? = null
) {
    fun toPaginationOptions(): PaginationOptions = PaginationOptions(maxItems = maxItems, page = page)
}

/** Options for the page sibling of ListVaults: its query parameters, with no item cap. */
data class ListVaultsPageOptions(
    /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
    val page: Long? = null
) {
}

/** Request body for CreateVault. */
data class CreateVaultBody(
    val title: String
)

/** Request body for CreateWebhook. */
data class CreateWebhookBody(
    val payloadUrl: String,
    val types: List<String>,
    val active: Boolean? = null
)

/** Request body for UpdateWebhook. */
data class UpdateWebhookBody(
    val payloadUrl: String? = null,
    val types: List<String>? = null,
    val active: Boolean? = null
)

/** Request body for UpdateWormhole. */
data class UpdateWormholeBody(
    /** Id of the new destination column (on another accessible card table). */
    val destinationRecordingId: Long
)

/** Request body for CreateWormhole. */
data class CreateWormholeBody(
    /** Id of the destination column (on another accessible card table) to link to. */
    val destinationRecordingId: Long
)

