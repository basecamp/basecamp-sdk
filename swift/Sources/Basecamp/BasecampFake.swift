import Foundation

/// Opts a test double into a body for every requirement of the generated
/// service protocols (`TodosServiceProtocol`, `ProjectsServiceProtocol`, ...).
///
/// A fake that conforms to a service protocol and to `BasecampFake` implements
/// only the methods its test reaches; every other method throws
/// `NotFakedError`. Operations the SDK gains later arrive with the same body,
/// so a fake that already compiles needs nothing new for them, unless a
/// new requirement collides with a member the fake declares itself.
///
/// ```swift
/// struct FakeTodos: TodosServiceProtocol, BasecampFake {
///     let todo: Todo
///     func get(todoId: Int, requestOptions _: RequestOptions) async throws -> Todo { todo }
/// }
/// ```
///
/// Implement a method by its requirement's full signature, which ends in
/// `requestOptions: RequestOptions` (SPEC §13) and keeps an `options`
/// parameter where the method has one: `get(todoId:requestOptions:)`, not
/// `get(todoId:)`. A fake's own `get(todoId:)` compiles, but it only shadows
/// the convenience, so a caller holding the protocol type still reaches the
/// requirement and gets a `NotFakedError` that names it. The protocols
/// refine `Sendable`, so a fake that records calls is an `actor` rather
/// than a class with mutable state.
///
/// Production code depends on `any TodosServiceProtocol` and is handed
/// `account.todos`, which satisfies it. The generated service classes do not
/// conform to `BasecampFake`, so they get none of these bodies: each must
/// implement every requirement itself, and the compiler holds it to that.
public protocol BasecampFake {}

/// Thrown by a `BasecampFake` for a service method the fake did not implement.
public struct NotFakedError: LocalizedError, Sendable, Equatable, CustomStringConvertible {
    /// The service class whose method was called, e.g. `"TodosService"`.
    public let service: String
    /// The method's base name, e.g. `"get"`.
    public let method: String
    /// The requirement's full selector, e.g. `"get(todoId:requestOptions:)"`,
    /// when the generated body knows it.
    public let requirement: String?

    public init(service: String, method: String, requirement: String? = nil) {
        self.service = service
        self.method = method
        self.requirement = requirement
    }

    public var description: String {
        guard let requirement else {
            return "\(service).\(method) is not faked: implement it in the fake that conforms to BasecampFake"
        }
        var message = "\(service)Protocol.\(requirement) isn't faked."
        let suffix = "requestOptions:)"
        if requirement.hasSuffix(suffix) {
            // "get(todoId:requestOptions:)" -> "get(todoId:)"
            message += " If you implemented \(requirement.dropLast(suffix.count))), add requestOptions _: RequestOptions"
        }
        return message
    }

    public var errorDescription: String? { description }
}
