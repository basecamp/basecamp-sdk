import Foundation
import XCTest

@testable import Basecamp
@testable import BasecampSDKCore

/// Where the one-pass person decode reaches, against where the body rewrite did.
///
/// `BaseService` used to run `normalizePersonIds` over every body before the
/// typed decode, so a sentinel id was rewritten on ANY object carrying
/// `personable_type`, whatever type it decoded into. Now only the generated
/// `Person` labels it (`KeyedDecodingContainer.decodePersonID`). This decodes
/// every response body the repo holds — every `spec/fixtures` file and every
/// `conformance/tests` mock body — into every generated model, both ways: the
/// old pipeline (normalize, then decode) and the new one (decode). The outcomes
/// must be equal: both fail, or both succeed with equal values.
///
/// No body in the corpus carries a sentinel id, so on the bodies as written the
/// normalizer changes nothing and that comparison only shows nothing else moved.
/// The seeded pass tests reach: for each object carrying `personable_type`, one
/// at a time, its id becomes `"basecamp"`, and the body is compared again in
/// every type it decodes into. Where they differ, the seeded object is followed
/// down the OpenAPI schema to what it decodes as: a `Person` must never differ;
/// anything else whose id the reference reads as a strict `int64`, or a
/// free-form member, is the narrowing SPEC.md "Person Ids Off the Wire" describes.
final class PersonIdReachDifferentialTests: XCTestCase {

    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    /// Swift type name to schema name, for the Swift-only renames.
    private static let swiftRenamed: [String: String] = [
        "BasecampCalendar": "Calendar",
        "BasecampNotification": "Notification",
    ]

    /// Every generated model; `testTheModelListIsEveryGeneratedModel` keeps it whole.
    private static let types: [(String, any Decodable.Type)] = [
        ("Account", Basecamp.Account.self),
        ("AccountLimits", Basecamp.AccountLimits.self),
        ("AccountLogo", Basecamp.AccountLogo.self),
        ("AssignCardRequest", Basecamp.AssignCardRequest.self),
        ("AccountSettings", Basecamp.AccountSettings.self),
        ("AccountSubscription", Basecamp.AccountSubscription.self),
        ("AdmissionsPolicy", Basecamp.AdmissionsPolicy.self),
        ("Answer", Basecamp.Answer.self),
        ("BasecampCalendar", Basecamp.BasecampCalendar.self),
        ("BasecampNotification", Basecamp.BasecampNotification.self),
        ("Bookmark", Basecamp.Bookmark.self),
        ("BookmarkStatus", Basecamp.BookmarkStatus.self),
        ("Boost", Basecamp.Boost.self),
        ("BubbleUpStatus", Basecamp.BubbleUpStatus.self),
        ("BucketCardsGroup", Basecamp.BucketCardsGroup.self),
        ("BucketTodosGroup", Basecamp.BucketTodosGroup.self),
        ("CalendarAttributes", Basecamp.CalendarAttributes.self),
        ("Campfire", Basecamp.Campfire.self),
        ("CampfireLine", Basecamp.CampfireLine.self),
        ("CampfireLineAttachment", Basecamp.CampfireLineAttachment.self),
        ("CampfireLineOriginal", Basecamp.CampfireLineOriginal.self),
        ("CommentOriginal", Basecamp.CommentOriginal.self),
        ("Card", Basecamp.Card.self),
        ("CardColumn", Basecamp.CardColumn.self),
        ("CardColumnOnHold", Basecamp.CardColumnOnHold.self),
        ("CardTable", Basecamp.CardTable.self),
        ("Chatbot", Basecamp.Chatbot.self),
        ("ClientApproval", Basecamp.ClientApproval.self),
        ("ClientApprovalResponse", Basecamp.ClientApprovalResponse.self),
        ("ClientCompany", Basecamp.ClientCompany.self),
        ("ClientCorrespondence", Basecamp.ClientCorrespondence.self),
        ("ClientReply", Basecamp.ClientReply.self),
        ("ClientSide", Basecamp.ClientSide.self),
        ("CloudFile", Basecamp.CloudFile.self),
        ("CloudFileService", Basecamp.CloudFileService.self),
        ("Comment", Basecamp.Comment.self),
        ("CopyRecordingRequest", Basecamp.CopyRecordingRequest.self),
        ("CreateAttachmentResponseContent", Basecamp.CreateAttachmentResponseContent.self),
        ("CreateBubbleUpRequest", Basecamp.CreateBubbleUpRequest.self),
        ("CreateCampfireLineRequest", Basecamp.CreateCampfireLineRequest.self),
        ("CreateCardColumnRequest", Basecamp.CreateCardColumnRequest.self),
        ("CreateCardRequest", Basecamp.CreateCardRequest.self),
        ("CreateCardStepRequest", Basecamp.CreateCardStepRequest.self),
        ("CreateChatbotRequest", Basecamp.CreateChatbotRequest.self),
        ("CreateClientRequest", Basecamp.CreateClientRequest.self),
        ("CreateCloudFileRequest", Basecamp.CreateCloudFileRequest.self),
        ("CreateCommentRequest", Basecamp.CreateCommentRequest.self),
        ("CreateDeviceRequest", Basecamp.CreateDeviceRequest.self),
        ("CreateDirectUploadRequest", Basecamp.CreateDirectUploadRequest.self),
        ("CreateDirectUploadResponseContent", Basecamp.CreateDirectUploadResponseContent.self),
        ("CreateDocumentRequest", Basecamp.CreateDocumentRequest.self),
        ("CreateDoorPayload", Basecamp.CreateDoorPayload.self),
        ("CreateDoorRequest", Basecamp.CreateDoorRequest.self),
        ("CreateEmbedRequest", Basecamp.CreateEmbedRequest.self),
        ("CreateEventBoostRequest", Basecamp.CreateEventBoostRequest.self),
        ("CreateFolderRequest", Basecamp.CreateFolderRequest.self),
        ("CreateGaugeNeedleRequest", Basecamp.CreateGaugeNeedleRequest.self),
        ("CreateGoogleDocumentRequest", Basecamp.CreateGoogleDocumentRequest.self),
        ("CreateHillChartVersionRequest", Basecamp.CreateHillChartVersionRequest.self),
        ("CreateLineupMarkerRequest", Basecamp.CreateLineupMarkerRequest.self),
        ("CreateLinkPreviewRequest", Basecamp.CreateLinkPreviewRequest.self),
        ("CreateMessageRequest", Basecamp.CreateMessageRequest.self),
        ("CreateMessageTypeRequest", Basecamp.CreateMessageTypeRequest.self),
        ("CreatePersonRequest", Basecamp.CreatePersonRequest.self),
        ("CreatePingRequest", Basecamp.CreatePingRequest.self),
        ("CreateProjectFromTemplateRequest", Basecamp.CreateProjectFromTemplateRequest.self),
        ("CreateProjectRequest", Basecamp.CreateProjectRequest.self),
        ("CreateQuestionRequest", Basecamp.CreateQuestionRequest.self),
        ("CreateRecordingBoostRequest", Basecamp.CreateRecordingBoostRequest.self),
        ("CreateReplyRequest", Basecamp.CreateReplyRequest.self),
        ("CreateScheduleEntryRequest", Basecamp.CreateScheduleEntryRequest.self),
        ("CreateStreamTicketResponseContent", Basecamp.CreateStreamTicketResponseContent.self),
        ("CreateSubtaskRequest", Basecamp.CreateSubtaskRequest.self),
        ("CreateTemplateLibraryCardTableRequest", Basecamp.CreateTemplateLibraryCardTableRequest.self),
        ("CreateTemplateLibraryCopyRequest", Basecamp.CreateTemplateLibraryCopyRequest.self),
        ("CreateTemplateLibraryTodolistRequest", Basecamp.CreateTemplateLibraryTodolistRequest.self),
        ("CreateTemplateRequest", Basecamp.CreateTemplateRequest.self),
        ("CreateTemplatificationRequest", Basecamp.CreateTemplatificationRequest.self),
        ("CreateTimesheetEntryRequest", Basecamp.CreateTimesheetEntryRequest.self),
        ("CreateTodoRequest", Basecamp.CreateTodoRequest.self),
        ("CreateTodolistGroupRequest", Basecamp.CreateTodolistGroupRequest.self),
        ("CreateTodolistRequest", Basecamp.CreateTodolistRequest.self),
        ("CreateTodosetTodoRequest", Basecamp.CreateTodosetTodoRequest.self),
        ("CreateToolRequest", Basecamp.CreateToolRequest.self),
        ("CreateUploadRequest", Basecamp.CreateUploadRequest.self),
        ("CreateUploadVersionRequest", Basecamp.CreateUploadVersionRequest.self),
        ("CreateVaultRequest", Basecamp.CreateVaultRequest.self),
        ("CreateWebhookRequest", Basecamp.CreateWebhookRequest.self),
        ("CreateWormholeRequest", Basecamp.CreateWormholeRequest.self),
        ("Device", Basecamp.Device.self),
        ("DevicePlatform", Basecamp.DevicePlatform.self),
        ("DirectUploadBlob", Basecamp.DirectUploadBlob.self),
        ("DirectUploadTarget", Basecamp.DirectUploadTarget.self),
        ("DockItem", Basecamp.DockItem.self),
        ("Document", Basecamp.Document.self),
        ("Door", Basecamp.Door.self),
        ("DoorService", Basecamp.DoorService.self),
        ("Draft", Basecamp.Draft.self),
        ("DraftBucket", Basecamp.DraftBucket.self),
        ("DraftParent", Basecamp.DraftParent.self),
        ("Embed", Basecamp.Embed.self),
        ("EmbedStatus", Basecamp.EmbedStatus.self),
        ("EnableOutOfOfficeRequest", Basecamp.EnableOutOfOfficeRequest.self),
        ("Event", Basecamp.Event.self),
        ("EventDetails", Basecamp.EventDetails.self),
        ("EverythingFile", Basecamp.EverythingFile.self),
        ("FeedEvent", Basecamp.FeedEvent.self),
        ("Filing", Basecamp.Filing.self),
        ("FilingDestinationRecording", Basecamp.FilingDestinationRecording.self),
        ("FilingStatus", Basecamp.FilingStatus.self),
        ("FirstWeekDay", Basecamp.FirstWeekDay.self),
        ("Folder", Basecamp.Folder.self),
        ("FolderWithProjects", Basecamp.FolderWithProjects.self),
        ("Forward", Basecamp.Forward.self),
        ("ForwardReply", Basecamp.ForwardReply.self),
        ("Gauge", Basecamp.Gauge.self),
        ("GaugeNeedle", Basecamp.GaugeNeedle.self),
        ("GaugeNeedlePayload", Basecamp.GaugeNeedlePayload.self),
        ("GaugeNeedleUpdatePayload", Basecamp.GaugeNeedleUpdatePayload.self),
        ("GaugeTogglePayload", Basecamp.GaugeTogglePayload.self),
        ("GetAssignedTodosResponseContent", Basecamp.GetAssignedTodosResponseContent.self),
        ("GetHomeResponseContent", Basecamp.GetHomeResponseContent.self),
        ("GetMatchingPingGroupsResponseContent", Basecamp.GetMatchingPingGroupsResponseContent.self),
        ("GetMyAssignmentsResponseContent", Basecamp.GetMyAssignmentsResponseContent.self),
        ("GetMyNotificationsResponseContent", Basecamp.GetMyNotificationsResponseContent.self),
        ("GetMyUpcomingScheduleResponseContent", Basecamp.GetMyUpcomingScheduleResponseContent.self),
        ("GetNavigationAssignmentsResponseContent", Basecamp.GetNavigationAssignmentsResponseContent.self),
        ("GetNavigationPingsResponseContent", Basecamp.GetNavigationPingsResponseContent.self),
        ("GetOverdueTodosResponseContent", Basecamp.GetOverdueTodosResponseContent.self),
        ("GetPersonProgressResponseContent", Basecamp.GetPersonProgressResponseContent.self),
        ("GetUpcomingScheduleResponseContent", Basecamp.GetUpcomingScheduleResponseContent.self),
        ("GoogleDocument", Basecamp.GoogleDocument.self),
        ("GoogleDocumentType", Basecamp.GoogleDocumentType.self),
        ("HillChart", Basecamp.HillChart.self),
        ("HillChartDot", Basecamp.HillChartDot.self),
        ("HillChartDotPosition", Basecamp.HillChartDotPosition.self),
        ("HillChartVersion", Basecamp.HillChartVersion.self),
        ("HillChartVersionDot", Basecamp.HillChartVersionDot.self),
        ("Inbox", Basecamp.Inbox.self),
        ("InboxItem", Basecamp.InboxItem.self),
        ("LineupMarker", Basecamp.LineupMarker.self),
        ("LinkPreview", Basecamp.LinkPreview.self),
        ("MarkAsReadRequest", Basecamp.MarkAsReadRequest.self),
        ("Message", Basecamp.Message.self),
        ("MessageBoard", Basecamp.MessageBoard.self),
        ("MessageType", Basecamp.MessageType.self),
        ("MoveCardColumnRequest", Basecamp.MoveCardColumnRequest.self),
        ("MoveCardRequest", Basecamp.MoveCardRequest.self),
        ("MoveRecordingRequest", Basecamp.MoveRecordingRequest.self),
        ("MoveRecordingToVaultRequest", Basecamp.MoveRecordingToVaultRequest.self),
        ("MyAssignment", Basecamp.MyAssignment.self),
        ("MyAssignmentAssignee", Basecamp.MyAssignmentAssignee.self),
        ("MyAssignmentBucket", Basecamp.MyAssignmentBucket.self),
        ("MyAssignmentParent", Basecamp.MyAssignmentParent.self),
        ("MyAssignmentProject", Basecamp.MyAssignmentProject.self),
        ("MyAssignmentProjectList", Basecamp.MyAssignmentProjectList.self),
        ("MyNote", Basecamp.MyNote.self),
        ("MyNoteAttributes", Basecamp.MyNoteAttributes.self),
        ("NotificationSettings", Basecamp.NotificationSettings.self),
        ("NotificationSettingsState", Basecamp.NotificationSettingsState.self),
        ("NavigationPingRecent", Basecamp.NavigationPingRecent.self),
        ("NavigationPingUnread", Basecamp.NavigationPingUnread.self),
        ("OutOfOffice", Basecamp.OutOfOffice.self),
        ("OutOfOfficePayload", Basecamp.OutOfOfficePayload.self),
        ("OutOfOfficePerson", Basecamp.OutOfOfficePerson.self),
        ("PauseQuestionResponseContent", Basecamp.PauseQuestionResponseContent.self),
        ("Person", Basecamp.Person.self),
        ("PersonBoss", Basecamp.PersonBoss.self),
        ("PersonCompany", Basecamp.PersonCompany.self),
        ("PersonOutOfOffice", Basecamp.PersonOutOfOffice.self),
        ("Ping", Basecamp.Ping.self),
        ("PingAutocompletable", Basecamp.PingAutocompletable.self),
        ("PingAutocompletableMentionable", Basecamp.PingAutocompletableMentionable.self),
        ("PingAutocompletableOutOfOffice", Basecamp.PingAutocompletableOutOfOffice.self),
        ("PingGroupMatch", Basecamp.PingGroupMatch.self),
        ("PingLinks", Basecamp.PingLinks.self),
        ("PollEventsResponseContent", Basecamp.PollEventsResponseContent.self),
        ("PollInboxResponseContent", Basecamp.PollInboxResponseContent.self),
        ("Preferences", Basecamp.Preferences.self),
        ("PreferencesPayload", Basecamp.PreferencesPayload.self),
        ("PreviewableAttachment", Basecamp.PreviewableAttachment.self),
        ("PrioritizeAssignmentRequest", Basecamp.PrioritizeAssignmentRequest.self),
        ("Project", Basecamp.Project.self),
        ("ProjectAccessResult", Basecamp.ProjectAccessResult.self),
        ("ProjectClientEnablement", Basecamp.ProjectClientEnablement.self),
        ("ProjectConstruction", Basecamp.ProjectConstruction.self),
        ("ProjectConstructionAttributes", Basecamp.ProjectConstructionAttributes.self),
        ("ProjectConstructionStatus", Basecamp.ProjectConstructionStatus.self),
        ("ProjectDirectoryEntry", Basecamp.ProjectDirectoryEntry.self),
        ("ProjectLogo", Basecamp.ProjectLogo.self),
        ("ProjectPeople", Basecamp.ProjectPeople.self),
        ("ProjectPurpose", Basecamp.ProjectPurpose.self),
        ("ProjectStatus", Basecamp.ProjectStatus.self),
        ("ProjectTeam", Basecamp.ProjectTeam.self),
        ("ProjectTeamPerson", Basecamp.ProjectTeamPerson.self),
        ("ProjectWallpaper", Basecamp.ProjectWallpaper.self),
        ("Question", Basecamp.Question.self),
        ("QuestionAnswerPayload", Basecamp.QuestionAnswerPayload.self),
        ("QuestionAnswerUpdatePayload", Basecamp.QuestionAnswerUpdatePayload.self),
        ("QuestionReminder", Basecamp.QuestionReminder.self),
        ("QuestionSchedule", Basecamp.QuestionSchedule.self),
        ("QuestionScheduleInput", Basecamp.QuestionScheduleInput.self),
        ("Questionnaire", Basecamp.Questionnaire.self),
        ("Recording", Basecamp.Recording.self),
        ("RecordingBucket", Basecamp.RecordingBucket.self),
        ("RecordingCategory", Basecamp.RecordingCategory.self),
        ("RecordingCompletion", Basecamp.RecordingCompletion.self),
        ("RecordingParent", Basecamp.RecordingParent.self),
        ("RecordingStatus", Basecamp.RecordingStatus.self),
        ("RecordingType", Basecamp.RecordingType.self),
        ("RecurrenceFrequency", Basecamp.RecurrenceFrequency.self),
        ("RecurrenceSchedule", Basecamp.RecurrenceSchedule.self),
        ("ReorderUpNextRequest", Basecamp.ReorderUpNextRequest.self),
        ("ReplaceDocumentRequest", Basecamp.ReplaceDocumentRequest.self),
        ("ReplaceScheduleEntryOccurrenceRequest", Basecamp.ReplaceScheduleEntryOccurrenceRequest.self),
        ("ReplaceScheduleEntryRequest", Basecamp.ReplaceScheduleEntryRequest.self),
        ("ReplaceTodoRequest", Basecamp.ReplaceTodoRequest.self),
        ("RepositionCardStepRequest", Basecamp.RepositionCardStepRequest.self),
        ("RepositionSubtaskRequest", Basecamp.RepositionSubtaskRequest.self),
        ("RepositionTodoRequest", Basecamp.RepositionTodoRequest.self),
        ("RepositionTodolistGroupRequest", Basecamp.RepositionTodolistGroupRequest.self),
        ("RepositionTodolistRequest", Basecamp.RepositionTodolistRequest.self),
        ("RepositionToolRequest", Basecamp.RepositionToolRequest.self),
        ("ResumeQuestionResponseContent", Basecamp.ResumeQuestionResponseContent.self),
        ("RichTextAttachment", Basecamp.RichTextAttachment.self),
        ("Schedule", Basecamp.Schedule.self),
        ("ScheduleAttributes", Basecamp.ScheduleAttributes.self),
        ("ScheduleEntry", Basecamp.ScheduleEntry.self),
        ("ScheduleEntryRecurrence", Basecamp.ScheduleEntryRecurrence.self),
        ("SearchMetadata", Basecamp.SearchMetadata.self),
        ("SearchResult", Basecamp.SearchResult.self),
        ("SearchResultAttachment", Basecamp.SearchResultAttachment.self),
        ("SearchType", Basecamp.SearchType.self),
        ("SetCardColumnColorRequest", Basecamp.SetCardColumnColorRequest.self),
        ("SetCardStepCompletionRequest", Basecamp.SetCardStepCompletionRequest.self),
        ("SetClientVisibilityRequest", Basecamp.SetClientVisibilityRequest.self),
        ("SnoozeMyNotificationsRequest", Basecamp.SnoozeMyNotificationsRequest.self),
        ("Subscription", Basecamp.Subscription.self),
        ("Subtask", Basecamp.Subtask.self),
        ("Template", Basecamp.Template.self),
        ("TemplateLibraryCardTables", Basecamp.TemplateLibraryCardTables.self),
        ("TemplateLibraryConfirmationPerson", Basecamp.TemplateLibraryConfirmationPerson.self),
        ("TemplateLibraryCopy", Basecamp.TemplateLibraryCopy.self),
        ("TemplateLibraryTodolists", Basecamp.TemplateLibraryTodolists.self),
        ("Templatification", Basecamp.Templatification.self),
        ("TimeZoneSuggestion", Basecamp.TimeZoneSuggestion.self),
        ("TimelineAttachment", Basecamp.TimelineAttachment.self),
        ("TimelineBucket", Basecamp.TimelineBucket.self),
        ("TimelineEvent", Basecamp.TimelineEvent.self),
        ("TimelineEventData", Basecamp.TimelineEventData.self),
        ("TimesheetEntry", Basecamp.TimesheetEntry.self),
        ("Todo", Basecamp.Todo.self),
        ("TodoBucket", Basecamp.TodoBucket.self),
        ("TodoParent", Basecamp.TodoParent.self),
        ("TodoRepetitionPattern", Basecamp.TodoRepetitionPattern.self),
        ("TodoRepetitionScheduleAttributes", Basecamp.TodoRepetitionScheduleAttributes.self),
        ("Todolist", Basecamp.Todolist.self),
        ("Todoset", Basecamp.Todoset.self),
        ("TodosetTodolist", Basecamp.TodosetTodolist.self),
        ("ToggleGaugeRequest", Basecamp.ToggleGaugeRequest.self),
        ("Tool", Basecamp.Tool.self),
        ("Unread", Basecamp.Unread.self),
        ("UpcomingAssignable", Basecamp.UpcomingAssignable.self),
        ("UpcomingAssignableCompletion", Basecamp.UpcomingAssignableCompletion.self),
        ("UpcomingAssignableParent", Basecamp.UpcomingAssignableParent.self),
        ("UpcomingScheduleBucket", Basecamp.UpcomingScheduleBucket.self),
        ("UpcomingScheduleEntry", Basecamp.UpcomingScheduleEntry.self),
        ("UpcomingSchedulePerson", Basecamp.UpcomingSchedulePerson.self),
        ("UpdateAccountNameRequest", Basecamp.UpdateAccountNameRequest.self),
        ("UpdateBoostRequest", Basecamp.UpdateBoostRequest.self),
        ("UpdateCalendarRequest", Basecamp.UpdateCalendarRequest.self),
        ("UpdateCampfireLineRequest", Basecamp.UpdateCampfireLineRequest.self),
        ("UpdateCardColumnRequest", Basecamp.UpdateCardColumnRequest.self),
        ("UpdateCardRequest", Basecamp.UpdateCardRequest.self),
        ("UpdateCardStepRequest", Basecamp.UpdateCardStepRequest.self),
        ("UpdateChatbotRequest", Basecamp.UpdateChatbotRequest.self),
        ("UpdateCloudFileRequest", Basecamp.UpdateCloudFileRequest.self),
        ("UpdateCommentRequest", Basecamp.UpdateCommentRequest.self),
        ("UpdateDeviceRequest", Basecamp.UpdateDeviceRequest.self),
        ("UpdateDoorPayload", Basecamp.UpdateDoorPayload.self),
        ("UpdateDoorRequest", Basecamp.UpdateDoorRequest.self),
        ("UpdateFolderRequest", Basecamp.UpdateFolderRequest.self),
        ("UpdateGaugeNeedleRequest", Basecamp.UpdateGaugeNeedleRequest.self),
        ("UpdateGoogleDocumentRequest", Basecamp.UpdateGoogleDocumentRequest.self),
        ("UpdateHillChartSettingsRequest", Basecamp.UpdateHillChartSettingsRequest.self),
        ("UpdateLineupMarkerRequest", Basecamp.UpdateLineupMarkerRequest.self),
        ("UpdateMessageRequest", Basecamp.UpdateMessageRequest.self),
        ("UpdateMessageTypeRequest", Basecamp.UpdateMessageTypeRequest.self),
        ("UpdateMyNoteRequest", Basecamp.UpdateMyNoteRequest.self),
        ("UpdateMyNotificationSettingsRequest", Basecamp.UpdateMyNotificationSettingsRequest.self),
        ("UpdateMyPreferencesRequest", Basecamp.UpdateMyPreferencesRequest.self),
        ("UpdateMyProfileRequest", Basecamp.UpdateMyProfileRequest.self),
        ("UpdateProjectAccessRequest", Basecamp.UpdateProjectAccessRequest.self),
        ("UpdateProjectClientAccessRequest", Basecamp.UpdateProjectClientAccessRequest.self),
        ("UpdateProjectRequest", Basecamp.UpdateProjectRequest.self),
        ("UpdateQuestionNotificationSettingsRequest", Basecamp.UpdateQuestionNotificationSettingsRequest.self),
        ("UpdateQuestionNotificationSettingsResponseContent", Basecamp.UpdateQuestionNotificationSettingsResponseContent.self),
        ("UpdateQuestionRequest", Basecamp.UpdateQuestionRequest.self),
        ("UpdateScheduleSettingsRequest", Basecamp.UpdateScheduleSettingsRequest.self),
        ("UpdateSubscriptionRequest", Basecamp.UpdateSubscriptionRequest.self),
        ("UpdateSubtaskRequest", Basecamp.UpdateSubtaskRequest.self),
        ("UpdateTemplateRequest", Basecamp.UpdateTemplateRequest.self),
        ("UpdateTimesheetEntryRequest", Basecamp.UpdateTimesheetEntryRequest.self),
        ("UpdateTodolistGroupRequest", Basecamp.UpdateTodolistGroupRequest.self),
        ("UpdateTodolistOrGroupRequest", Basecamp.UpdateTodolistOrGroupRequest.self),
        ("UpdateToolRequest", Basecamp.UpdateToolRequest.self),
        ("UpdateUploadRequest", Basecamp.UpdateUploadRequest.self),
        ("UpdateVaultRequest", Basecamp.UpdateVaultRequest.self),
        ("UpdateWebhookRequest", Basecamp.UpdateWebhookRequest.self),
        ("UpdateWormholeRequest", Basecamp.UpdateWormholeRequest.self),
        ("Upload", Basecamp.Upload.self),
        ("UploadVersion", Basecamp.UploadVersion.self),
        ("UploadVersionFile", Basecamp.UploadVersionFile.self),
        ("Vault", Basecamp.Vault.self),
        ("Webhook", Basecamp.Webhook.self),
        ("WebhookCopy", Basecamp.WebhookCopy.self),
        ("WebhookCopyBucket", Basecamp.WebhookCopyBucket.self),
        ("WebhookDelivery", Basecamp.WebhookDelivery.self),
        ("WebhookDeliveryRequest", Basecamp.WebhookDeliveryRequest.self),
        ("WebhookDeliveryResponse", Basecamp.WebhookDeliveryResponse.self),
        ("WebhookEvent", Basecamp.WebhookEvent.self),
        ("Wormhole", Basecamp.Wormhole.self),
    ]

    nonisolated(unsafe) private static let schemas: [String: Any] = {
        let data = try! Data(contentsOf: repoRoot.appendingPathComponent("openapi.json"))
        let spec = try! JSONSerialization.jsonObject(with: data) as! [String: Any]
        return (spec["components"] as! [String: Any])["schemas"] as! [String: Any]
    }()

    /// What the seeded object decodes as, by the OpenAPI schema it lands on.
    private enum Kind: String { case person, strictId, freeForm, other }

    private func deref(_ s: [String: Any]) -> (String?, [String: Any]) {
        guard let ref = s["$ref"] as? String else { return (nil, s) }
        let name = String(ref.split(separator: "/").last!)
        return (name, Self.schemas[name] as! [String: Any])
    }

    /// Walks `type`'s schema down `segments` to the object the seed was put in.
    /// A plain-integer id is the reference's strict `int64` (only `Person`'s id
    /// is `FlexibleInt64`); a schema with no members is a free-form value.
    private func landing(_ type: String, _ segments: [String]) -> (String, Kind) {
        var label = type
        // Swift names a request schema `XRequestContent` as `XRequest`, and
        // renames a schema whose name collides with Foundation (`swiftRenames`).
        let schema = Self.swiftRenamed[type] ?? type
        guard var cur = (Self.schemas[schema] ?? Self.schemas[schema + "Content"]) as? [String: Any] else {
            return ("unmapped \(type)", .other)
        }
        for seg in segments {
            let (name, s) = deref(cur)
            if let name { label = name }
            let items = s["items"] as? [String: Any]
            guard let next = items ?? (s["properties"] as? [String: Any])?[seg] as? [String: Any] else {
                return ("\(label) (free-form below)", .freeForm)
            }
            if items == nil { label = "\(label).\(seg)" }
            cur = next
        }
        let (name, s) = deref(cur)
        if let name { label = name }
        let properties = s["properties"] as? [String: Any]
        let id = properties?["id"] as? [String: Any]
        if name == "Person" { return (label, .person) }
        if (properties?.isEmpty ?? true) && s["items"] == nil { return (label, .freeForm) }
        if let id, id["type"] as? String == "integer", !((id["x-go-type"] as? String)?.contains("FlexibleInt64") ?? false) {
            return (label, .strictId)
        }
        return (label, .other)
    }

    func testTheModelListIsEveryGeneratedModel() throws {
        let dir = Self.repoRoot.appendingPathComponent("swift/Sources/Basecamp/Generated/Models")
        var declared: [String] = []
        for file in try FileManager.default.contentsOfDirectory(atPath: dir.path) where file.hasSuffix(".swift") {
            let source = try String(contentsOf: dir.appendingPathComponent(file), encoding: .utf8)
            for line in source.split(separator: "\n") where line.hasPrefix("public ") {
                let words = line.split(separator: " ").map(String.init).filter { !["public", "final", "indirect"].contains($0) }
                guard words.count > 1, ["struct", "enum", "class"].contains(words[0]) else { continue }
                declared.append(String(words[1].prefix { $0.isLetter || $0.isNumber || $0 == "_" }))
            }
        }
        XCTAssertEqual(declared.sorted(), Self.types.map(\.0).sorted())
    }

    /// The narrowing is safe only while no other schema can carry the key the
    /// rewrite keyed on. The four plain-id person shapes (UpcomingSchedulePerson,
    /// MyAssignmentAssignee, OutOfOfficePerson, TemplateLibraryConfirmationPerson)
    /// are BC3's `people/_person_minimal` partial — id, name, avatar_url — which
    /// renders no `personable_type`, so the rewrite never reached them on the
    /// wire. A schema that gains it must decode through the one pass too.
    func testOnlyPersonDeclaresPersonableType() {
        let declaring = Self.schemas.filter { (($0.value as? [String: Any])?["properties"] as? [String: Any])?["personable_type"] != nil }.map(\.key)
        XCTAssertEqual(declaring, ["Person"])
    }

    private struct Body {
        let name: String
        let tree: Any
    }

    private func corpus() throws -> [Body] {
        var bodies: [Body] = []
        let fixtures = Self.repoRoot.appendingPathComponent("spec/fixtures")
        let walker = FileManager.default.enumerator(atPath: fixtures.path)!
        var paths: [String] = []
        while let path = walker.nextObject() as? String {
            if path.hasSuffix(".json") { paths.append(path) }
        }
        for path in paths.sorted() {
            let data = try Data(contentsOf: fixtures.appendingPathComponent(path))
            bodies.append(Body(name: "spec/fixtures/" + path, tree: try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])))
        }
        let tests = Self.repoRoot.appendingPathComponent("conformance/tests")
        for file in try FileManager.default.contentsOfDirectory(atPath: tests.path).sorted() where file.hasSuffix(".json") {
            let data = try Data(contentsOf: tests.appendingPathComponent(file))
            guard let cases = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { continue }
            for test in cases {
                let name = test["name"] as? String ?? "?"
                for (i, mock) in ((test["mockResponses"] as? [[String: Any]]) ?? []).enumerated() {
                    if let body = mock["body"], !(body is NSNull) { bodies.append(Body(name: "\(file): \(name) #\(i)", tree: body)) }
                }
            }
        }
        return bodies.filter { $0.tree is [String: Any] || $0.tree is [Any] }
    }

    /// The decode's outcome, comparable: nil for a failure, else the value
    /// re-encoded with sorted keys.
    private func outcome<T: Decodable>(_ type: T.Type, _ data: Data, array: Bool) -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        do {
            if array {
                let value = try BaseService.decoder.decode([T].self, from: data)
                if let enc = value as? Encodable { return String(decoding: try encoder.encode(enc), as: UTF8.self) }
                var s = ""; dump(value, to: &s); return s
            }
            let value = try BaseService.decoder.decode(T.self, from: data)
            if let enc = value as? Encodable { return String(decoding: try encoder.encode(enc), as: UTF8.self) }
            var s = ""; dump(value, to: &s); return s
        } catch {
            return nil
        }
    }

    private func both(_ type: any Decodable.Type, _ data: Data, array: Bool) -> (old: String?, new: String?) {
        (outcome(type, BaseService.normalizePersonIds(in: data), array: array), outcome(type, data, array: array))
    }

    private func persons(_ tree: Any, _ path: String = "") -> [String] {
        if let object = tree as? [String: Any] {
            return (object["personable_type"] != nil ? [path] : [])
                + object.keys.sorted().flatMap { persons(object[$0]!, path + "/" + $0) }
        }
        if let array = tree as? [Any] { return array.enumerated().flatMap { persons($1, path + "/\($0)") } }
        return []
    }

    private func seed(_ tree: Any, at: String, _ path: String = "") -> Any {
        if var object = tree as? [String: Any] {
            for key in object.keys { object[key] = seed(object[key]!, at: at, path + "/" + key) }
            if path == at { object["id"] = "basecamp" }
            return object
        }
        if let array = tree as? [Any] { return array.enumerated().map { seed($1, at: at, path + "/\($0)") } }
        return tree
    }

    func testTheOnePassDecodesEveryCorpusBodyAsTheRewriteDid() throws {
        let bodies = try corpus()
        var pairs = 0, seededBodies = 0, seededPairs = 0
        var differences: [String] = [], seededDifferences: [String] = [], unexplained: [String] = []
        var landings: [String: Int] = [:]
        for body in bodies {
            let array = body.tree is [Any]
            let data = try JSONSerialization.data(withJSONObject: body.tree)
            var decodes: [(String, any Decodable.Type)] = []
            for (name, type) in Self.types {
                pairs += 1
                let (old, new) = both(type, data, array: array)
                if old != new { differences.append("\(body.name) as \(name): old=\(old ?? "fail") new=\(new ?? "fail")") }
                if old != nil || new != nil { decodes.append((name, type)) }
            }
            for at in persons(body.tree) {
                seededBodies += 1
                let seeded = try JSONSerialization.data(withJSONObject: seed(body.tree, at: at))
                for (name, type) in decodes {
                    seededPairs += 1
                    let (old, new) = both(type, seeded, array: array)
                    if old != new {
                        let segments = at.split(separator: "/").map(String.init).dropFirst(array ? 1 : 0)
                        let (where_, kind) = landing(name, Array(segments))
                        let line = "\(body.name) at \(at) as \(name) lands on \(where_) (\(kind.rawValue)): old=\(old == nil ? "fail" : "value") new=\(new == nil ? "fail" : "value")"
                        seededDifferences.append(line)
                        landings["\(where_) (\(kind.rawValue))", default: 0] += 1
                        if kind != .strictId && kind != .freeForm { unexplained.append(line) }
                    }
                }
            }
        }
        print("PERSON-REACH bodies=\(bodies.count) types=\(Self.types.count) pairs=\(pairs) differences=\(differences.count) seededBodies=\(seededBodies) seededPairs=\(seededPairs) seededDifferences=\(seededDifferences.count)")
        for (where_, n) in landings.sorted(by: { $0.key < $1.key }) { print("PERSON-REACH-LANDING \(where_): \(n)") }
        unexplained.forEach { print("PERSON-REACH-UNEXPLAINED \($0)") }
        XCTAssertGreaterThan(bodies.count, 400, "corpus shrank")
        XCTAssertEqual(differences, [], "as written")
        // A sentinel on an object that decodes as a Person must come out as
        // the rewrite gave it. It may differ only where the object decodes as
        // something whose id the reference reads strictly, or as free-form JSON.
        XCTAssertEqual(unexplained, [], "seeded")
        XCTAssertFalse(seededDifferences.isEmpty, "the seeded pass reached no narrowed shape: it tests nothing")
    }
}
