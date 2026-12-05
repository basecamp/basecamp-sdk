// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public final class MyNotesService: BaseService, @unchecked Sendable {
    public func getMyNote(requestOptions: RequestOptions = .init()) async throws -> MyNote {
        return try await request(
            OperationInfo(service: "MyNotes", operation: "GetMyNote", resourceType: "my_note", isMutation: false),
            method: "GET",
            path: "/my/notes.json",
            retryConfig: Metadata.retryConfig(for: "GetMyNote"),
            requestOptions: requestOptions
        )
    }

    public func updateMyNote(req: UpdateMyNoteRequest, requestOptions: RequestOptions = .init()) async throws -> MyNote {
        return try await request(
            OperationInfo(service: "MyNotes", operation: "UpdateMyNote", resourceType: "my_note", isMutation: true),
            method: "PUT",
            path: "/my/notes.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateMyNote"),
            requestOptions: requestOptions
        )
    }
}
