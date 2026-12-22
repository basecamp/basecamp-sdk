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
    val content: String,
    val contentType: String? = null,
    val originalId: Long? = null,
    val excerpt: String? = null,
    val uuid: String? = null
)

/** Request body for UpdateCampfireLine. */
data class UpdateCampfireLineBody(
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

/** Request body for SetCardColumnColor. */
data class SetCardColumnColorBody(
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
    val sourceId: Long,
    val targetId: Long,
    val position: Int? = null
)

/** Request body for RepositionCardStep. */
data class RepositionCardStepBody(
    val sourceId: Long,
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
    val completion: String
)

/** Request body for UpdateCard. */
data class UpdateCardBody(
    val title: String? = null,
    val content: String? = null,
    val dueOn: String? = null,
    val assigneeIds: List<Long>? = null,
    val notify: Boolean? = null
)

/** Request body for AssignCard. */
data class AssignCardBody(
    val assigneeId: String
)

/** Request body for MoveCard. */
data class MoveCardBody(
    val columnId: Long,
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
    val assigneeIds: List<Long>? = null,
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
    val responding: Boolean? = null,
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
    val service: String,
    val title: String? = null,
    val description: String? = null,
    val subscriptions: List<Long>? = null,
    val visibleToClients: Boolean? = null
)

/** Request body for UpdateCloudFile. */
data class UpdateCloudFileBody(
    val url: String,
    val service: String,
    val title: String? = null,
    val description: String? = null,
    val subscriptions: List<Long>? = null
)

/** Request body for UpdateComment. */
data class UpdateCommentBody(
    val content: String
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
    val content: String
)

/** Request body for ReplaceDocument. */
data class ReplaceDocumentBody(
    val title: String? = null,
    val content: String? = null,
    val contentVersion: String? = null
)

/** Request body for the partial sibling of ReplaceDocument: only the members set are sent. */
internal data class ReplaceDocumentPartialBody(
    val title: String? = null,
    val content: String? = null,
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
    val status: String? = null,
    val subscriptions: List<Long>? = null,
    val visibleToClients: Boolean? = null
)

/** Request body for CreateDoor. */
data class CreateDoorBody(
    val door: JsonObject,
    val visibleToClients: Boolean? = null
)

/** Request body for UpdateDoor. */
data class UpdateDoorBody(
    val door: JsonObject? = null,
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
    val name: String? = null,
    val projectIds: List<Long>? = null
)

/** Request body for UpdateFolder. */
data class UpdateFolderBody(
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
    val notify: String? = null,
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
    val status: String? = null,
    val subscriptions: List<Long>? = null,
    val visibleToClients: Boolean? = null
)

/** Request body for UpdateGoogleDocument. */
data class UpdateGoogleDocumentBody(
    val url: String,
    val documentType: GoogleDocumentType,
    val title: String? = null,
    val description: String? = null,
    val status: String? = null,
    val subscriptions: List<Long>? = null
)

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
    val description: String? = null,
    val dots: List<JsonObject>? = null,
    val subscriptions: List<Long>? = null
)

/** Request body for CreateDevice. */
data class CreateDeviceBody(
    val name: String,
    val token: String,
    val platform: DevicePlatform,
    val uuid: String
) {
    /** Renders every redacted member as [REDACTED] (SPEC.md §9). */
    override fun toString(): String =
        "CreateDeviceBody(name=${name}, token=${if (token.isEmpty()) token else "[REDACTED]"}, platform=${platform}, uuid=${uuid})"
}

/** Request body for UpdateDevice. */
data class UpdateDeviceBody(
    val name: String? = null,
    val token: String? = null,
    val platform: DevicePlatform? = null,
    val uuid: String? = null
) {
    /** Renders every redacted member as [REDACTED] (SPEC.md §9). */
    override fun toString(): String =
        "UpdateDeviceBody(name=${name}, token=${if (token.isNullOrEmpty()) token else "[REDACTED]"}, platform=${platform}, uuid=${uuid})"
}

/** Request body for CreateReply. */
data class CreateReplyBody(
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
    val status: String? = null,
    val categoryId: Long? = null,
    val subscriptions: List<Long>? = null,
    val visibleToClients: Boolean? = null
)

/** Request body for UpdateMessage. */
data class UpdateMessageBody(
    val subject: String? = null,
    val content: String? = null,
    val status: String? = null,
    /** Unset leaves it unchanged, [IdChange.To] sets it, and [IdChange.Clear] removes it. */
    val categoryId: IdChange? = null,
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
    val id: Long
)

/** Request body for ReorderUpNext. */
data class ReorderUpNextBody(
    val sourceId: Long,
    val position: Int
)

/** Request body for UpdateMyNote. */
data class UpdateMyNoteBody(
    val note: JsonObject
)

/** Request body for UpdateMyNotificationSettings. */
data class UpdateMyNotificationSettingsBody(
    val sortPingsFirst: Boolean
)

/** Request body for SnoozeMyNotifications. */
data class SnoozeMyNotificationsBody(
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
    val grant: List<Long>? = null,
    val revoke: List<Long>? = null,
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
    val userIds: List<Long>,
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
    val color: String? = null,
    val purpose: ProjectPurpose? = null,
    val admissions: AdmissionsPolicy? = null,
    val timesheetEnabled: Boolean? = null,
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
    val wallpaperMode: String? = null,
    val color: String? = null,
    val purpose: ProjectPurpose? = null,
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
    val filingDestinationId: Long? = null,
    val destinationProjectId: Long? = null,
    val parentId: Long? = null,
    val includeComments: Boolean? = null
)

/** Request body for MoveRecordingToVault. */
data class MoveRecordingToVaultBody(
    val parentId: Long,
    val position: Int? = null
)

/** Request body for MoveRecording. */
data class MoveRecordingBody(
    val filingDestinationId: Long? = null,
    val destinationProjectId: Long? = null,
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
    val startsAt: String,
    val endsAt: String,
    val description: String? = null,
    val participantIds: List<Long>? = null,
    val allDay: Boolean? = null,
    val notify: Boolean? = null,
    val url: String? = null,
    val highlighted: Boolean? = null
)

/** Request body for the partial sibling of ReplaceScheduleEntry: only the members set are sent. */
internal data class ReplaceScheduleEntryPartialBody(
    val summary: String? = null,
    val startsAt: String? = null,
    val endsAt: String? = null,
    val description: String? = null,
    val participantIds: List<Long>? = null,
    val allDay: Boolean? = null,
    val notify: Boolean? = null,
    val url: String? = null,
    val highlighted: Boolean? = null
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
    val startsAt: String,
    val endsAt: String,
    val description: String? = null,
    val participantIds: List<Long>? = null,
    val allDay: Boolean? = null,
    val notify: Boolean? = null,
    val url: String? = null,
    val highlighted: Boolean? = null,
    val status: String? = null,
    val subscriptions: List<Long>? = null,
    val visibleToClients: Boolean? = null,
    val recurrenceSchedule: JsonObject? = null,
    val recursUntil: String? = null,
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
    val position: Int
)

/** Request body for CreateTemplatification. */
data class CreateTemplatificationBody(
    val templateName: String? = null,
    val copyComments: Boolean? = null,
    val copyAssignments: Boolean? = null,
    val moveCardsToTriage: Boolean? = null
)

/** Request body for CreateTemplateLibraryCardTable. */
data class CreateTemplateLibraryCardTableBody(
    val name: String
)

/** Request body for CreateTemplateLibraryCopy. */
data class CreateTemplateLibraryCopyBody(
    val templateRecordingId: Long,
    val destinationProjectId: Long? = null,
    val destinationParentId: Long? = null,
    val addingPeopleConfirmed: Boolean? = null
)

/** Request body for CreateTemplateLibraryTodolist. */
data class CreateTemplateLibraryTodolistBody(
    val name: String,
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
    val color: String,
    val name: String? = null
)

/** Request body for RepositionTodolistGroup. */
data class RepositionTodolistGroupBody(
    val position: Int,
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
    val name: String,
    val description: String? = null,
    val trackTodolist: Boolean? = null
)

/** Request body for the partial sibling of UpdateTodolistOrGroup: only the members set are sent. */
internal data class UpdateTodolistOrGroupPartialBody(
    val name: String? = null,
    val description: String? = null,
    val trackTodolist: Boolean? = null
)

/** Request body for RepositionTodolist. */
data class RepositionTodolistBody(
    val position: Int,
    val showCompleted: Boolean? = null,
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
    val parentId: Long? = null
)

/** Request body for CreateTool. */
data class CreateToolBody(
    val toolType: String,
    val title: String? = null,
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
    val baseName: String? = null,
    val description: String? = null,
    val notify: String? = null,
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
    val subscriptions: List<Long>? = null,
    val visibleToClients: Boolean? = null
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
    val destinationRecordingId: Long
)

/** Request body for CreateWormhole. */
data class CreateWormholeBody(
    val destinationRecordingId: Long
)

