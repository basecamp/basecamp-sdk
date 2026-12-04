// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `MyNotesService` surface as a protocol, for injecting a test double.
///
/// Depend on `any MyNotesServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.myNotes` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol MyNotesServiceProtocol: Sendable {
    func getMyNote() async throws -> MyNote
    func updateMyNote(req: UpdateMyNoteRequest) async throws -> MyNote
}

extension MyNotesServiceProtocol where Self: BasecampFake {
    public func getMyNote() async throws -> MyNote {
        throw NotFakedError(service: "MyNotesService", method: "getMyNote")
    }
    public func updateMyNote(req: UpdateMyNoteRequest) async throws -> MyNote {
        throw NotFakedError(service: "MyNotesService", method: "updateMyNote")
    }
}

public final class MyNotesService: BaseService, @unchecked Sendable {
    public func getMyNote() async throws -> MyNote {
        return try await request(
            OperationInfo(service: "MyNotes", operation: "GetMyNote", resourceType: "my_note", isMutation: false),
            method: "GET",
            path: "/my/notes.json",
            retryConfig: Metadata.retryConfig(for: "GetMyNote")
        )
    }

    public func updateMyNote(req: UpdateMyNoteRequest) async throws -> MyNote {
        return try await request(
            OperationInfo(service: "MyNotes", operation: "UpdateMyNote", resourceType: "my_note", isMutation: true),
            method: "PUT",
            path: "/my/notes.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateMyNote")
        )
    }
}

extension MyNotesService: MyNotesServiceProtocol {}
