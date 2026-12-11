// @generated from spec/resource-routes.json by BasecampGenerator — do not edit
// resource-routes.json fingerprint (FNV-1a 64): 82145cfff8e60311
//
// The URL resolver's route table (SPEC.md §25) as Swift. The matcher is
// URLResolution.swift; this file is data.

/// A resource the URL resolver can address: one per modeled read operation
/// (SPEC.md §25 "Model"). The raw value is the kind's name in the spec.
public enum ResourceKind: String, Sendable, Hashable, CaseIterable {
    /// Read by `ListAssignablePeople`.
    case assignablePeople = "AssignablePeople"
    /// Read by `GetAssignedTodos`.
    case assignedTodos = "AssignedTodos"
    /// Read by `GetBoost`.
    case boost = "Boost"
    /// Read by `GetBubbleUps`.
    case bubbleUps = "BubbleUps"
    /// Read by `GetCalendar`.
    case calendar = "Calendar"
    /// Read by `GetCampfire`.
    case campfire = "Campfire"
    /// Read by `GetCampfireLine`.
    case campfireLine = "CampfireLine"
    /// Read by `GetCard`.
    case card = "Card"
    /// Read by `GetCardColumn`.
    case cardColumn = "CardColumn"
    /// Read by `GetCardStep`.
    case cardStep = "CardStep"
    /// Read by `GetCardTable`.
    case cardTable = "CardTable"
    /// Read by `GetChatbot`.
    case chatbot = "Chatbot"
    /// Read by `GetClientApproval`.
    case clientApproval = "ClientApproval"
    /// Read by `GetClientCorrespondence`.
    case clientCorrespondence = "ClientCorrespondence"
    /// Read by `GetClientReply`.
    case clientReply = "ClientReply"
    /// Read by `GetCloudFile`.
    case cloudFile = "CloudFile"
    /// Read by `GetComment`.
    case comment = "Comment"
    /// Read by `GetDocument`.
    case document = "Document"
    /// Read by `GetDoor`.
    case door = "Door"
    /// Read by `GetFiling`.
    case filing = "Filing"
    /// Read by `GetFolder`.
    case folder = "Folder"
    /// Read by `GetGaugeNeedle`.
    case gaugeNeedle = "GaugeNeedle"
    /// Read by `ListGauges`.
    case gauges = "Gauges"
    /// Read by `GetGoogleDocument`.
    case googleDocument = "GoogleDocument"
    /// Read by `GetHillChart`.
    case hillChart = "HillChart"
    /// Read by `GetHillChartVersion`.
    case hillChartVersion = "HillChartVersion"
    /// Read by `ListHillChartVersions`.
    case hillChartVersions = "HillChartVersions"
    /// Read by `GetInbox`.
    case inbox = "Inbox"
    /// Read by `GetForward`.
    case inboxForward = "InboxForward"
    /// Read by `GetForwardReply`.
    case inboxForwardReply = "InboxForwardReply"
    /// Read by `GetMessage`.
    case message = "Message"
    /// Read by `GetMessageBoard`.
    case messageBoard = "MessageBoard"
    /// Read by `GetMessageType`.
    case messageType = "MessageType"
    /// Read by `GetMyAssignments`.
    case myAssignments = "MyAssignments"
    /// Read by `ListMyBookmarks`.
    case myBookmarks = "MyBookmarks"
    /// Read by `GetMyCompletedAssignments`.
    case myCompletedAssignments = "MyCompletedAssignments"
    /// Read by `ListMyDrafts`.
    case myDrafts = "MyDrafts"
    /// Read by `GetMyDueAssignments`.
    case myDueAssignments = "MyDueAssignments"
    /// Read by `GetMyNote`.
    case myNote = "MyNote"
    /// Read by `GetMyNotifications`.
    case myNotifications = "MyNotifications"
    /// Read by `GetMyPreferences`.
    case myPreferences = "MyPreferences"
    /// Read by `GetMyProfile`.
    case myProfile = "MyProfile"
    /// Read by `GetOverdueTodos`.
    case overdueTodos = "OverdueTodos"
    /// Read by `GetPerson`.
    case person = "Person"
    /// Read by `GetPersonProgress`.
    case personProgress = "PersonProgress"
    /// Read by `GetPing`.
    case ping = "Ping"
    /// Read by `GetProgressReport`.
    case progressReport = "ProgressReport"
    /// Read by `GetProject`.
    case project = "Project"
    /// Read by `GetProjectConstruction`.
    case projectConstruction = "ProjectConstruction"
    /// Read by `GetProjectTimeline`.
    case projectTimeline = "ProjectTimeline"
    /// Read by `GetProjectTimesheet`.
    case projectTimesheet = "ProjectTimesheet"
    /// Read by `GetQuestion`.
    case question = "Question"
    /// Read by `GetAnswer`.
    case questionAnswer = "QuestionAnswer"
    /// Read by `GetQuestionReminders`.
    case questionReminders = "QuestionReminders"
    /// Read by `GetQuestionnaire`.
    case questionnaire = "Questionnaire"
    /// Read by `ListRecentProjects`.
    case recentProjects = "RecentProjects"
    /// Read by `GetRecording`.
    case recording = "Recording"
    /// Read by `GetSchedule`.
    case schedule = "Schedule"
    /// Read by `GetScheduleEntry`.
    case scheduleEntry = "ScheduleEntry"
    /// Read by `GetScheduleEntryOccurrence`.
    case scheduleEntryOccurrence = "ScheduleEntryOccurrence"
    /// Read by `GetSubscription`.
    case subscription = "Subscription"
    /// Read by `GetSubtask`.
    case subtask = "Subtask"
    /// Read by `GetTemplate`.
    case template = "Template"
    /// Read by `GetTemplateLibraryCopy`.
    case templateLibraryCopy = "TemplateLibraryCopy"
    /// Read by `GetTemplatification`.
    case templatification = "Templatification"
    /// Read by `GetTimesheetEntry`.
    case timesheetEntry = "TimesheetEntry"
    /// Read by `GetTimesheetReport`.
    case timesheetReport = "TimesheetReport"
    /// Read by `GetTodo`.
    case todo = "Todo"
    /// Read by `GetTodolistOrGroup`.
    case todolistOrGroup = "TodolistOrGroup"
    /// Read by `GetTodoset`.
    case todoset = "Todoset"
    /// Read by `GetTool`.
    case tool = "Tool"
    /// Read by `GetUpload`.
    case upload = "Upload"
    /// Read by `GetVault`.
    case vault = "Vault"
    /// Read by `GetWebhook`.
    case webhook = "Webhook"
}

/// A resolved resource's address, typed per kind: the read operation's
/// labels (accountId excluded) as its associated values, named and ordered
/// as the generated read method takes them, so a deep-link router switches
/// on it and passes the values straight to the read.
public enum ResourceAddress: Sendable, Hashable {
    /// Read with `ListAssignablePeople`.
    case assignablePeople
    /// Read with `GetAssignedTodos`.
    case assignedTodos(personId: Int)
    /// Read with `GetBoost`.
    case boost(boostId: Int)
    /// Read with `GetBubbleUps`.
    case bubbleUps
    /// Read with `GetCalendar`.
    case calendar(calendarId: Int)
    /// Read with `GetCampfire`.
    case campfire(campfireId: Int)
    /// Read with `GetCampfireLine`.
    case campfireLine(campfireId: Int, lineId: Int)
    /// Read with `GetCard`.
    case card(cardId: Int)
    /// Read with `GetCardColumn`.
    case cardColumn(columnId: Int)
    /// Read with `GetCardStep`.
    case cardStep(stepId: Int)
    /// Read with `GetCardTable`.
    case cardTable(cardTableId: Int)
    /// Read with `GetChatbot`.
    case chatbot(bucketId: Int, campfireId: Int, chatbotId: Int)
    /// Read with `GetClientApproval`.
    case clientApproval(approvalId: Int)
    /// Read with `GetClientCorrespondence`.
    case clientCorrespondence(correspondenceId: Int)
    /// Read with `GetClientReply`.
    case clientReply(bucketId: Int, recordingId: Int, replyId: Int)
    /// Read with `GetCloudFile`.
    case cloudFile(cloudFileId: Int)
    /// Read with `GetComment`.
    case comment(commentId: Int)
    /// Read with `GetDocument`.
    case document(documentId: Int)
    /// Read with `GetDoor`.
    case door(doorId: Int)
    /// Read with `GetFiling`.
    case filing(filingId: Int)
    /// Read with `GetFolder`.
    case folder(folderId: Int)
    /// Read with `GetGaugeNeedle`.
    case gaugeNeedle(needleId: Int)
    /// Read with `ListGauges`.
    case gauges
    /// Read with `GetGoogleDocument`.
    case googleDocument(googleDocumentId: Int)
    /// Read with `GetHillChart`.
    case hillChart(todosetId: Int)
    /// Read with `GetHillChartVersion`.
    case hillChartVersion(todosetId: Int, versionId: Int)
    /// Read with `ListHillChartVersions`.
    case hillChartVersions(todosetId: Int)
    /// Read with `GetInbox`.
    case inbox(inboxId: Int)
    /// Read with `GetForward`.
    case inboxForward(forwardId: Int)
    /// Read with `GetForwardReply`.
    case inboxForwardReply(forwardId: Int, replyId: Int)
    /// Read with `GetMessage`.
    case message(messageId: Int)
    /// Read with `GetMessageBoard`.
    case messageBoard(boardId: Int)
    /// Read with `GetMessageType`.
    case messageType(bucketId: Int, typeId: Int)
    /// Read with `GetMyAssignments`.
    case myAssignments
    /// Read with `ListMyBookmarks`.
    case myBookmarks
    /// Read with `GetMyCompletedAssignments`.
    case myCompletedAssignments
    /// Read with `ListMyDrafts`.
    case myDrafts
    /// Read with `GetMyDueAssignments`.
    case myDueAssignments
    /// Read with `GetMyNote`.
    case myNote
    /// Read with `GetMyNotifications`.
    case myNotifications
    /// Read with `GetMyPreferences`.
    case myPreferences
    /// Read with `GetMyProfile`.
    case myProfile
    /// Read with `GetOverdueTodos`.
    case overdueTodos
    /// Read with `GetPerson`.
    case person(personId: Int)
    /// Read with `GetPersonProgress`.
    case personProgress(personId: Int)
    /// Read with `GetPing`.
    case ping(pingId: Int)
    /// Read with `GetProgressReport`.
    case progressReport
    /// Read with `GetProject`.
    case project(projectId: Int)
    /// Read with `GetProjectConstruction`.
    case projectConstruction(templateId: Int, constructionId: Int)
    /// Read with `GetProjectTimeline`.
    case projectTimeline(projectId: Int)
    /// Read with `GetProjectTimesheet`.
    case projectTimesheet(projectId: Int)
    /// Read with `GetQuestion`.
    case question(questionId: Int)
    /// Read with `GetAnswer`.
    case questionAnswer(answerId: Int)
    /// Read with `GetQuestionReminders`.
    case questionReminders
    /// Read with `GetQuestionnaire`.
    case questionnaire(questionnaireId: Int)
    /// Read with `ListRecentProjects`.
    case recentProjects
    /// Read with `GetRecording`.
    case recording(recordingId: Int)
    /// Read with `GetSchedule`.
    case schedule(scheduleId: Int)
    /// Read with `GetScheduleEntry`.
    case scheduleEntry(entryId: Int)
    /// Read with `GetScheduleEntryOccurrence`; the date is written YYYY-MM-DD.
    case scheduleEntryOccurrence(entryId: Int, date: String)
    /// Read with `GetSubscription`.
    case subscription(recordingId: Int)
    /// Read with `GetSubtask`.
    case subtask(subtaskId: Int)
    /// Read with `GetTemplate`.
    case template(templateId: Int)
    /// Read with `GetTemplateLibraryCopy`.
    case templateLibraryCopy(copyId: Int)
    /// Read with `GetTemplatification`.
    case templatification(bucketId: Int, recordingId: Int, templatificationId: Int)
    /// Read with `GetTimesheetEntry`.
    case timesheetEntry(entryId: Int)
    /// Read with `GetTimesheetReport`.
    case timesheetReport
    /// Read with `GetTodo`.
    case todo(todoId: Int)
    /// Read with `GetTodolistOrGroup`.
    case todolistOrGroup(id: Int)
    /// Read with `GetTodoset`.
    case todoset(todosetId: Int)
    /// Read with `GetTool`.
    case tool(toolId: Int)
    /// Read with `GetUpload`.
    case upload(uploadId: Int)
    /// Read with `GetVault`.
    case vault(vaultId: Int)
    /// Read with `GetWebhook`.
    case webhook(webhookId: Int)
}

extension ResourceRef {
    /// This reference's address, typed per kind.
    public var address: ResourceAddress {
        switch kind {
        case .assignablePeople: return .assignablePeople
        case .assignedTodos: return .assignedTodos(personId: idParam(at: 0))
        case .boost: return .boost(boostId: idParam(at: 0))
        case .bubbleUps: return .bubbleUps
        case .calendar: return .calendar(calendarId: idParam(at: 0))
        case .campfire: return .campfire(campfireId: idParam(at: 0))
        case .campfireLine: return .campfireLine(campfireId: idParam(at: 0), lineId: idParam(at: 1))
        case .card: return .card(cardId: idParam(at: 0))
        case .cardColumn: return .cardColumn(columnId: idParam(at: 0))
        case .cardStep: return .cardStep(stepId: idParam(at: 0))
        case .cardTable: return .cardTable(cardTableId: idParam(at: 0))
        case .chatbot: return .chatbot(bucketId: idParam(at: 0), campfireId: idParam(at: 1), chatbotId: idParam(at: 2))
        case .clientApproval: return .clientApproval(approvalId: idParam(at: 0))
        case .clientCorrespondence: return .clientCorrespondence(correspondenceId: idParam(at: 0))
        case .clientReply: return .clientReply(bucketId: idParam(at: 0), recordingId: idParam(at: 1), replyId: idParam(at: 2))
        case .cloudFile: return .cloudFile(cloudFileId: idParam(at: 0))
        case .comment: return .comment(commentId: idParam(at: 0))
        case .document: return .document(documentId: idParam(at: 0))
        case .door: return .door(doorId: idParam(at: 0))
        case .filing: return .filing(filingId: idParam(at: 0))
        case .folder: return .folder(folderId: idParam(at: 0))
        case .gaugeNeedle: return .gaugeNeedle(needleId: idParam(at: 0))
        case .gauges: return .gauges
        case .googleDocument: return .googleDocument(googleDocumentId: idParam(at: 0))
        case .hillChart: return .hillChart(todosetId: idParam(at: 0))
        case .hillChartVersion: return .hillChartVersion(todosetId: idParam(at: 0), versionId: idParam(at: 1))
        case .hillChartVersions: return .hillChartVersions(todosetId: idParam(at: 0))
        case .inbox: return .inbox(inboxId: idParam(at: 0))
        case .inboxForward: return .inboxForward(forwardId: idParam(at: 0))
        case .inboxForwardReply: return .inboxForwardReply(forwardId: idParam(at: 0), replyId: idParam(at: 1))
        case .message: return .message(messageId: idParam(at: 0))
        case .messageBoard: return .messageBoard(boardId: idParam(at: 0))
        case .messageType: return .messageType(bucketId: idParam(at: 0), typeId: idParam(at: 1))
        case .myAssignments: return .myAssignments
        case .myBookmarks: return .myBookmarks
        case .myCompletedAssignments: return .myCompletedAssignments
        case .myDrafts: return .myDrafts
        case .myDueAssignments: return .myDueAssignments
        case .myNote: return .myNote
        case .myNotifications: return .myNotifications
        case .myPreferences: return .myPreferences
        case .myProfile: return .myProfile
        case .overdueTodos: return .overdueTodos
        case .person: return .person(personId: idParam(at: 0))
        case .personProgress: return .personProgress(personId: idParam(at: 0))
        case .ping: return .ping(pingId: idParam(at: 0))
        case .progressReport: return .progressReport
        case .project: return .project(projectId: idParam(at: 0))
        case .projectConstruction: return .projectConstruction(templateId: idParam(at: 0), constructionId: idParam(at: 1))
        case .projectTimeline: return .projectTimeline(projectId: idParam(at: 0))
        case .projectTimesheet: return .projectTimesheet(projectId: idParam(at: 0))
        case .question: return .question(questionId: idParam(at: 0))
        case .questionAnswer: return .questionAnswer(answerId: idParam(at: 0))
        case .questionReminders: return .questionReminders
        case .questionnaire: return .questionnaire(questionnaireId: idParam(at: 0))
        case .recentProjects: return .recentProjects
        case .recording: return .recording(recordingId: idParam(at: 0))
        case .schedule: return .schedule(scheduleId: idParam(at: 0))
        case .scheduleEntry: return .scheduleEntry(entryId: idParam(at: 0))
        case .scheduleEntryOccurrence: return .scheduleEntryOccurrence(entryId: idParam(at: 0), date: dateParam(at: 1))
        case .subscription: return .subscription(recordingId: idParam(at: 0))
        case .subtask: return .subtask(subtaskId: idParam(at: 0))
        case .template: return .template(templateId: idParam(at: 0))
        case .templateLibraryCopy: return .templateLibraryCopy(copyId: idParam(at: 0))
        case .templatification: return .templatification(bucketId: idParam(at: 0), recordingId: idParam(at: 1), templatificationId: idParam(at: 2))
        case .timesheetEntry: return .timesheetEntry(entryId: idParam(at: 0))
        case .timesheetReport: return .timesheetReport
        case .todo: return .todo(todoId: idParam(at: 0))
        case .todolistOrGroup: return .todolistOrGroup(id: idParam(at: 0))
        case .todoset: return .todoset(todosetId: idParam(at: 0))
        case .tool: return .tool(toolId: idParam(at: 0))
        case .upload: return .upload(uploadId: idParam(at: 0))
        case .vault: return .vault(vaultId: idParam(at: 0))
        case .webhook: return .webhook(webhookId: idParam(at: 0))
        }
    }
}

let resourceRoutes: [ResourceRoute] = [
    ResourceRoute(
        kind: .assignablePeople, operation: "ListAssignablePeople",
        labels: [],
        paths: ["reports/todos/assigned"],
        queryFilters: true),
    ResourceRoute(
        kind: .assignedTodos, operation: "GetAssignedTodos",
        labels: [ResourceLabel(name: "personId", isDate: false)],
        paths: ["reports/todos/assigned/{personId}"],
        queryFilters: true),
    ResourceRoute(
        kind: .boost, operation: "GetBoost",
        labels: [ResourceLabel(name: "boostId", isDate: false)],
        paths: ["boosts/{boostId}", "buckets/{bucketId}/boosts/{boostId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .bubbleUps, operation: "GetBubbleUps",
        labels: [],
        paths: ["my/readings/bubble_ups"],
        queryFilters: true),
    ResourceRoute(
        kind: .calendar, operation: "GetCalendar",
        labels: [ResourceLabel(name: "calendarId", isDate: false)],
        paths: ["calendars/{calendarId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .campfire, operation: "GetCampfire",
        labels: [ResourceLabel(name: "campfireId", isDate: false)],
        paths: ["chats/{campfireId}", "buckets/{bucketId}/chats/{campfireId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .campfireLine, operation: "GetCampfireLine",
        labels: [ResourceLabel(name: "campfireId", isDate: false), ResourceLabel(name: "lineId", isDate: false)],
        paths: ["chats/{campfireId}/lines/{lineId}", "buckets/{bucketId}/chats/{campfireId}/lines/{lineId}", "buckets/{bucketId}/chats/{campfireId}@{lineId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .card, operation: "GetCard",
        labels: [ResourceLabel(name: "cardId", isDate: false)],
        paths: ["card_tables/cards/{cardId}", "buckets/{bucketId}/card_tables/cards/{cardId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .cardColumn, operation: "GetCardColumn",
        labels: [ResourceLabel(name: "columnId", isDate: false)],
        paths: ["card_tables/columns/{columnId}", "buckets/{bucketId}/card_tables/columns/{columnId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .cardStep, operation: "GetCardStep",
        labels: [ResourceLabel(name: "stepId", isDate: false)],
        paths: ["card_tables/steps/{stepId}", "buckets/{bucketId}/card_tables/steps/{stepId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .cardTable, operation: "GetCardTable",
        labels: [ResourceLabel(name: "cardTableId", isDate: false)],
        paths: ["card_tables/{cardTableId}", "buckets/{bucketId}/card_tables/{cardTableId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .chatbot, operation: "GetChatbot",
        labels: [ResourceLabel(name: "bucketId", isDate: false), ResourceLabel(name: "campfireId", isDate: false), ResourceLabel(name: "chatbotId", isDate: false)],
        paths: ["buckets/{bucketId}/chats/{campfireId}/integrations/{chatbotId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .clientApproval, operation: "GetClientApproval",
        labels: [ResourceLabel(name: "approvalId", isDate: false)],
        paths: ["client/approvals/{approvalId}", "buckets/{bucketId}/client/approvals/{approvalId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .clientCorrespondence, operation: "GetClientCorrespondence",
        labels: [ResourceLabel(name: "correspondenceId", isDate: false)],
        paths: ["client/correspondences/{correspondenceId}", "buckets/{bucketId}/client/correspondences/{correspondenceId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .clientReply, operation: "GetClientReply",
        labels: [ResourceLabel(name: "bucketId", isDate: false), ResourceLabel(name: "recordingId", isDate: false), ResourceLabel(name: "replyId", isDate: false)],
        paths: ["buckets/{bucketId}/client/recordings/{recordingId}/replies/{replyId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .cloudFile, operation: "GetCloudFile",
        labels: [ResourceLabel(name: "cloudFileId", isDate: false)],
        paths: ["cloud_files/{cloudFileId}", "buckets/{bucketId}/cloud_files/{cloudFileId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .comment, operation: "GetComment",
        labels: [ResourceLabel(name: "commentId", isDate: false)],
        paths: ["comments/{commentId}", "buckets/{bucketId}/comments/{commentId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .document, operation: "GetDocument",
        labels: [ResourceLabel(name: "documentId", isDate: false)],
        paths: ["documents/{documentId}", "buckets/{bucketId}/documents/{documentId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .door, operation: "GetDoor",
        labels: [ResourceLabel(name: "doorId", isDate: false)],
        paths: ["dock/doors/{doorId}", "buckets/{bucketId}/dock/doors/{doorId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .filing, operation: "GetFiling",
        labels: [ResourceLabel(name: "filingId", isDate: false)],
        paths: ["filings/{filingId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .folder, operation: "GetFolder",
        labels: [ResourceLabel(name: "folderId", isDate: false)],
        paths: ["stacks/{folderId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .gaugeNeedle, operation: "GetGaugeNeedle",
        labels: [ResourceLabel(name: "needleId", isDate: false)],
        paths: ["gauge_needles/{needleId}", "projects/{bucketId}/gauge/needles/{needleId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .gauges, operation: "ListGauges",
        labels: [],
        paths: ["reports/gauges"],
        queryFilters: true),
    ResourceRoute(
        kind: .googleDocument, operation: "GetGoogleDocument",
        labels: [ResourceLabel(name: "googleDocumentId", isDate: false)],
        paths: ["google_documents/{googleDocumentId}", "buckets/{bucketId}/google_documents/{googleDocumentId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .hillChart, operation: "GetHillChart",
        labels: [ResourceLabel(name: "todosetId", isDate: false)],
        paths: ["todosets/{todosetId}/hill", "buckets/{bucketId}/todosets/{todosetId}/hill"],
        queryFilters: false),
    ResourceRoute(
        kind: .hillChartVersion, operation: "GetHillChartVersion",
        labels: [ResourceLabel(name: "todosetId", isDate: false), ResourceLabel(name: "versionId", isDate: false)],
        paths: ["todosets/{todosetId}/hills/versions/{versionId}", "buckets/{bucketId}/todosets/{todosetId}/hills/versions/{versionId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .hillChartVersions, operation: "ListHillChartVersions",
        labels: [ResourceLabel(name: "todosetId", isDate: false)],
        paths: ["todosets/{todosetId}/hills/versions", "buckets/{bucketId}/todosets/{todosetId}/hills/versions"],
        queryFilters: true),
    ResourceRoute(
        kind: .inbox, operation: "GetInbox",
        labels: [ResourceLabel(name: "inboxId", isDate: false)],
        paths: ["inboxes/{inboxId}", "buckets/{bucketId}/inboxes/{inboxId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .inboxForward, operation: "GetForward",
        labels: [ResourceLabel(name: "forwardId", isDate: false)],
        paths: ["inbox_forwards/{forwardId}", "buckets/{bucketId}/inbox_forwards/{forwardId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .inboxForwardReply, operation: "GetForwardReply",
        labels: [ResourceLabel(name: "forwardId", isDate: false), ResourceLabel(name: "replyId", isDate: false)],
        paths: ["inbox_forwards/{forwardId}/replies/{replyId}", "buckets/{bucketId}/inbox_forwards/{forwardId}/replies/{replyId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .message, operation: "GetMessage",
        labels: [ResourceLabel(name: "messageId", isDate: false)],
        paths: ["messages/{messageId}", "buckets/{bucketId}/messages/{messageId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .messageBoard, operation: "GetMessageBoard",
        labels: [ResourceLabel(name: "boardId", isDate: false)],
        paths: ["message_boards/{boardId}", "buckets/{bucketId}/message_boards/{boardId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .messageType, operation: "GetMessageType",
        labels: [ResourceLabel(name: "bucketId", isDate: false), ResourceLabel(name: "typeId", isDate: false)],
        paths: ["buckets/{bucketId}/categories/{typeId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .myAssignments, operation: "GetMyAssignments",
        labels: [],
        paths: ["my/assignments"],
        queryFilters: true),
    ResourceRoute(
        kind: .myBookmarks, operation: "ListMyBookmarks",
        labels: [],
        paths: ["my/bookmarks"],
        queryFilters: true),
    ResourceRoute(
        kind: .myCompletedAssignments, operation: "GetMyCompletedAssignments",
        labels: [],
        paths: ["my/assignments/completed"],
        queryFilters: true),
    ResourceRoute(
        kind: .myDrafts, operation: "ListMyDrafts",
        labels: [],
        paths: ["my/drafts"],
        queryFilters: true),
    ResourceRoute(
        kind: .myDueAssignments, operation: "GetMyDueAssignments",
        labels: [],
        paths: ["my/assignments/due"],
        queryFilters: true),
    ResourceRoute(
        kind: .myNote, operation: "GetMyNote",
        labels: [],
        paths: ["my/notes", "my/navigation/notes"],
        queryFilters: false),
    ResourceRoute(
        kind: .myNotifications, operation: "GetMyNotifications",
        labels: [],
        paths: ["my/readings"],
        queryFilters: true),
    ResourceRoute(
        kind: .myPreferences, operation: "GetMyPreferences",
        labels: [],
        paths: ["my/preferences"],
        queryFilters: false),
    ResourceRoute(
        kind: .myProfile, operation: "GetMyProfile",
        labels: [],
        paths: ["my/profile"],
        queryFilters: false),
    ResourceRoute(
        kind: .overdueTodos, operation: "GetOverdueTodos",
        labels: [],
        paths: ["reports/todos/overdue"],
        queryFilters: true),
    ResourceRoute(
        kind: .person, operation: "GetPerson",
        labels: [ResourceLabel(name: "personId", isDate: false)],
        paths: ["people/{personId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .personProgress, operation: "GetPersonProgress",
        labels: [ResourceLabel(name: "personId", isDate: false)],
        paths: ["reports/users/progress/{personId}"],
        queryFilters: true),
    ResourceRoute(
        kind: .ping, operation: "GetPing",
        labels: [ResourceLabel(name: "pingId", isDate: false)],
        paths: ["circles/{pingId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .progressReport, operation: "GetProgressReport",
        labels: [],
        paths: ["reports/progress"],
        queryFilters: true),
    ResourceRoute(
        kind: .project, operation: "GetProject",
        labels: [ResourceLabel(name: "projectId", isDate: false)],
        paths: ["projects/{projectId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .projectConstruction, operation: "GetProjectConstruction",
        labels: [ResourceLabel(name: "templateId", isDate: false), ResourceLabel(name: "constructionId", isDate: false)],
        paths: ["templates/{templateId}/project_constructions/{constructionId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .projectTimeline, operation: "GetProjectTimeline",
        labels: [ResourceLabel(name: "projectId", isDate: false)],
        paths: ["projects/{projectId}/timeline"],
        queryFilters: true),
    ResourceRoute(
        kind: .projectTimesheet, operation: "GetProjectTimesheet",
        labels: [ResourceLabel(name: "projectId", isDate: false)],
        paths: ["projects/{projectId}/timesheet"],
        queryFilters: true),
    ResourceRoute(
        kind: .question, operation: "GetQuestion",
        labels: [ResourceLabel(name: "questionId", isDate: false)],
        paths: ["questions/{questionId}", "buckets/{bucketId}/questions/{questionId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .questionAnswer, operation: "GetAnswer",
        labels: [ResourceLabel(name: "answerId", isDate: false)],
        paths: ["question_answers/{answerId}", "buckets/{bucketId}/question_answers/{answerId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .questionReminders, operation: "GetQuestionReminders",
        labels: [],
        paths: ["my/question_reminders"],
        queryFilters: true),
    ResourceRoute(
        kind: .questionnaire, operation: "GetQuestionnaire",
        labels: [ResourceLabel(name: "questionnaireId", isDate: false)],
        paths: ["questionnaires/{questionnaireId}", "buckets/{bucketId}/questionnaires/{questionnaireId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .recentProjects, operation: "ListRecentProjects",
        labels: [],
        paths: ["my/recent_projects"],
        queryFilters: true),
    ResourceRoute(
        kind: .recording, operation: "GetRecording",
        labels: [ResourceLabel(name: "recordingId", isDate: false)],
        paths: ["recordings/{recordingId}", "buckets/{bucketId}/recordings/{recordingId}", "circles/{bucketId}@{recordingId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .schedule, operation: "GetSchedule",
        labels: [ResourceLabel(name: "scheduleId", isDate: false)],
        paths: ["schedules/{scheduleId}", "buckets/{bucketId}/schedules/{scheduleId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .scheduleEntry, operation: "GetScheduleEntry",
        labels: [ResourceLabel(name: "entryId", isDate: false)],
        paths: ["schedule_entries/{entryId}", "buckets/{bucketId}/schedule_entries/{entryId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .scheduleEntryOccurrence, operation: "GetScheduleEntryOccurrence",
        labels: [ResourceLabel(name: "entryId", isDate: false), ResourceLabel(name: "date", isDate: true)],
        paths: ["schedule_entries/{entryId}/occurrences/{date}", "buckets/{bucketId}/schedule_entries/{entryId}/occurrences/{date}"],
        queryFilters: false),
    ResourceRoute(
        kind: .subscription, operation: "GetSubscription",
        labels: [ResourceLabel(name: "recordingId", isDate: false)],
        paths: ["recordings/{recordingId}/subscription", "buckets/{bucketId}/recordings/{recordingId}/subscription"],
        queryFilters: false),
    ResourceRoute(
        kind: .subtask, operation: "GetSubtask",
        labels: [ResourceLabel(name: "subtaskId", isDate: false)],
        paths: ["subtasks/{subtaskId}", "buckets/{bucketId}/subtasks/{subtaskId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .template, operation: "GetTemplate",
        labels: [ResourceLabel(name: "templateId", isDate: false)],
        paths: ["templates/{templateId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .templateLibraryCopy, operation: "GetTemplateLibraryCopy",
        labels: [ResourceLabel(name: "copyId", isDate: false)],
        paths: ["template_library/copies/{copyId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .templatification, operation: "GetTemplatification",
        labels: [ResourceLabel(name: "bucketId", isDate: false), ResourceLabel(name: "recordingId", isDate: false), ResourceLabel(name: "templatificationId", isDate: false)],
        paths: ["buckets/{bucketId}/recordings/{recordingId}/templatifications/{templatificationId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .timesheetEntry, operation: "GetTimesheetEntry",
        labels: [ResourceLabel(name: "entryId", isDate: false)],
        paths: ["timesheet_entries/{entryId}", "projects/{bucketId}/timesheet/entries/{entryId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .timesheetReport, operation: "GetTimesheetReport",
        labels: [],
        paths: ["reports/timesheet"],
        queryFilters: true),
    ResourceRoute(
        kind: .todo, operation: "GetTodo",
        labels: [ResourceLabel(name: "todoId", isDate: false)],
        paths: ["todos/{todoId}", "buckets/{bucketId}/todos/{todoId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .todolistOrGroup, operation: "GetTodolistOrGroup",
        labels: [ResourceLabel(name: "id", isDate: false)],
        paths: ["todolists/{id}", "buckets/{bucketId}/todolists/{id}"],
        queryFilters: false),
    ResourceRoute(
        kind: .todoset, operation: "GetTodoset",
        labels: [ResourceLabel(name: "todosetId", isDate: false)],
        paths: ["todosets/{todosetId}", "buckets/{bucketId}/todosets/{todosetId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .tool, operation: "GetTool",
        labels: [ResourceLabel(name: "toolId", isDate: false)],
        paths: ["dock/tools/{toolId}", "buckets/{bucketId}/dock/tools/{toolId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .upload, operation: "GetUpload",
        labels: [ResourceLabel(name: "uploadId", isDate: false)],
        paths: ["uploads/{uploadId}", "buckets/{bucketId}/uploads/{uploadId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .vault, operation: "GetVault",
        labels: [ResourceLabel(name: "vaultId", isDate: false)],
        paths: ["vaults/{vaultId}", "buckets/{bucketId}/vaults/{vaultId}"],
        queryFilters: false),
    ResourceRoute(
        kind: .webhook, operation: "GetWebhook",
        labels: [ResourceLabel(name: "webhookId", isDate: false)],
        paths: ["webhooks/{webhookId}", "buckets/{bucketId}/webhooks/{webhookId}"],
        queryFilters: false),
]
