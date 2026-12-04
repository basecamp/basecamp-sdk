import Basecamp
import Foundation

/// The request options a running cacheCalls step dispatches with. The dispatch
/// arms read `tc.sdkRequestOptions`, which prefers this when set, so every arm
/// that threads request options honors a step's policy without a parameter of
/// its own.
enum CacheCallOptions {
    @TaskLocal static var current: RequestOptions?
}

/// The case, carried into observe's `@Sendable` read. It is decoded once and
/// never mutated, so sharing it with the read's task cannot race.
private struct CaseBox: @unchecked Sendable {
    let tc: TestCase
}

/// SPEC §17 cacheCalls (conformance/schema.json): each call dispatches the
/// case's operation through a client over ONE shared in-memory store, one
/// client per credential/cacheIdentity pair, all over the case's one scripted
/// transport so request assertions index across every call. Every call but
/// the last must succeed. The last call's result is left in `dispatch`, and
/// its error, if any, is thrown, after an observe call has recorded its
/// emissions, so meta and error assertions can read the same call.
func runCacheCalls(
    _ tc: TestCase,
    _ calls: [CacheCallFixture],
    baseURL: String,
    enableRetry: Bool,
    maxPages: Int,
    transport: ScriptedTransport,
    into dispatch: inout DispatchResult
) async throws {
    let store = InMemoryCache()
    var accounts: [String: AccountClient] = [:]
    func account(for call: CacheCallFixture) -> AccountClient {
        let key = "\(call.credential ?? "")\u{0}\(call.cacheIdentity ?? "")"
        if let existing = accounts[key] { return existing }
        let client = BasecampClient(
            tokenProvider: StaticTokenProvider(call.credential ?? "conformance-test-token"),
            userAgent: "basecamp-conformance-runner/1.0",
            config: BasecampConfig(
                baseURL: baseURL,
                enableRetry: enableRetry,
                cache: store,
                cacheIdentity: call.cacheIdentity,
                maxPages: maxPages
            ),
            transport: transport
        )
        let account = client.forAccount(testAccountID)
        accounts[key] = account
        return account
    }

    let box = CaseBox(tc: tc)
    for (i, call) in calls.enumerated() {
        let isLast = i == calls.count - 1
        let account = account(for: call)
        dispatch = DispatchResult()
        do {
            if call.observe == true {
                var sources: [String] = []
                var notModified = false
                var last = DispatchResult()
                var streamError: (any Error)?
                do {
                    let stream = account.observe(requestOptions: tc.fixtureRequestOptions) { options in
                        try await CacheCallOptions.$current.withValue(options) {
                            try await dispatchOperation(box.tc, account)
                        }
                    }
                    for try await emission in stream {
                        sources.append(emission.source == .cache ? "cache" : "network")
                        if emission.source == .network { notModified = emission.notModified }
                        last = emission.value
                    }
                } catch {
                    streamError = error
                }
                last.emissions = sources
                last.notModified = notModified
                dispatch = last
                if let streamError { throw streamError }
            } else {
                let policy = try cachePolicy(call.policy)
                dispatch = try await CacheCallOptions.$current.withValue(
                    tc.fixtureRequestOptions.with(CachePolicy.Key.self, policy)
                ) {
                    try await dispatchOperation(tc, account)
                }
            }
        } catch let error as RunnerError {
            throw error
        } catch where !isLast {
            throw RunnerError.cacheCallFailed("call \(i) failed before the last call: \(error)")
        }
    }
}

private func cachePolicy(_ name: String?) throws -> CachePolicy {
    switch name ?? "default" {
    case "default": .default
    case "cacheOnly": .cacheOnly
    case "networkOnly": .networkOnly
    default: throw RunnerError.badParameter("cacheCalls policy \(name ?? "")")
    }
}
