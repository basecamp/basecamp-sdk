// Generated from OpenAPI by scripts/extract-person-id-sites.ts. Do not edit by hand.
//
// Operation id -> the paths in its response body where Go decodes a person id as
// types.FlexibleInt64. "[]" is every array element, "{}" every map value, "$" the
// body itself; a path ending in "[]" is an array of people.

export const PERSON_ID_SITES: Readonly<Record<string, readonly string[]>> = {
  "AssignCard": [
    "assignees.[]",
    "completer",
    "completion.creator",
    "completion_subscribers.[]",
    "creator",
    "steps.[].assignees.[]",
    "steps.[].completer",
    "steps.[].completion.creator",
    "steps.[].creator"
  ],
  "CreateAnswer": [
    "creator"
  ],
  "CreateBookmark": [
    "recording.creator"
  ],
  "CreateCampfireLine": [
    "creator",
    "original.creator"
  ],
  "CreateCampfireUpload": [
    "creator",
    "original.creator"
  ],
  "CreateCard": [
    "assignees.[]",
    "completer",
    "completion.creator",
    "completion_subscribers.[]",
    "creator",
    "steps.[].assignees.[]",
    "steps.[].completer",
    "steps.[].completion.creator",
    "steps.[].creator"
  ],
  "CreateCardColumn": [
    "creator",
    "subscribers.[]"
  ],
  "CreateCardStep": [
    "assignees.[]",
    "completer",
    "completion.creator",
    "creator"
  ],
  "CreateCloudFile": [
    "creator"
  ],
  "CreateComment": [
    "boosts.[].booster",
    "creator",
    "original.creator"
  ],
  "CreateDocument": [
    "creator"
  ],
  "CreateDoor": [
    "creator"
  ],
  "CreateEventBoost": [
    "booster"
  ],
  "CreateGaugeNeedle": [
    "creator"
  ],
  "CreateGoogleDocument": [
    "creator"
  ],
  "CreateHillChartVersion": [
    "creator"
  ],
  "CreateMessage": [
    "creator"
  ],
  "CreatePing": [
    "people.[]"
  ],
  "CreateQuestion": [
    "creator"
  ],
  "CreateRecordingBoost": [
    "booster"
  ],
  "CreateScheduleEntry": [
    "creator",
    "participants.[]"
  ],
  "CreateSubtask": [
    "assignees.[]",
    "completer",
    "completion.creator",
    "creator"
  ],
  "CreateTemplateLibraryCardTable": [
    "creator",
    "lists.[].creator",
    "lists.[].subscribers.[]",
    "subscribers.[]",
    "wormholes.[].creator"
  ],
  "CreateTemplateLibraryCopy": [
    "destination_card_table.creator",
    "destination_card_table.lists.[].creator",
    "destination_card_table.lists.[].subscribers.[]",
    "destination_card_table.subscribers.[]",
    "destination_card_table.wormholes.[].creator",
    "destination_todolist.creator",
    "destination_todolist.groups.[].creator",
    "destination_todolist.groups.[].recently_completed_todos.[].assignees.[]",
    "destination_todolist.groups.[].recently_completed_todos.[].completion.creator",
    "destination_todolist.groups.[].recently_completed_todos.[].completion_subscribers.[]",
    "destination_todolist.groups.[].recently_completed_todos.[].creator",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].assignees.[]",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].completer",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].completion.creator",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].creator",
    "destination_todolist.groups.[].remaining_todos.[].assignees.[]",
    "destination_todolist.groups.[].remaining_todos.[].completion.creator",
    "destination_todolist.groups.[].remaining_todos.[].completion_subscribers.[]",
    "destination_todolist.groups.[].remaining_todos.[].creator",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].assignees.[]",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].completer",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].completion.creator",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].creator",
    "destination_todolist.recently_completed_todos.[].assignees.[]",
    "destination_todolist.recently_completed_todos.[].completion.creator",
    "destination_todolist.recently_completed_todos.[].completion_subscribers.[]",
    "destination_todolist.recently_completed_todos.[].creator",
    "destination_todolist.recently_completed_todos.[].steps.[].assignees.[]",
    "destination_todolist.recently_completed_todos.[].steps.[].completer",
    "destination_todolist.recently_completed_todos.[].steps.[].completion.creator",
    "destination_todolist.recently_completed_todos.[].steps.[].creator",
    "destination_todolist.remaining_todos.[].assignees.[]",
    "destination_todolist.remaining_todos.[].completion.creator",
    "destination_todolist.remaining_todos.[].completion_subscribers.[]",
    "destination_todolist.remaining_todos.[].creator",
    "destination_todolist.remaining_todos.[].steps.[].assignees.[]",
    "destination_todolist.remaining_todos.[].steps.[].completer",
    "destination_todolist.remaining_todos.[].steps.[].completion.creator",
    "destination_todolist.remaining_todos.[].steps.[].creator"
  ],
  "CreateTemplateLibraryTodolist": [
    "creator",
    "groups.[].creator",
    "groups.[].recently_completed_todos.[].assignees.[]",
    "groups.[].recently_completed_todos.[].completion.creator",
    "groups.[].recently_completed_todos.[].completion_subscribers.[]",
    "groups.[].recently_completed_todos.[].creator",
    "groups.[].recently_completed_todos.[].steps.[].assignees.[]",
    "groups.[].recently_completed_todos.[].steps.[].completer",
    "groups.[].recently_completed_todos.[].steps.[].completion.creator",
    "groups.[].recently_completed_todos.[].steps.[].creator",
    "groups.[].remaining_todos.[].assignees.[]",
    "groups.[].remaining_todos.[].completion.creator",
    "groups.[].remaining_todos.[].completion_subscribers.[]",
    "groups.[].remaining_todos.[].creator",
    "groups.[].remaining_todos.[].steps.[].assignees.[]",
    "groups.[].remaining_todos.[].steps.[].completer",
    "groups.[].remaining_todos.[].steps.[].completion.creator",
    "groups.[].remaining_todos.[].steps.[].creator",
    "recently_completed_todos.[].assignees.[]",
    "recently_completed_todos.[].completion.creator",
    "recently_completed_todos.[].completion_subscribers.[]",
    "recently_completed_todos.[].creator",
    "recently_completed_todos.[].steps.[].assignees.[]",
    "recently_completed_todos.[].steps.[].completer",
    "recently_completed_todos.[].steps.[].completion.creator",
    "recently_completed_todos.[].steps.[].creator",
    "remaining_todos.[].assignees.[]",
    "remaining_todos.[].completion.creator",
    "remaining_todos.[].completion_subscribers.[]",
    "remaining_todos.[].creator",
    "remaining_todos.[].steps.[].assignees.[]",
    "remaining_todos.[].steps.[].completer",
    "remaining_todos.[].steps.[].completion.creator",
    "remaining_todos.[].steps.[].creator"
  ],
  "CreateTemplatification": [
    "destination_card_table.creator",
    "destination_card_table.lists.[].creator",
    "destination_card_table.lists.[].subscribers.[]",
    "destination_card_table.subscribers.[]",
    "destination_card_table.wormholes.[].creator",
    "destination_todolist.creator",
    "destination_todolist.groups.[].creator",
    "destination_todolist.groups.[].recently_completed_todos.[].assignees.[]",
    "destination_todolist.groups.[].recently_completed_todos.[].completion.creator",
    "destination_todolist.groups.[].recently_completed_todos.[].completion_subscribers.[]",
    "destination_todolist.groups.[].recently_completed_todos.[].creator",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].assignees.[]",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].completer",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].completion.creator",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].creator",
    "destination_todolist.groups.[].remaining_todos.[].assignees.[]",
    "destination_todolist.groups.[].remaining_todos.[].completion.creator",
    "destination_todolist.groups.[].remaining_todos.[].completion_subscribers.[]",
    "destination_todolist.groups.[].remaining_todos.[].creator",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].assignees.[]",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].completer",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].completion.creator",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].creator",
    "destination_todolist.recently_completed_todos.[].assignees.[]",
    "destination_todolist.recently_completed_todos.[].completion.creator",
    "destination_todolist.recently_completed_todos.[].completion_subscribers.[]",
    "destination_todolist.recently_completed_todos.[].creator",
    "destination_todolist.recently_completed_todos.[].steps.[].assignees.[]",
    "destination_todolist.recently_completed_todos.[].steps.[].completer",
    "destination_todolist.recently_completed_todos.[].steps.[].completion.creator",
    "destination_todolist.recently_completed_todos.[].steps.[].creator",
    "destination_todolist.remaining_todos.[].assignees.[]",
    "destination_todolist.remaining_todos.[].completion.creator",
    "destination_todolist.remaining_todos.[].completion_subscribers.[]",
    "destination_todolist.remaining_todos.[].creator",
    "destination_todolist.remaining_todos.[].steps.[].assignees.[]",
    "destination_todolist.remaining_todos.[].steps.[].completer",
    "destination_todolist.remaining_todos.[].steps.[].completion.creator",
    "destination_todolist.remaining_todos.[].steps.[].creator"
  ],
  "CreateTimesheetEntry": [
    "creator",
    "person"
  ],
  "CreateTodo": [
    "assignees.[]",
    "completion.creator",
    "completion_subscribers.[]",
    "creator",
    "steps.[].assignees.[]",
    "steps.[].completer",
    "steps.[].completion.creator",
    "steps.[].creator"
  ],
  "CreateTodolist": [
    "creator",
    "groups.[].creator",
    "groups.[].recently_completed_todos.[].assignees.[]",
    "groups.[].recently_completed_todos.[].completion.creator",
    "groups.[].recently_completed_todos.[].completion_subscribers.[]",
    "groups.[].recently_completed_todos.[].creator",
    "groups.[].recently_completed_todos.[].steps.[].assignees.[]",
    "groups.[].recently_completed_todos.[].steps.[].completer",
    "groups.[].recently_completed_todos.[].steps.[].completion.creator",
    "groups.[].recently_completed_todos.[].steps.[].creator",
    "groups.[].remaining_todos.[].assignees.[]",
    "groups.[].remaining_todos.[].completion.creator",
    "groups.[].remaining_todos.[].completion_subscribers.[]",
    "groups.[].remaining_todos.[].creator",
    "groups.[].remaining_todos.[].steps.[].assignees.[]",
    "groups.[].remaining_todos.[].steps.[].completer",
    "groups.[].remaining_todos.[].steps.[].completion.creator",
    "groups.[].remaining_todos.[].steps.[].creator",
    "recently_completed_todos.[].assignees.[]",
    "recently_completed_todos.[].completion.creator",
    "recently_completed_todos.[].completion_subscribers.[]",
    "recently_completed_todos.[].creator",
    "recently_completed_todos.[].steps.[].assignees.[]",
    "recently_completed_todos.[].steps.[].completer",
    "recently_completed_todos.[].steps.[].completion.creator",
    "recently_completed_todos.[].steps.[].creator",
    "remaining_todos.[].assignees.[]",
    "remaining_todos.[].completion.creator",
    "remaining_todos.[].completion_subscribers.[]",
    "remaining_todos.[].creator",
    "remaining_todos.[].steps.[].assignees.[]",
    "remaining_todos.[].steps.[].completer",
    "remaining_todos.[].steps.[].completion.creator",
    "remaining_todos.[].steps.[].creator"
  ],
  "CreateTodolistGroup": [
    "creator",
    "groups.[].creator",
    "groups.[].recently_completed_todos.[].assignees.[]",
    "groups.[].recently_completed_todos.[].completion.creator",
    "groups.[].recently_completed_todos.[].completion_subscribers.[]",
    "groups.[].recently_completed_todos.[].creator",
    "groups.[].recently_completed_todos.[].steps.[].assignees.[]",
    "groups.[].recently_completed_todos.[].steps.[].completer",
    "groups.[].recently_completed_todos.[].steps.[].completion.creator",
    "groups.[].recently_completed_todos.[].steps.[].creator",
    "groups.[].remaining_todos.[].assignees.[]",
    "groups.[].remaining_todos.[].completion.creator",
    "groups.[].remaining_todos.[].completion_subscribers.[]",
    "groups.[].remaining_todos.[].creator",
    "groups.[].remaining_todos.[].steps.[].assignees.[]",
    "groups.[].remaining_todos.[].steps.[].completer",
    "groups.[].remaining_todos.[].steps.[].completion.creator",
    "groups.[].remaining_todos.[].steps.[].creator",
    "recently_completed_todos.[].assignees.[]",
    "recently_completed_todos.[].completion.creator",
    "recently_completed_todos.[].completion_subscribers.[]",
    "recently_completed_todos.[].creator",
    "recently_completed_todos.[].steps.[].assignees.[]",
    "recently_completed_todos.[].steps.[].completer",
    "recently_completed_todos.[].steps.[].completion.creator",
    "recently_completed_todos.[].steps.[].creator",
    "remaining_todos.[].assignees.[]",
    "remaining_todos.[].completion.creator",
    "remaining_todos.[].completion_subscribers.[]",
    "remaining_todos.[].creator",
    "remaining_todos.[].steps.[].assignees.[]",
    "remaining_todos.[].steps.[].completer",
    "remaining_todos.[].steps.[].completion.creator",
    "remaining_todos.[].steps.[].creator"
  ],
  "CreateTodosetTodo": [
    "assignees.[]",
    "completion.creator",
    "completion_subscribers.[]",
    "creator",
    "steps.[].assignees.[]",
    "steps.[].completer",
    "steps.[].completion.creator",
    "steps.[].creator"
  ],
  "CreateTool": [
    "creator"
  ],
  "CreateUpload": [
    "creator"
  ],
  "CreateUploadVersion": [
    "creator"
  ],
  "CreateVault": [
    "creator"
  ],
  "CreateWebhook": [
    "recent_deliveries.[].request.body.creator",
    "recent_deliveries.[].request.body.performed_by",
    "recent_deliveries.[].request.body.recording.creator"
  ],
  "CreateWormhole": [
    "creator"
  ],
  "DisableCardColumnOnHold": [
    "creator",
    "subscribers.[]"
  ],
  "EnableCardColumnOnHold": [
    "creator",
    "subscribers.[]"
  ],
  "GetAnswer": [
    "creator"
  ],
  "GetAnswersByPerson": [
    "[].creator"
  ],
  "GetAssignedTodos": [
    "person",
    "todos.[].assignees.[]",
    "todos.[].completion.creator",
    "todos.[].completion_subscribers.[]",
    "todos.[].creator",
    "todos.[].steps.[].assignees.[]",
    "todos.[].steps.[].completer",
    "todos.[].steps.[].completion.creator",
    "todos.[].steps.[].creator"
  ],
  "GetBoost": [
    "booster"
  ],
  "GetBubbleUps": [
    "[].creator",
    "[].participants.[]"
  ],
  "GetCampfire": [
    "creator"
  ],
  "GetCampfireLine": [
    "creator",
    "original.creator"
  ],
  "GetCard": [
    "assignees.[]",
    "completer",
    "completion.creator",
    "completion_subscribers.[]",
    "creator",
    "steps.[].assignees.[]",
    "steps.[].completer",
    "steps.[].completion.creator",
    "steps.[].creator"
  ],
  "GetCardColumn": [
    "creator",
    "subscribers.[]"
  ],
  "GetCardStep": [
    "assignees.[]",
    "completer",
    "completion.creator",
    "creator"
  ],
  "GetCardTable": [
    "creator",
    "lists.[].creator",
    "lists.[].subscribers.[]",
    "subscribers.[]",
    "wormholes.[].creator"
  ],
  "GetClientApproval": [
    "approver",
    "creator",
    "responses.[].creator"
  ],
  "GetClientCorrespondence": [
    "creator"
  ],
  "GetClientReply": [
    "creator"
  ],
  "GetCloudFile": [
    "creator"
  ],
  "GetComment": [
    "boosts.[].booster",
    "creator",
    "original.creator"
  ],
  "GetDocument": [
    "creator"
  ],
  "GetDoor": [
    "creator"
  ],
  "GetEverythingCheckins": [
    "[].creator"
  ],
  "GetEverythingComments": [
    "[].creator"
  ],
  "GetEverythingCompletedCards": [
    "[].cards.[].assignees.[]",
    "[].cards.[].completer",
    "[].cards.[].completion.creator",
    "[].cards.[].completion_subscribers.[]",
    "[].cards.[].creator",
    "[].cards.[].steps.[].assignees.[]",
    "[].cards.[].steps.[].completer",
    "[].cards.[].steps.[].completion.creator",
    "[].cards.[].steps.[].creator"
  ],
  "GetEverythingCompletedTodos": [
    "[].todos.[].assignees.[]",
    "[].todos.[].completion.creator",
    "[].todos.[].completion_subscribers.[]",
    "[].todos.[].creator",
    "[].todos.[].steps.[].assignees.[]",
    "[].todos.[].steps.[].completer",
    "[].todos.[].steps.[].completion.creator",
    "[].todos.[].steps.[].creator"
  ],
  "GetEverythingFiles": [
    "[].creator"
  ],
  "GetEverythingForwards": [
    "[].creator"
  ],
  "GetEverythingMessages": [
    "[].creator"
  ],
  "GetEverythingNoDueDateCards": [
    "[].cards.[].assignees.[]",
    "[].cards.[].completer",
    "[].cards.[].completion.creator",
    "[].cards.[].completion_subscribers.[]",
    "[].cards.[].creator",
    "[].cards.[].steps.[].assignees.[]",
    "[].cards.[].steps.[].completer",
    "[].cards.[].steps.[].completion.creator",
    "[].cards.[].steps.[].creator"
  ],
  "GetEverythingNoDueDateTodos": [
    "[].todos.[].assignees.[]",
    "[].todos.[].completion.creator",
    "[].todos.[].completion_subscribers.[]",
    "[].todos.[].creator",
    "[].todos.[].steps.[].assignees.[]",
    "[].todos.[].steps.[].completer",
    "[].todos.[].steps.[].completion.creator",
    "[].todos.[].steps.[].creator"
  ],
  "GetEverythingNotNowCards": [
    "[].cards.[].assignees.[]",
    "[].cards.[].completer",
    "[].cards.[].completion.creator",
    "[].cards.[].completion_subscribers.[]",
    "[].cards.[].creator",
    "[].cards.[].steps.[].assignees.[]",
    "[].cards.[].steps.[].completer",
    "[].cards.[].steps.[].completion.creator",
    "[].cards.[].steps.[].creator"
  ],
  "GetEverythingOpenCards": [
    "[].cards.[].assignees.[]",
    "[].cards.[].completer",
    "[].cards.[].completion.creator",
    "[].cards.[].completion_subscribers.[]",
    "[].cards.[].creator",
    "[].cards.[].steps.[].assignees.[]",
    "[].cards.[].steps.[].completer",
    "[].cards.[].steps.[].completion.creator",
    "[].cards.[].steps.[].creator"
  ],
  "GetEverythingOpenTodos": [
    "[].todos.[].assignees.[]",
    "[].todos.[].completion.creator",
    "[].todos.[].completion_subscribers.[]",
    "[].todos.[].creator",
    "[].todos.[].steps.[].assignees.[]",
    "[].todos.[].steps.[].completer",
    "[].todos.[].steps.[].completion.creator",
    "[].todos.[].steps.[].creator"
  ],
  "GetEverythingOverdueCards": [
    "[].assignees.[]",
    "[].completer",
    "[].completion.creator",
    "[].completion_subscribers.[]",
    "[].creator",
    "[].steps.[].assignees.[]",
    "[].steps.[].completer",
    "[].steps.[].completion.creator",
    "[].steps.[].creator"
  ],
  "GetEverythingOverdueTodos": [
    "[].assignees.[]",
    "[].completion.creator",
    "[].completion_subscribers.[]",
    "[].creator",
    "[].steps.[].assignees.[]",
    "[].steps.[].completer",
    "[].steps.[].completion.creator",
    "[].steps.[].creator"
  ],
  "GetEverythingUnassignedCards": [
    "[].cards.[].assignees.[]",
    "[].cards.[].completer",
    "[].cards.[].completion.creator",
    "[].cards.[].completion_subscribers.[]",
    "[].cards.[].creator",
    "[].cards.[].steps.[].assignees.[]",
    "[].cards.[].steps.[].completer",
    "[].cards.[].steps.[].completion.creator",
    "[].cards.[].steps.[].creator"
  ],
  "GetEverythingUnassignedTodos": [
    "[].todos.[].assignees.[]",
    "[].todos.[].completion.creator",
    "[].todos.[].completion_subscribers.[]",
    "[].todos.[].creator",
    "[].todos.[].steps.[].assignees.[]",
    "[].todos.[].steps.[].completer",
    "[].todos.[].steps.[].completion.creator",
    "[].todos.[].steps.[].creator"
  ],
  "GetForward": [
    "creator"
  ],
  "GetForwardReply": [
    "creator"
  ],
  "GetGaugeNeedle": [
    "creator"
  ],
  "GetGoogleDocument": [
    "creator"
  ],
  "GetHillChartVersion": [
    "creator"
  ],
  "GetInbox": [
    "creator"
  ],
  "GetMatchingPingGroups": [
    "matches.[].people.[]"
  ],
  "GetMessage": [
    "creator"
  ],
  "GetMessageBoard": [
    "creator"
  ],
  "GetMyNotifications": [
    "bubble_ups.[].creator",
    "bubble_ups.[].participants.[]",
    "memories.[].creator",
    "memories.[].participants.[]",
    "reads.[].creator",
    "reads.[].participants.[]",
    "scheduled_bubble_ups.[].creator",
    "scheduled_bubble_ups.[].participants.[]",
    "unreads.[].creator",
    "unreads.[].participants.[]"
  ],
  "GetMyProfile": [
    "$"
  ],
  "GetNavigationPings": [
    "recents.[].people.[]",
    "recents.[].text_excerpt_author",
    "unreads.[].people.[]",
    "unreads.[].text_excerpt_author"
  ],
  "GetOverdueTodos": [
    "over_a_month_late.[].assignees.[]",
    "over_a_month_late.[].completion.creator",
    "over_a_month_late.[].completion_subscribers.[]",
    "over_a_month_late.[].creator",
    "over_a_month_late.[].steps.[].assignees.[]",
    "over_a_month_late.[].steps.[].completer",
    "over_a_month_late.[].steps.[].completion.creator",
    "over_a_month_late.[].steps.[].creator",
    "over_a_week_late.[].assignees.[]",
    "over_a_week_late.[].completion.creator",
    "over_a_week_late.[].completion_subscribers.[]",
    "over_a_week_late.[].creator",
    "over_a_week_late.[].steps.[].assignees.[]",
    "over_a_week_late.[].steps.[].completer",
    "over_a_week_late.[].steps.[].completion.creator",
    "over_a_week_late.[].steps.[].creator",
    "over_three_months_late.[].assignees.[]",
    "over_three_months_late.[].completion.creator",
    "over_three_months_late.[].completion_subscribers.[]",
    "over_three_months_late.[].creator",
    "over_three_months_late.[].steps.[].assignees.[]",
    "over_three_months_late.[].steps.[].completer",
    "over_three_months_late.[].steps.[].completion.creator",
    "over_three_months_late.[].steps.[].creator",
    "under_a_week_late.[].assignees.[]",
    "under_a_week_late.[].completion.creator",
    "under_a_week_late.[].completion_subscribers.[]",
    "under_a_week_late.[].creator",
    "under_a_week_late.[].steps.[].assignees.[]",
    "under_a_week_late.[].steps.[].completer",
    "under_a_week_late.[].steps.[].completion.creator",
    "under_a_week_late.[].steps.[].creator"
  ],
  "GetPerson": [
    "$"
  ],
  "GetPersonProgress": [
    "events.[].attachments.[].creator",
    "events.[].creator",
    "person"
  ],
  "GetPing": [
    "people.[]"
  ],
  "GetProgressReport": [
    "[].attachments.[].creator",
    "[].creator"
  ],
  "GetProjectTimeline": [
    "[].attachments.[].creator",
    "[].creator"
  ],
  "GetProjectTimesheet": [
    "[].creator",
    "[].person"
  ],
  "GetQuestion": [
    "creator"
  ],
  "GetQuestionReminders": [
    "[].question.creator"
  ],
  "GetQuestionnaire": [
    "creator"
  ],
  "GetRecording": [
    "creator"
  ],
  "GetRecordingTimesheet": [
    "[].creator",
    "[].person"
  ],
  "GetSchedule": [
    "creator"
  ],
  "GetScheduleEntry": [
    "creator",
    "participants.[]"
  ],
  "GetScheduleEntryOccurrence": [
    "creator",
    "participants.[]"
  ],
  "GetSubscription": [
    "subscribers.[]"
  ],
  "GetSubtask": [
    "assignees.[]",
    "completer",
    "completion.creator",
    "creator"
  ],
  "GetTemplateLibraryCardTables": [
    "card_tables.[].creator"
  ],
  "GetTemplateLibraryCopy": [
    "destination_card_table.creator",
    "destination_card_table.lists.[].creator",
    "destination_card_table.lists.[].subscribers.[]",
    "destination_card_table.subscribers.[]",
    "destination_card_table.wormholes.[].creator",
    "destination_todolist.creator",
    "destination_todolist.groups.[].creator",
    "destination_todolist.groups.[].recently_completed_todos.[].assignees.[]",
    "destination_todolist.groups.[].recently_completed_todos.[].completion.creator",
    "destination_todolist.groups.[].recently_completed_todos.[].completion_subscribers.[]",
    "destination_todolist.groups.[].recently_completed_todos.[].creator",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].assignees.[]",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].completer",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].completion.creator",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].creator",
    "destination_todolist.groups.[].remaining_todos.[].assignees.[]",
    "destination_todolist.groups.[].remaining_todos.[].completion.creator",
    "destination_todolist.groups.[].remaining_todos.[].completion_subscribers.[]",
    "destination_todolist.groups.[].remaining_todos.[].creator",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].assignees.[]",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].completer",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].completion.creator",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].creator",
    "destination_todolist.recently_completed_todos.[].assignees.[]",
    "destination_todolist.recently_completed_todos.[].completion.creator",
    "destination_todolist.recently_completed_todos.[].completion_subscribers.[]",
    "destination_todolist.recently_completed_todos.[].creator",
    "destination_todolist.recently_completed_todos.[].steps.[].assignees.[]",
    "destination_todolist.recently_completed_todos.[].steps.[].completer",
    "destination_todolist.recently_completed_todos.[].steps.[].completion.creator",
    "destination_todolist.recently_completed_todos.[].steps.[].creator",
    "destination_todolist.remaining_todos.[].assignees.[]",
    "destination_todolist.remaining_todos.[].completion.creator",
    "destination_todolist.remaining_todos.[].completion_subscribers.[]",
    "destination_todolist.remaining_todos.[].creator",
    "destination_todolist.remaining_todos.[].steps.[].assignees.[]",
    "destination_todolist.remaining_todos.[].steps.[].completer",
    "destination_todolist.remaining_todos.[].steps.[].completion.creator",
    "destination_todolist.remaining_todos.[].steps.[].creator"
  ],
  "GetTemplateLibraryTodolists": [
    "todolists.[].creator",
    "todolists.[].groups.[].creator",
    "todolists.[].groups.[].recently_completed_todos.[].assignees.[]",
    "todolists.[].groups.[].recently_completed_todos.[].completion.creator",
    "todolists.[].groups.[].recently_completed_todos.[].completion_subscribers.[]",
    "todolists.[].groups.[].recently_completed_todos.[].creator",
    "todolists.[].groups.[].recently_completed_todos.[].steps.[].assignees.[]",
    "todolists.[].groups.[].recently_completed_todos.[].steps.[].completer",
    "todolists.[].groups.[].recently_completed_todos.[].steps.[].completion.creator",
    "todolists.[].groups.[].recently_completed_todos.[].steps.[].creator",
    "todolists.[].groups.[].remaining_todos.[].assignees.[]",
    "todolists.[].groups.[].remaining_todos.[].completion.creator",
    "todolists.[].groups.[].remaining_todos.[].completion_subscribers.[]",
    "todolists.[].groups.[].remaining_todos.[].creator",
    "todolists.[].groups.[].remaining_todos.[].steps.[].assignees.[]",
    "todolists.[].groups.[].remaining_todos.[].steps.[].completer",
    "todolists.[].groups.[].remaining_todos.[].steps.[].completion.creator",
    "todolists.[].groups.[].remaining_todos.[].steps.[].creator",
    "todolists.[].recently_completed_todos.[].assignees.[]",
    "todolists.[].recently_completed_todos.[].completion.creator",
    "todolists.[].recently_completed_todos.[].completion_subscribers.[]",
    "todolists.[].recently_completed_todos.[].creator",
    "todolists.[].recently_completed_todos.[].steps.[].assignees.[]",
    "todolists.[].recently_completed_todos.[].steps.[].completer",
    "todolists.[].recently_completed_todos.[].steps.[].completion.creator",
    "todolists.[].recently_completed_todos.[].steps.[].creator",
    "todolists.[].remaining_todos.[].assignees.[]",
    "todolists.[].remaining_todos.[].completion.creator",
    "todolists.[].remaining_todos.[].completion_subscribers.[]",
    "todolists.[].remaining_todos.[].creator",
    "todolists.[].remaining_todos.[].steps.[].assignees.[]",
    "todolists.[].remaining_todos.[].steps.[].completer",
    "todolists.[].remaining_todos.[].steps.[].completion.creator",
    "todolists.[].remaining_todos.[].steps.[].creator"
  ],
  "GetTemplatification": [
    "destination_card_table.creator",
    "destination_card_table.lists.[].creator",
    "destination_card_table.lists.[].subscribers.[]",
    "destination_card_table.subscribers.[]",
    "destination_card_table.wormholes.[].creator",
    "destination_todolist.creator",
    "destination_todolist.groups.[].creator",
    "destination_todolist.groups.[].recently_completed_todos.[].assignees.[]",
    "destination_todolist.groups.[].recently_completed_todos.[].completion.creator",
    "destination_todolist.groups.[].recently_completed_todos.[].completion_subscribers.[]",
    "destination_todolist.groups.[].recently_completed_todos.[].creator",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].assignees.[]",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].completer",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].completion.creator",
    "destination_todolist.groups.[].recently_completed_todos.[].steps.[].creator",
    "destination_todolist.groups.[].remaining_todos.[].assignees.[]",
    "destination_todolist.groups.[].remaining_todos.[].completion.creator",
    "destination_todolist.groups.[].remaining_todos.[].completion_subscribers.[]",
    "destination_todolist.groups.[].remaining_todos.[].creator",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].assignees.[]",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].completer",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].completion.creator",
    "destination_todolist.groups.[].remaining_todos.[].steps.[].creator",
    "destination_todolist.recently_completed_todos.[].assignees.[]",
    "destination_todolist.recently_completed_todos.[].completion.creator",
    "destination_todolist.recently_completed_todos.[].completion_subscribers.[]",
    "destination_todolist.recently_completed_todos.[].creator",
    "destination_todolist.recently_completed_todos.[].steps.[].assignees.[]",
    "destination_todolist.recently_completed_todos.[].steps.[].completer",
    "destination_todolist.recently_completed_todos.[].steps.[].completion.creator",
    "destination_todolist.recently_completed_todos.[].steps.[].creator",
    "destination_todolist.remaining_todos.[].assignees.[]",
    "destination_todolist.remaining_todos.[].completion.creator",
    "destination_todolist.remaining_todos.[].completion_subscribers.[]",
    "destination_todolist.remaining_todos.[].creator",
    "destination_todolist.remaining_todos.[].steps.[].assignees.[]",
    "destination_todolist.remaining_todos.[].steps.[].completer",
    "destination_todolist.remaining_todos.[].steps.[].completion.creator",
    "destination_todolist.remaining_todos.[].steps.[].creator"
  ],
  "GetTimesheetEntry": [
    "creator",
    "person"
  ],
  "GetTimesheetReport": [
    "[].creator",
    "[].person"
  ],
  "GetTodo": [
    "assignees.[]",
    "completion.creator",
    "completion_subscribers.[]",
    "creator",
    "steps.[].assignees.[]",
    "steps.[].completer",
    "steps.[].completion.creator",
    "steps.[].creator"
  ],
  "GetTodolistOrGroup": [
    "creator",
    "groups.[].creator",
    "groups.[].recently_completed_todos.[].assignees.[]",
    "groups.[].recently_completed_todos.[].completion.creator",
    "groups.[].recently_completed_todos.[].completion_subscribers.[]",
    "groups.[].recently_completed_todos.[].creator",
    "groups.[].recently_completed_todos.[].steps.[].assignees.[]",
    "groups.[].recently_completed_todos.[].steps.[].completer",
    "groups.[].recently_completed_todos.[].steps.[].completion.creator",
    "groups.[].recently_completed_todos.[].steps.[].creator",
    "groups.[].remaining_todos.[].assignees.[]",
    "groups.[].remaining_todos.[].completion.creator",
    "groups.[].remaining_todos.[].completion_subscribers.[]",
    "groups.[].remaining_todos.[].creator",
    "groups.[].remaining_todos.[].steps.[].assignees.[]",
    "groups.[].remaining_todos.[].steps.[].completer",
    "groups.[].remaining_todos.[].steps.[].completion.creator",
    "groups.[].remaining_todos.[].steps.[].creator",
    "recently_completed_todos.[].assignees.[]",
    "recently_completed_todos.[].completion.creator",
    "recently_completed_todos.[].completion_subscribers.[]",
    "recently_completed_todos.[].creator",
    "recently_completed_todos.[].steps.[].assignees.[]",
    "recently_completed_todos.[].steps.[].completer",
    "recently_completed_todos.[].steps.[].completion.creator",
    "recently_completed_todos.[].steps.[].creator",
    "remaining_todos.[].assignees.[]",
    "remaining_todos.[].completion.creator",
    "remaining_todos.[].completion_subscribers.[]",
    "remaining_todos.[].creator",
    "remaining_todos.[].steps.[].assignees.[]",
    "remaining_todos.[].steps.[].completer",
    "remaining_todos.[].steps.[].completion.creator",
    "remaining_todos.[].steps.[].creator"
  ],
  "GetTodoset": [
    "creator"
  ],
  "GetTool": [
    "creator"
  ],
  "GetUpload": [
    "creator"
  ],
  "GetVault": [
    "creator"
  ],
  "GetWebhook": [
    "recent_deliveries.[].request.body.creator",
    "recent_deliveries.[].request.body.performed_by",
    "recent_deliveries.[].request.body.recording.creator"
  ],
  "ListAnswers": [
    "[].creator"
  ],
  "ListAssignablePeople": [
    "[]"
  ],
  "ListBacklinks": [
    "[].creator"
  ],
  "ListCampfireLines": [
    "[].creator",
    "[].original.creator"
  ],
  "ListCampfireUploads": [
    "[].creator",
    "[].original.creator"
  ],
  "ListCampfires": [
    "[].creator"
  ],
  "ListCards": [
    "[].assignees.[]",
    "[].completer",
    "[].completion.creator",
    "[].completion_subscribers.[]",
    "[].creator",
    "[].steps.[].assignees.[]",
    "[].steps.[].completer",
    "[].steps.[].completion.creator",
    "[].steps.[].creator"
  ],
  "ListClientApprovals": [
    "[].approver",
    "[].creator",
    "[].responses.[].creator"
  ],
  "ListClientCorrespondences": [
    "[].creator"
  ],
  "ListClientReplies": [
    "[].creator"
  ],
  "ListCloudFiles": [
    "[].creator"
  ],
  "ListComments": [
    "[].boosts.[].booster",
    "[].creator",
    "[].original.creator"
  ],
  "ListDocuments": [
    "[].creator"
  ],
  "ListDoors": [
    "[].creator"
  ],
  "ListEventBoosts": [
    "[].booster"
  ],
  "ListEvents": [
    "[].creator",
    "[].performed_by"
  ],
  "ListForwardReplies": [
    "[].creator"
  ],
  "ListForwards": [
    "[].creator"
  ],
  "ListGaugeNeedles": [
    "[].creator"
  ],
  "ListGauges": [
    "[].creator"
  ],
  "ListGoogleDocuments": [
    "[].creator"
  ],
  "ListHillChartVersions": [
    "[].creator"
  ],
  "ListMessages": [
    "[].creator"
  ],
  "ListMyBookmarks": [
    "[].recording.creator"
  ],
  "ListPeople": [
    "[]"
  ],
  "ListPingablePeople": [
    "[]"
  ],
  "ListPings": [
    "[].people.[]"
  ],
  "ListProjectPeople": [
    "[]"
  ],
  "ListQuestionAnswerers": [
    "[]"
  ],
  "ListQuestions": [
    "[].creator"
  ],
  "ListRecordingBoosts": [
    "[].booster"
  ],
  "ListRecordings": [
    "[].creator"
  ],
  "ListScheduleEntries": [
    "[].creator",
    "[].participants.[]"
  ],
  "ListSubtasks": [
    "[].assignees.[]",
    "[].completer",
    "[].completion.creator",
    "[].creator"
  ],
  "ListTodolistGroups": [
    "[].creator",
    "[].groups.[].creator",
    "[].groups.[].recently_completed_todos.[].assignees.[]",
    "[].groups.[].recently_completed_todos.[].completion.creator",
    "[].groups.[].recently_completed_todos.[].completion_subscribers.[]",
    "[].groups.[].recently_completed_todos.[].creator",
    "[].groups.[].recently_completed_todos.[].steps.[].assignees.[]",
    "[].groups.[].recently_completed_todos.[].steps.[].completer",
    "[].groups.[].recently_completed_todos.[].steps.[].completion.creator",
    "[].groups.[].recently_completed_todos.[].steps.[].creator",
    "[].groups.[].remaining_todos.[].assignees.[]",
    "[].groups.[].remaining_todos.[].completion.creator",
    "[].groups.[].remaining_todos.[].completion_subscribers.[]",
    "[].groups.[].remaining_todos.[].creator",
    "[].groups.[].remaining_todos.[].steps.[].assignees.[]",
    "[].groups.[].remaining_todos.[].steps.[].completer",
    "[].groups.[].remaining_todos.[].steps.[].completion.creator",
    "[].groups.[].remaining_todos.[].steps.[].creator",
    "[].recently_completed_todos.[].assignees.[]",
    "[].recently_completed_todos.[].completion.creator",
    "[].recently_completed_todos.[].completion_subscribers.[]",
    "[].recently_completed_todos.[].creator",
    "[].recently_completed_todos.[].steps.[].assignees.[]",
    "[].recently_completed_todos.[].steps.[].completer",
    "[].recently_completed_todos.[].steps.[].completion.creator",
    "[].recently_completed_todos.[].steps.[].creator",
    "[].remaining_todos.[].assignees.[]",
    "[].remaining_todos.[].completion.creator",
    "[].remaining_todos.[].completion_subscribers.[]",
    "[].remaining_todos.[].creator",
    "[].remaining_todos.[].steps.[].assignees.[]",
    "[].remaining_todos.[].steps.[].completer",
    "[].remaining_todos.[].steps.[].completion.creator",
    "[].remaining_todos.[].steps.[].creator"
  ],
  "ListTodolists": [
    "[].creator",
    "[].groups.[].creator",
    "[].groups.[].recently_completed_todos.[].assignees.[]",
    "[].groups.[].recently_completed_todos.[].completion.creator",
    "[].groups.[].recently_completed_todos.[].completion_subscribers.[]",
    "[].groups.[].recently_completed_todos.[].creator",
    "[].groups.[].recently_completed_todos.[].steps.[].assignees.[]",
    "[].groups.[].recently_completed_todos.[].steps.[].completer",
    "[].groups.[].recently_completed_todos.[].steps.[].completion.creator",
    "[].groups.[].recently_completed_todos.[].steps.[].creator",
    "[].groups.[].remaining_todos.[].assignees.[]",
    "[].groups.[].remaining_todos.[].completion.creator",
    "[].groups.[].remaining_todos.[].completion_subscribers.[]",
    "[].groups.[].remaining_todos.[].creator",
    "[].groups.[].remaining_todos.[].steps.[].assignees.[]",
    "[].groups.[].remaining_todos.[].steps.[].completer",
    "[].groups.[].remaining_todos.[].steps.[].completion.creator",
    "[].groups.[].remaining_todos.[].steps.[].creator",
    "[].recently_completed_todos.[].assignees.[]",
    "[].recently_completed_todos.[].completion.creator",
    "[].recently_completed_todos.[].completion_subscribers.[]",
    "[].recently_completed_todos.[].creator",
    "[].recently_completed_todos.[].steps.[].assignees.[]",
    "[].recently_completed_todos.[].steps.[].completer",
    "[].recently_completed_todos.[].steps.[].completion.creator",
    "[].recently_completed_todos.[].steps.[].creator",
    "[].remaining_todos.[].assignees.[]",
    "[].remaining_todos.[].completion.creator",
    "[].remaining_todos.[].completion_subscribers.[]",
    "[].remaining_todos.[].creator",
    "[].remaining_todos.[].steps.[].assignees.[]",
    "[].remaining_todos.[].steps.[].completer",
    "[].remaining_todos.[].steps.[].completion.creator",
    "[].remaining_todos.[].steps.[].creator"
  ],
  "ListTodos": [
    "[].assignees.[]",
    "[].completion.creator",
    "[].completion_subscribers.[]",
    "[].creator",
    "[].steps.[].assignees.[]",
    "[].steps.[].completer",
    "[].steps.[].completion.creator",
    "[].steps.[].creator"
  ],
  "ListTodosetTodos": [
    "[].assignees.[]",
    "[].completion.creator",
    "[].completion_subscribers.[]",
    "[].creator",
    "[].steps.[].assignees.[]",
    "[].steps.[].completer",
    "[].steps.[].completion.creator",
    "[].steps.[].creator"
  ],
  "ListUploadVersions": [
    "[].creator"
  ],
  "ListUploads": [
    "[].creator"
  ],
  "ListVaults": [
    "[].creator"
  ],
  "ListWebhooks": [
    "[].recent_deliveries.[].request.body.creator",
    "[].recent_deliveries.[].request.body.performed_by",
    "[].recent_deliveries.[].request.body.recording.creator"
  ],
  "ReplaceDocument": [
    "creator"
  ],
  "ReplaceScheduleEntry": [
    "creator",
    "participants.[]"
  ],
  "ReplaceScheduleEntryOccurrence": [
    "creator",
    "participants.[]"
  ],
  "ReplaceTodo": [
    "assignees.[]",
    "completion.creator",
    "completion_subscribers.[]",
    "creator",
    "steps.[].assignees.[]",
    "steps.[].completer",
    "steps.[].completion.creator",
    "steps.[].creator"
  ],
  "Search": [
    "[].creator",
    "[].original.creator",
    "[].subscribers.[]"
  ],
  "SetCardColumnColor": [
    "creator",
    "subscribers.[]"
  ],
  "SetCardStepCompletion": [
    "assignees.[]",
    "completer",
    "completion.creator",
    "creator"
  ],
  "SetClientVisibility": [
    "creator"
  ],
  "SpotlightRecording": [
    "creator"
  ],
  "Subscribe": [
    "subscribers.[]"
  ],
  "UpdateBoost": [
    "booster"
  ],
  "UpdateCampfireLine": [
    "creator",
    "original.creator"
  ],
  "UpdateCard": [
    "assignees.[]",
    "completer",
    "completion.creator",
    "completion_subscribers.[]",
    "creator",
    "steps.[].assignees.[]",
    "steps.[].completer",
    "steps.[].completion.creator",
    "steps.[].creator"
  ],
  "UpdateCardColumn": [
    "creator",
    "subscribers.[]"
  ],
  "UpdateCardStep": [
    "assignees.[]",
    "completer",
    "completion.creator",
    "creator"
  ],
  "UpdateCloudFile": [
    "creator"
  ],
  "UpdateComment": [
    "boosts.[].booster",
    "creator",
    "original.creator"
  ],
  "UpdateDoor": [
    "creator"
  ],
  "UpdateGaugeNeedle": [
    "creator"
  ],
  "UpdateGoogleDocument": [
    "creator"
  ],
  "UpdateMessage": [
    "creator"
  ],
  "UpdateProjectAccess": [
    "granted.[]",
    "revoked.[]"
  ],
  "UpdateProjectClientAccess": [
    "granted.[]",
    "revoked.[]"
  ],
  "UpdateQuestion": [
    "creator"
  ],
  "UpdateScheduleSettings": [
    "creator"
  ],
  "UpdateSubscription": [
    "subscribers.[]"
  ],
  "UpdateSubtask": [
    "assignees.[]",
    "completer",
    "completion.creator",
    "creator"
  ],
  "UpdateTimesheetEntry": [
    "creator",
    "person"
  ],
  "UpdateTodolistGroup": [
    "creator",
    "groups.[].creator",
    "groups.[].recently_completed_todos.[].assignees.[]",
    "groups.[].recently_completed_todos.[].completion.creator",
    "groups.[].recently_completed_todos.[].completion_subscribers.[]",
    "groups.[].recently_completed_todos.[].creator",
    "groups.[].recently_completed_todos.[].steps.[].assignees.[]",
    "groups.[].recently_completed_todos.[].steps.[].completer",
    "groups.[].recently_completed_todos.[].steps.[].completion.creator",
    "groups.[].recently_completed_todos.[].steps.[].creator",
    "groups.[].remaining_todos.[].assignees.[]",
    "groups.[].remaining_todos.[].completion.creator",
    "groups.[].remaining_todos.[].completion_subscribers.[]",
    "groups.[].remaining_todos.[].creator",
    "groups.[].remaining_todos.[].steps.[].assignees.[]",
    "groups.[].remaining_todos.[].steps.[].completer",
    "groups.[].remaining_todos.[].steps.[].completion.creator",
    "groups.[].remaining_todos.[].steps.[].creator",
    "recently_completed_todos.[].assignees.[]",
    "recently_completed_todos.[].completion.creator",
    "recently_completed_todos.[].completion_subscribers.[]",
    "recently_completed_todos.[].creator",
    "recently_completed_todos.[].steps.[].assignees.[]",
    "recently_completed_todos.[].steps.[].completer",
    "recently_completed_todos.[].steps.[].completion.creator",
    "recently_completed_todos.[].steps.[].creator",
    "remaining_todos.[].assignees.[]",
    "remaining_todos.[].completion.creator",
    "remaining_todos.[].completion_subscribers.[]",
    "remaining_todos.[].creator",
    "remaining_todos.[].steps.[].assignees.[]",
    "remaining_todos.[].steps.[].completer",
    "remaining_todos.[].steps.[].completion.creator",
    "remaining_todos.[].steps.[].creator"
  ],
  "UpdateTodolistOrGroup": [
    "creator",
    "groups.[].creator",
    "groups.[].recently_completed_todos.[].assignees.[]",
    "groups.[].recently_completed_todos.[].completion.creator",
    "groups.[].recently_completed_todos.[].completion_subscribers.[]",
    "groups.[].recently_completed_todos.[].creator",
    "groups.[].recently_completed_todos.[].steps.[].assignees.[]",
    "groups.[].recently_completed_todos.[].steps.[].completer",
    "groups.[].recently_completed_todos.[].steps.[].completion.creator",
    "groups.[].recently_completed_todos.[].steps.[].creator",
    "groups.[].remaining_todos.[].assignees.[]",
    "groups.[].remaining_todos.[].completion.creator",
    "groups.[].remaining_todos.[].completion_subscribers.[]",
    "groups.[].remaining_todos.[].creator",
    "groups.[].remaining_todos.[].steps.[].assignees.[]",
    "groups.[].remaining_todos.[].steps.[].completer",
    "groups.[].remaining_todos.[].steps.[].completion.creator",
    "groups.[].remaining_todos.[].steps.[].creator",
    "recently_completed_todos.[].assignees.[]",
    "recently_completed_todos.[].completion.creator",
    "recently_completed_todos.[].completion_subscribers.[]",
    "recently_completed_todos.[].creator",
    "recently_completed_todos.[].steps.[].assignees.[]",
    "recently_completed_todos.[].steps.[].completer",
    "recently_completed_todos.[].steps.[].completion.creator",
    "recently_completed_todos.[].steps.[].creator",
    "remaining_todos.[].assignees.[]",
    "remaining_todos.[].completion.creator",
    "remaining_todos.[].completion_subscribers.[]",
    "remaining_todos.[].creator",
    "remaining_todos.[].steps.[].assignees.[]",
    "remaining_todos.[].steps.[].completer",
    "remaining_todos.[].steps.[].completion.creator",
    "remaining_todos.[].steps.[].creator"
  ],
  "UpdateTool": [
    "creator"
  ],
  "UpdateUpload": [
    "creator"
  ],
  "UpdateVault": [
    "creator"
  ],
  "UpdateWebhook": [
    "recent_deliveries.[].request.body.creator",
    "recent_deliveries.[].request.body.performed_by",
    "recent_deliveries.[].request.body.recording.creator"
  ],
  "UpdateWormhole": [
    "creator"
  ]
};

