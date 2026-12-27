// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRichTextAttachment

/// The `MyNotesService` surface as a protocol, for injecting a test double.
///
/// Depend on `any MyNotesServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.myNotes` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol MyNotesServiceProtocol: Sendable {
    func getMyNote(requestOptions: RequestOptions) async throws -> MyNote
    func updateMyNote(req: UpdateMyNoteRequest, requestOptions: RequestOptions) async throws -> MyNote
}

extension MyNotesServiceProtocol {
    @_alwaysEmitIntoClient public func getMyNote() async throws -> MyNote {
        return try await getMyNote(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateMyNote(req: UpdateMyNoteRequest) async throws -> MyNote {
        return try await updateMyNote(req: req, requestOptions: .init())
    }
}

extension MyNotesServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func getMyNote(requestOptions: RequestOptions) async throws -> MyNote {
        throw NotFakedError(service: "MyNotesService", method: "getMyNote", requirement: "getMyNote(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateMyNote(req: UpdateMyNoteRequest, requestOptions: RequestOptions) async throws -> MyNote {
        throw NotFakedError(service: "MyNotesService", method: "updateMyNote", requirement: "updateMyNote(req:requestOptions:)")
    }
}

public final class MyNotesService: BaseService, @unchecked Sendable {
    /// Get the authenticated user's note — a per-person notebook singleton at /my/notes.json.
    public func getMyNote(requestOptions: RequestOptions = .init()) async throws -> MyNote {
        return try await request(
            OperationInfo(service: "MyNotes", operation: "GetMyNote", resourceType: "my_note", isMutation: false),
            method: "GET",
            path: "/my/notes.json",
            retryConfig: Metadata.retryConfig(for: "GetMyNote"),
            requestOptions: requestOptions
        )
    }

    /// Replace the note's content, recording a new revision server-side.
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

extension MyNotesService: MyNotesServiceProtocol {}
