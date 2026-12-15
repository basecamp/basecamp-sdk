// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedPerson
@_exported import BasecampSharedRecordingBucket
@_exported import BasecampSharedRecordingParent
@_exported import BasecampSharedRecordingStatus
@_exported import BasecampSharedRecordingType
@_exported import BasecampSharedRecurrenceSchedule
@_exported import BasecampSharedRichTextAttachment
@_exported import BasecampSharedSubtask
@_exported import BasecampSharedTodo
@_exported import BasecampSharedTodoBucket
@_exported import BasecampSharedTodolist

extension AccountClient {
    public var todolistGroups: TodolistGroupsService { service("todolistGroups") { TodolistGroupsService(accountClient: self) } }
}
