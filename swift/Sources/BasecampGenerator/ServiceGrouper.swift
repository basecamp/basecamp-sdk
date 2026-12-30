import Foundation

// MARK: - Tag to Service Mapping

/// Maps OpenAPI tags to service class names.
let tagToService: [String: String] = [
    "Card Tables": "CardTables",
    "Campfire": "Campfires",
    "Todos": "Todos",
    "Messages": "Messages",
    "Files": "Files",
    "Forwards": "Forwards",
    "Schedule": "Schedules",
    "People": "People",
    "Projects": "Projects",
    "ClientFeatures": "ClientFeatures",
    "Boosts": "Boosts",
    "Subtasks": "Subtasks",
    "Pings": "Pings",
    "Embeds": "Embeds",
    "Untagged": "Miscellaneous",
]

// MARK: - Service Splits

/// Routes operations within a tag to sub-services.
let serviceSplits: [String: [String: [String]]] = [
    "Campfire": [
        "Campfires": [
            "GetCampfire", "ListCampfires",
            "ListChatbots", "CreateChatbot", "GetChatbot", "UpdateChatbot", "DeleteChatbot",
            "ListCampfireLines", "CreateCampfireLine", "GetCampfireLine", "UpdateCampfireLine", "DeleteCampfireLine",
            "ListCampfireUploads", "CreateCampfireUpload",
        ],
    ],
    "Card Tables": [
        "CardTables": ["GetCardTable"],
        "Cards": ["GetCard", "UpdateCard", "MoveCard", "AssignCard", "CreateCard", "ListCards"],
        "CardColumns": [
            "GetCardColumn", "UpdateCardColumn", "SetCardColumnColor",
            "EnableCardColumnOnHold", "DisableCardColumnOnHold",
            "CreateCardColumn", "MoveCardColumn",
            "SubscribeToCardColumn", "UnsubscribeFromCardColumn",
        ],
        "CardSteps": [
            "GetCardStep", "CreateCardStep", "UpdateCardStep", "SetCardStepCompletion",
            "RepositionCardStep",
        ],
        "Wormholes": ["CreateWormhole", "UpdateWormhole", "DeleteWormhole"],
    ],
    "Files": [
        "Attachments": ["CreateAttachment", "CreateDirectUpload", "UploadDirectUpload"],
        "Uploads": ["GetUpload", "UpdateUpload", "ListUploads", "CreateUpload", "ListUploadVersions", "CreateUploadVersion"],
        "Vaults": ["GetVault", "UpdateVault", "ListVaults", "CreateVault"],
        "Documents": ["GetDocument", "ReplaceDocument", "ListDocuments", "CreateDocument"],
        "CloudFiles": ["GetCloudFile", "ListCloudFiles", "CreateCloudFile", "UpdateCloudFile"],
        "GoogleDocuments": ["GetGoogleDocument", "ListGoogleDocuments", "CreateGoogleDocument", "UpdateGoogleDocument"],
    ],
    "Dock": [
        "Tools": ["GetTool", "UpdateTool", "DeleteTool", "CreateTool", "EnableTool", "DisableTool", "RepositionTool"],
        "Doors": ["ListDoors", "GetDoor", "CreateDoor", "UpdateDoor", "DeleteDoor"],
    ],
    "Recordings": [
        "Events": ["ListEvents"],
    ],
    "Messages": [
        "Messages": ["GetMessage", "UpdateMessage", "CreateMessage", "ListMessages", "PinMessage", "UnpinMessage"],
        "MessageBoards": ["GetMessageBoard"],
        "MessageTypes": ["ListMessageTypes", "CreateMessageType", "GetMessageType", "UpdateMessageType", "DeleteMessageType"],
        "Comments": ["GetComment", "UpdateComment", "ListComments", "CreateComment"],
    ],
    "People": [
        "People": ["GetMyProfile", "ListPeople", "GetPerson", "ListProjectPeople", "UpdateProjectAccess", "ListPingablePeople", "ListAssignablePeople"],
        "Subscriptions": ["GetSubscription", "Subscribe", "Unsubscribe", "UpdateSubscription"],
    ],
    "Schedule": [
        "Schedules": [
            "GetSchedule", "UpdateScheduleSettings", "ListScheduleEntries",
            "CreateScheduleEntry", "GetScheduleEntry", "ReplaceScheduleEntry", "GetScheduleEntryOccurrence", "ReplaceScheduleEntryOccurrence",
        ],
        "Timesheets": ["GetRecordingTimesheet", "GetProjectTimesheet", "GetTimesheetReport", "GetTimesheetEntry", "CreateTimesheetEntry", "UpdateTimesheetEntry", "DestroyTimesheetEntry"],
    ],
    "ClientFeatures": [
        "ClientApprovals": ["ListClientApprovals", "GetClientApproval"],
        "ClientCorrespondences": ["ListClientCorrespondences", "GetClientCorrespondence"],
        "ClientReplies": ["ListClientReplies", "GetClientReply"],
        "ClientVisibility": ["SetClientVisibility"],
    ],
    "Todos": [
        "Todos": ["ListTodos", "CreateTodo", "CreateTodosetTodo", "ListTodosetTodos", "GetTodo", "ReplaceTodo", "CompleteTodo", "UncompleteTodo"],
        "Todolists": ["GetTodolistOrGroup", "UpdateTodolistOrGroup", "ListTodolists", "CreateTodolist", "RepositionTodolist"],
        "Todosets": ["GetTodoset"],
        "HillCharts": ["GetHillChart", "UpdateHillChartSettings", "ListHillChartVersions", "GetHillChartVersion", "CreateHillChartVersion"],
        "TodolistGroups": ["ListTodolistGroups", "CreateTodolistGroup", "UpdateTodolistGroup", "RepositionTodolistGroup", "UngroupTodolistGroup"],
    ],
    "Untagged": [
        "Timeline": ["GetProjectTimeline"],
        "Reports": ["GetProgressReport", "GetUpcomingSchedule", "GetAssignedTodos", "GetOverdueTodos", "GetPersonProgress"],
        "Checkins": [
            "GetQuestionReminders", "ListQuestionAnswerers", "GetAnswersByPerson",
            "UpdateQuestionNotificationSettings", "PauseQuestion", "ResumeQuestion",
        ],
        "Todos": ["RepositionTodo"],
        "People": ["ListAssignablePeople"],
        "CardColumns": ["SubscribeToCardColumn", "UnsubscribeFromCardColumn"],
    ],
]

// MARK: - Service Definition

struct ServiceDefinition {
    let name: String
    var operations: [ParsedOperation] = []
    var entityTypes: Set<String> = []

    var className: String { "\(name)Service" }
    var protocolName: String { "\(name)ServiceProtocol" }
}

// MARK: - Internal operations (SPEC.md section 5, "Internal Operations")

/// The one service internal operations generate into, and the only thing in it.
let internalService = "Internal"

/// Said on every internal method and on the Internal service itself.
let internalNotice =
    "Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version."

/// Fail closed on visibility. An operation marked x-basecamp-visibility:
/// internal must land in the Internal service and nothing else may, so a marked
/// operation can never surface on a public service and an unmarked one never
/// hides among the internal ones.
func assertVisibility(_ op: ParsedOperation, serviceName: String) {
    if op.isInternal, serviceName != internalService {
        fatalError(
            "\(op.operationId) is marked x-basecamp-visibility: internal but would generate into the public "
                + "\(serviceName) service; internal operations belong to the \(internalService) service "
                + "(tag them \(internalService))")
    }
    if !op.isInternal, serviceName == internalService {
        fatalError(
            "\(op.operationId) would generate into the \(internalService) service but is not marked "
                + "x-basecamp-visibility: internal")
    }
}

// MARK: - Grouping

/// Groups parsed operations into services based on tags, splits, and overrides.
func groupOperations(_ operations: [ParsedOperation], schemas: [String: Any]) -> [String: ServiceDefinition] {
    var services: [String: ServiceDefinition] = [:]

    for op in operations {
        let tag = op.tag

        // Determine service name
        let serviceName: String
        if let splits = serviceSplits[tag] {
            var matched: String?
            for svc in splits.keys.sorted() {
                if splits[svc]!.contains(op.operationId) {
                    matched = svc
                    break
                }
            }
            serviceName = matched ?? tagToService[tag] ?? tag.replacingOccurrences(of: " ", with: "")
        } else {
            serviceName = tagToService[tag] ?? tag.replacingOccurrences(of: " ", with: "")
        }

        assertVisibility(op, serviceName: serviceName)

        if services[serviceName] == nil {
            services[serviceName] = ServiceDefinition(name: serviceName)
        }

        services[serviceName]!.operations.append(op)

        // Collect entity types
        if let responseRef = op.responseSchemaRef {
            if let entityName = getEntityTypeName(responseRef, schemas: schemas) {
                services[serviceName]!.entityTypes.insert(entityName)
            }
        }
    }

    return services
}
