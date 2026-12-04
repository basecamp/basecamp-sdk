import Foundation

/// Opts a test double into a body for every requirement of the generated
/// service protocols (`TodosServiceProtocol`, `ProjectsServiceProtocol`, ...).
///
/// A fake that conforms to a service protocol and to `BasecampFake` implements
/// only the methods its test reaches; every other method throws
/// `NotFakedError`. Operations the SDK gains later arrive with the same body,
/// so they never break a fake that already compiles.
///
/// ```swift
/// struct FakeTodos: TodosServiceProtocol, BasecampFake {
///     let todo: Todo
///     func get(todoId: Int) async throws -> Todo { todo }
/// }
/// ```
///
/// Production code depends on `any TodosServiceProtocol` and is handed
/// `account.todos`, which satisfies it. The generated service classes do not
/// conform to `BasecampFake`, so they get none of these bodies: each must
/// implement every requirement itself, and the compiler holds it to that.
public protocol BasecampFake {}

/// Thrown by a `BasecampFake` for a service method the fake did not implement.
public struct NotFakedError: Error, Sendable, Equatable, CustomStringConvertible {
    /// The service class whose method was called, e.g. `"TodosService"`.
    public let service: String
    /// The method's base name, e.g. `"get"`.
    public let method: String

    public init(service: String, method: String) {
        self.service = service
        self.method = method
    }

    public var description: String {
        "\(service).\(method) is not faked: implement it in the fake that conforms to BasecampFake"
    }
}
