package com.basecamp.sdk.generated

/**
 * Per-operation metadata from behavior-model.json.
 *
 * @generated from behavior-model.json — do not edit directly
 */
object Metadata {

    data class RetryConfig(
        val maxRetries: Int,
        val baseDelayMs: Long,
        val backoff: String,
        val retryOn: Set<Int>,
    )

    data class OperationConfig(
        val idempotent: Boolean,
        val retry: RetryConfig?,
    )

    val operations: Map<String, OperationConfig> = buildMap {
        putAll(
            OperationConfig(true, RetryConfig(3, 1000L, "exponential", setOf(429, 503))),
            "ArchiveProject " +
            "ArchiveRecording " +
            "AssignCard " +
            "BookmarkReadable " +
            "CompleteSubtask " +
            "CompleteTodo " +
            "CreateBookmark " +
            "CreateBubbleUp " +
            "CreateStreamTicket " +
            "DeleteBookmark " +
            "DeleteBoost " +
            "DeleteBubbleUp " +
            "DeleteCampfireLine " +
            "DeleteChatbot " +
            "DeleteDoor " +
            "DeleteFolder " +
            "DeleteLineupMarker " +
            "DeleteMessageType " +
            "DeleteSubtask " +
            "DeleteTemplate " +
            "DeleteTool " +
            "DeleteWebhook " +
            "DeleteWormhole " +
            "DeprioritizeAssignment " +
            "DestroyTimesheetEntry " +
            "DisableCardColumnOnHold " +
            "DisableMyNotifications " +
            "DisableProjectClients " +
            "DisableTool " +
            "EnableMyNotifications " +
            "EnableProjectClients " +
            "MarkReadableRead " +
            "MarkReadableUnread " +
            "PauseQuestion " +
            "PrioritizeAssignment " +
            "RecordProjectVisit " +
            "RemoveProjectLogo " +
            "RemoveProjectWallpaper " +
            "ReplaceDocument " +
            "ReplaceScheduleEntry " +
            "ReplaceTodo " +
            "RepositionSubtask " +
            "RepositionTodo " +
            "RepositionTodolist " +
            "RepositionTodolistGroup " +
            "RepositionTool " +
            "ResumeQuestion " +
            "SetCardColumnColor " +
            "SetCardStepCompletion " +
            "SetClientVisibility " +
            "SnoozeMyNotifications " +
            "SpotlightRecording " +
            "StarBucket " +
            "SubscribeToCardColumn " +
            "TrashProject " +
            "TrashRecording " +
            "UnarchiveProject " +
            "UnarchiveRecording " +
            "UncompleteSubtask " +
            "UncompleteTodo " +
            "UngroupTodolistGroup " +
            "UnpinMessage " +
            "UnspotlightRecording " +
            "UnstarBucket " +
            "Unsubscribe " +
            "UnsubscribeFromCardColumn " +
            "UpdateAnswer " +
            "UpdateBoost " +
            "UpdateCalendar " +
            "UpdateCampfireLine " +
            "UpdateCard " +
            "UpdateCardColumn " +
            "UpdateCardStep " +
            "UpdateChatbot " +
            "UpdateCloudFile " +
            "UpdateComment " +
            "UpdateDoor " +
            "UpdateFolder " +
            "UpdateGoogleDocument " +
            "UpdateHillChartSettings " +
            "UpdateLineupMarker " +
            "UpdateMessage " +
            "UpdateMessageType " +
            "UpdateMyNote " +
            "UpdateMyNotificationSettings " +
            "UpdateMyProfile " +
            "UpdateProject " +
            "UpdateProjectAccess " +
            "UpdateProjectLogo " +
            "UpdateProjectWallpaper " +
            "UpdateQuestion " +
            "UpdateQuestionNotificationSettings " +
            "UpdateScheduleSettings " +
            "UpdateSubscription " +
            "UpdateSubtask " +
            "UpdateTemplate " +
            "UpdateTimesheetEntry " +
            "UpdateTodolistGroup " +
            "UpdateTodolistOrGroup " +
            "UpdateTool " +
            "UpdateUpload " +
            "UpdateVault " +
            "UpdateWebhook " +
            "UpdateWormhole",
        )
        putAll(
            OperationConfig(false, RetryConfig(2, 1000L, "exponential", setOf(429, 503))),
            "CopyRecording " +
            "CreateAnswer " +
            "CreateCampfireLine " +
            "CreateCard " +
            "CreateCardColumn " +
            "CreateCardStep " +
            "CreateChatbot " +
            "CreateCloudFile " +
            "CreateComment " +
            "CreateDevice " +
            "CreateDocument " +
            "CreateDoor " +
            "CreateEventBoost " +
            "CreateGaugeNeedle " +
            "CreateGoogleDocument " +
            "CreateHillChartVersion " +
            "CreateLineupMarker " +
            "CreateMessage " +
            "CreateMessageType " +
            "CreatePing " +
            "CreateProjectFromTemplate " +
            "CreateQuestion " +
            "CreateRecordingBoost " +
            "CreateReply " +
            "CreateScheduleEntry " +
            "CreateSubtask " +
            "CreateTemplate " +
            "CreateTemplateLibraryCardTable " +
            "CreateTemplateLibraryCopy " +
            "CreateTemplateLibraryTodolist " +
            "CreateTemplatification " +
            "CreateTodolist " +
            "CreateTodolistGroup " +
            "CreateTool " +
            "CreateUpload " +
            "CreateUploadVersion " +
            "CreateVault " +
            "CreateWebhook " +
            "CreateWormhole " +
            "EnableOutOfOffice " +
            "EnableTool " +
            "MoveCard " +
            "MoveCardColumn " +
            "MoveRecording " +
            "MoveRecordingToVault " +
            "PinMessage " +
            "RepositionCardStep",
        )
        putAll(
            OperationConfig(false, RetryConfig(3, 2000L, "exponential", setOf(429, 503))),
            "CreateAttachment " +
            "CreateCampfireUpload " +
            "CreateDirectUpload",
        )
        putAll(
            OperationConfig(true, RetryConfig(3, 1000L, "exponential", setOf(503))),
            "CreateEmbed " +
            "CreateLinkPreview " +
            "UpdateProjectClientAccess",
        )
        putAll(
            OperationConfig(false, RetryConfig(3, 1000L, "exponential", setOf(429, 503))),
            "CreateFolder " +
            "CreateProject " +
            "CreateTimesheetEntry " +
            "CreateTodo " +
            "CreateTodosetTodo " +
            "GetAccount " +
            "GetAnswer " +
            "GetAnswersByPerson " +
            "GetAssignedTodos " +
            "GetBookmark " +
            "GetBoost " +
            "GetBubbleUp " +
            "GetBubbleUps " +
            "GetCalendar " +
            "GetCampfire " +
            "GetCampfireLine " +
            "GetCard " +
            "GetCardColumn " +
            "GetCardStep " +
            "GetCardTable " +
            "GetChatbot " +
            "GetClientApproval " +
            "GetClientCorrespondence " +
            "GetClientReply " +
            "GetCloudFile " +
            "GetComment " +
            "GetDevice " +
            "GetDocument " +
            "GetDoor " +
            "GetEmbed " +
            "GetEverythingCheckins " +
            "GetEverythingComments " +
            "GetEverythingCompletedCards " +
            "GetEverythingCompletedTodos " +
            "GetEverythingFiles " +
            "GetEverythingForwards " +
            "GetEverythingMessages " +
            "GetEverythingNoDueDateCards " +
            "GetEverythingNoDueDateTodos " +
            "GetEverythingNotNowCards " +
            "GetEverythingOpenCards " +
            "GetEverythingOpenTodos " +
            "GetEverythingOverdueCards " +
            "GetEverythingOverdueTodos " +
            "GetEverythingUnassignedCards " +
            "GetEverythingUnassignedTodos " +
            "GetFiling " +
            "GetFolder " +
            "GetForward " +
            "GetForwardReply " +
            "GetGaugeNeedle " +
            "GetGoogleDocument " +
            "GetHillChart " +
            "GetHillChartVersion " +
            "GetHome " +
            "GetInbox " +
            "GetMatchingPingGroups " +
            "GetMessage " +
            "GetMessageBoard " +
            "GetMessageType " +
            "GetMyAssignments " +
            "GetMyCompletedAssignments " +
            "GetMyDueAssignments " +
            "GetMyNote " +
            "GetMyNotificationSettings " +
            "GetMyNotifications " +
            "GetMyPreferences " +
            "GetMyProfile " +
            "GetMyUnreads " +
            "GetMyUpcomingSchedule " +
            "GetNavigationAssignments " +
            "GetNavigationPings " +
            "GetOutOfOffice " +
            "GetOverdueTodos " +
            "GetPerson " +
            "GetPersonProgress " +
            "GetPing " +
            "GetProgressReport " +
            "GetProject " +
            "GetProjectConstruction " +
            "GetProjectTimeline " +
            "GetProjectTimesheet " +
            "GetQuestion " +
            "GetQuestionReminders " +
            "GetQuestionnaire " +
            "GetRecording " +
            "GetRecordingTimesheet " +
            "GetSchedule " +
            "GetScheduleEntry " +
            "GetScheduleEntryOccurrence " +
            "GetSearchMetadata " +
            "GetSubscription " +
            "GetSubtask " +
            "GetTemplate " +
            "GetTemplateLibraryCardTables " +
            "GetTemplateLibraryCopy " +
            "GetTemplateLibraryTodolists " +
            "GetTemplatification " +
            "GetTimeZoneSuggestion " +
            "GetTimesheetEntry " +
            "GetTimesheetReport " +
            "GetTodo " +
            "GetTodolistOrGroup " +
            "GetTodoset " +
            "GetTool " +
            "GetUpcomingSchedule " +
            "GetUpload " +
            "GetVault " +
            "GetWebhook " +
            "JoinProject " +
            "ListAnswers " +
            "ListAssignablePeople " +
            "ListBacklinks " +
            "ListCampfireLines " +
            "ListCampfireUploads " +
            "ListCampfires " +
            "ListCards " +
            "ListChatbots " +
            "ListClientApprovals " +
            "ListClientCorrespondences " +
            "ListClientReplies " +
            "ListCloudFiles " +
            "ListComments " +
            "ListDocuments " +
            "ListDoors " +
            "ListEventBoosts " +
            "ListEvents " +
            "ListFolders " +
            "ListForwardReplies " +
            "ListForwards " +
            "ListGaugeNeedles " +
            "ListGauges " +
            "ListGoogleDocuments " +
            "ListHillChartVersions " +
            "ListLineupMarkers " +
            "ListMessageTypes " +
            "ListMessages " +
            "ListMyAssigningsByProject " +
            "ListMyAssignmentsByProject " +
            "ListMyBookmarks " +
            "ListMyCompletedAssignings " +
            "ListMyCompletedAssignments " +
            "ListMyDrafts " +
            "ListMyOverdueAssignings " +
            "ListPeople " +
            "ListPingAutocompletables " +
            "ListPingablePeople " +
            "ListPings " +
            "ListProjectAutocompletables " +
            "ListProjectPeople " +
            "ListProjects " +
            "ListProjectsDirectory " +
            "ListQuestionAnswerers " +
            "ListQuestions " +
            "ListRecentProjects " +
            "ListRecordingBoosts " +
            "ListRecordings " +
            "ListScheduleEntries " +
            "ListSubtasks " +
            "ListTemplates " +
            "ListTodolistGroups " +
            "ListTodolists " +
            "ListTodos " +
            "ListTodosetTodos " +
            "ListUploadVersions " +
            "ListUploads " +
            "ListVaults " +
            "ListWebhooks " +
            "PollEvents " +
            "PollInbox " +
            "ReorderUpNext " +
            "Search",
        )
        putAll(
            OperationConfig(true, RetryConfig(2, 1000L, "exponential", setOf(429, 503))),
            "DeleteDevice " +
            "DeleteMyAvatar " +
            "DestroyGaugeNeedle " +
            "DisableOutOfOffice " +
            "EnableCardColumnOnHold " +
            "MarkAsRead " +
            "RemoveAccountLogo " +
            "Subscribe " +
            "ToggleGauge " +
            "UpdateAccountLogo " +
            "UpdateAccountName " +
            "UpdateDevice " +
            "UpdateGaugeNeedle " +
            "UpdateMyAvatar " +
            "UpdateMyPreferences",
        )
        putAll(
            OperationConfig(true, RetryConfig(1, 1000L, "exponential", setOf(429, 503))),
            "ReplaceScheduleEntryOccurrence",
        )
        putAll(
            OperationConfig(true, RetryConfig(3, 2000L, "exponential", setOf(429, 503))),
            "UploadDirectUpload",
        )
    }

    private fun MutableMap<String, OperationConfig>.putAll(config: OperationConfig, operations: String) {
        for (operation in operations.split(' ')) put(operation, config)
    }
}
