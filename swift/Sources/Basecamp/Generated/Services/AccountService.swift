// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The `AccountService` surface as a protocol, for injecting a test double.
///
/// Depend on `any AccountServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.account` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol AccountServiceProtocol: Sendable {
    func account(requestOptions: RequestOptions) async throws -> Account
    func removeAccountLogo(requestOptions: RequestOptions) async throws
    func updateAccountLogo(data: Data, filename: String, contentType: String, requestOptions: RequestOptions) async throws
    func updateAccountName(req: UpdateAccountNameRequest, requestOptions: RequestOptions) async throws -> Account
}

extension AccountServiceProtocol {
    @_alwaysEmitIntoClient public func account() async throws -> Account {
        return try await account(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func removeAccountLogo() async throws {
        try await removeAccountLogo(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateAccountLogo(data: Data, filename: String, contentType: String) async throws {
        try await updateAccountLogo(data: data, filename: filename, contentType: contentType, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateAccountName(req: UpdateAccountNameRequest) async throws -> Account {
        return try await updateAccountName(req: req, requestOptions: .init())
    }
}

extension AccountServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func account(requestOptions: RequestOptions) async throws -> Account {
        throw NotFakedError(service: "AccountService", method: "account", requirement: "account(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func removeAccountLogo(requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "AccountService", method: "removeAccountLogo", requirement: "removeAccountLogo(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateAccountLogo(data: Data, filename: String, contentType: String, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "AccountService", method: "updateAccountLogo", requirement: "updateAccountLogo(data:filename:contentType:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateAccountName(req: UpdateAccountNameRequest, requestOptions: RequestOptions) async throws -> Account {
        throw NotFakedError(service: "AccountService", method: "updateAccountName", requirement: "updateAccountName(req:requestOptions:)")
    }
}

public final class AccountService: BaseService, @unchecked Sendable {
    /// Get the account for the current access token
    public func account(requestOptions: RequestOptions = .init()) async throws -> Account {
        return try await request(
            OperationInfo(service: "Account", operation: "GetAccount", resourceType: "account", isMutation: false),
            method: "GET",
            path: "/account.json",
            retryConfig: Metadata.retryConfig(for: "GetAccount"),
            requestOptions: requestOptions
        )
    }

    /// Remove the account logo. Only administrators and account owners can use this endpoint.
    public func removeAccountLogo(requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Account", operation: "RemoveAccountLogo", resourceType: "resource", isMutation: true),
            method: "DELETE",
            path: "/account/logo.json",
            retryConfig: Metadata.retryConfig(for: "RemoveAccountLogo"),
            requestOptions: requestOptions
        )
    }

    /// Upload or replace the account logo.
    public func updateAccountLogo(data: Data, filename: String, contentType: String, requestOptions: RequestOptions = .init()) async throws {
        let boundary = UUID().uuidString
        let multipartContentType = "multipart/form-data; boundary=\(boundary)"
        // Sanitize user-provided values to prevent CRLF injection / quote breakout
        let safeFilename = filename.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let safeContentType = contentType.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
        var body = Data()
        body.append(contentsOf: "--\(boundary)\r\n".utf8)
        body.append(contentsOf: "Content-Disposition: form-data; name=\"logo\"; filename=\"\(safeFilename)\"\r\n".utf8)
        body.append(contentsOf: "Content-Type: \(safeContentType)\r\n\r\n".utf8)
        body.append(data)
        body.append(contentsOf: "\r\n--\(boundary)--\r\n".utf8)
        let multipartBody = body
        try await requestVoid(
            OperationInfo(service: "Account", operation: "UpdateAccountLogo", resourceType: "account_logo", isMutation: true),
            method: "PUT",
            path: "/account/logo.json",
            body: multipartBody,
            contentType: multipartContentType,
            retryConfig: Metadata.retryConfig(for: "UpdateAccountLogo"),
            requestOptions: requestOptions
        )
    }

    /// Rename the current account. Only account owners can use this endpoint.
    public func updateAccountName(req: UpdateAccountNameRequest, requestOptions: RequestOptions = .init()) async throws -> Account {
        return try await request(
            OperationInfo(service: "Account", operation: "UpdateAccountName", resourceType: "account_name", isMutation: true),
            method: "PUT",
            path: "/account/name.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateAccountName"),
            requestOptions: requestOptions
        )
    }
}

extension AccountService: AccountServiceProtocol {}
