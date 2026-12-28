import Foundation

extension RequestExecutor {
    /// This executor, resending each request as its own `ExecutorRequest/retryPolicy`
    /// says (SPEC §13 "Retrying an App Executor").
    ///
    /// The SDK never resends under an app executor: each call is one
    /// `execute(_:)`, and the request carries the operation's SPEC §7 policy
    /// for the executor to honour. This applies that policy the way
    /// `DefaultExecutor` does, so an app's runtime doesn't write the retry
    /// rules again:
    ///
    /// - A status in `retryOn` is resent while attempts remain, after the
    ///   response's `Retry-After` when it carries one, else the policy's
    ///   backoff (capped at 30 s, plus up to 100 ms of jitter). So is a 409
    ///   `idempotency_in_progress` to a POST carrying an `Idempotency-Key`,
    ///   under the same key. Any other status, and the last attempt's, is
    ///   returned as it came.
    /// - A thrown error is resent while attempts remain when `isRetryable`
    ///   says so; by default, `ExecutorRetry/isNetworkFailure(_:)`. Anything
    ///   else is thrown at once, as are `ExecutorError`, the SDK's `usage`
    ///   refusal of a request it never sent, and cancellation.
    /// - A request that may not be resent (`idempotent` false) is sent once,
    ///   whatever its policy says, and so is a cache-only read, which reaches
    ///   no origin a resend could change.
    /// - The sleep between attempts ends with the caller's cancellation.
    ///
    /// Each attempt reaches this executor carrying a policy of one attempt, so
    /// wrapping `DefaultExecutor` doesn't multiply its retries. It is optional:
    /// an executor with its own retry rules keeps them and needs none of this.
    /// What it can't do is the SDK's `onRetry` hook, which never fires under an
    /// app executor; the request hooks still see one `execute` per call.
    ///
    /// When this executor implements `PageWalkStaging`, so does the result,
    /// forwarding both calls to it.
    ///
    /// - Parameters:
    ///   - maxDelay: The longest wait before a resend, in seconds, for an app
    ///     with a person waiting; no limit by default. When the next wait
    ///     would be longer, whether `Retry-After` or the backoff (jitter
    ///     included) sets it, the response is returned, or the error thrown,
    ///     at once: a wait is never cut short to resend early. It bounds each
    ///     wait, not the call.
    ///   - isRetryable: Which thrown errors are resent; by default,
    ///     `ExecutorRetry/isNetworkFailure(_:)`.
    public func retrying(
        maxDelay: TimeInterval = .infinity,
        isRetryable: (@Sendable (any Error) -> Bool)? = nil
    ) -> any RequestExecutor {
        let core = RetryingExecutorCore(
            inner: self,
            maxDelay: maxDelay,
            isRetryable: isRetryable ?? ExecutorRetry.isNetworkFailure,
            sleep: RetryingExecutorCore.sleep)
        if let staging = self as? any PageWalkStaging {
            return StagingRetryingExecutor(core: core, staging: staging)
        }
        return RetryingExecutor(core: core)
    }
}

/// What `RequestExecutor/retrying(maxDelay:isRetryable:)` resends by default.
public enum ExecutorRetry {
    /// The thrown failures `DefaultExecutor` resends: a `URLError` (a refused
    /// or lost connection, a timeout, a DNS failure) or the SDK's own
    /// `BasecampError/network(message:cause:)`. A cancellation of either shape
    /// is never resent, whatever this says. An app passing its own predicate
    /// to `retrying(maxDelay:isRetryable:)` can call this for the failures it doesn't
    /// recognise.
    @Sendable public static func isNetworkFailure(_ error: any Error) -> Bool {
        if error is URLError { return true }
        if let basecampError = error as? BasecampError, case .network = basecampError { return true }
        return false
    }
}

/// The resend loop behind `RequestExecutor/retrying(maxDelay:isRetryable:)`.
struct RetryingExecutorCore: Sendable {
    let inner: any RequestExecutor
    var maxDelay: TimeInterval = .infinity
    let isRetryable: @Sendable (any Error) -> Bool
    let sleep: @Sendable (TimeInterval) async throws -> Void

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        let policy = request.retryPolicy
        let cacheOnly = BasecampError.carriesOnlyIfCached(request.headers)
            || request.requestOptions[CachePolicy.Key.self] == .cacheOnly
        let maxAttempts = request.idempotent && !cacheOnly ? max(policy.maxAttempts, 1) : 1

        // Each attempt is one send: a wrapped DefaultExecutor must not run
        // its own loop inside this one.
        var single = request
        single.retryPolicy = RetryConfig(
            maxAttempts: 1, baseDelayMs: policy.baseDelayMs, backoff: policy.backoff, retryOn: policy.retryOn)

        var attempt = 1
        while true {
            let delay: TimeInterval
            do {
                let response = try await inner.execute(single)
                guard attempt < maxAttempts,
                      policy.retryOn.contains(response.status) || Self.isInProgress(response, to: request)
                else { return response }
                delay = HTTPClient.retryDelay(
                    attempt: attempt, baseDelayMs: policy.baseDelayMs, backoff: policy.backoff,
                    retryAfter: BasecampError.parseRetryAfter(
                        response.headers["Retry-After"]
                            ?? response.headers.first {
                                $0.key.caseInsensitiveCompare("Retry-After") == .orderedSame
                            }?.value))
                guard delay <= maxDelay else { return response }
            } catch {
                // A usage refusal was never sent (a configure that touched the
                // Idempotency-Key, say): the call ends here, whatever the
                // predicate says (SPEC §13).
                if let sdkError = error as? BasecampError, case .usage = sdkError { throw error }
                guard attempt < maxAttempts, !(error is ExecutorError), !HTTPClient.isCancellation(error),
                      isRetryable(error) else { throw error }
                delay = HTTPClient.retryDelay(
                    attempt: attempt, baseDelayMs: policy.baseDelayMs, backoff: policy.backoff, retryAfter: nil)
                guard delay <= maxDelay else { throw error }
            }
            try await sleep(delay)
            attempt += 1
        }
    }

    /// A 409 `idempotency_in_progress` to a keyed POST (SPEC §13 "Idempotency
    /// Keys"): the server's first attempt is still running, so it is resent
    /// like a 503, under the same key and attempt budget, after its
    /// `Retry-After`, as `DefaultExecutor` resends it. The inner executor
    /// gets one attempt per send, so this loop is the one that must.
    static func isInProgress(_ response: ExecutorResponse, to request: ExecutorRequest) -> Bool {
        response.status == 409 && request.method.uppercased() == "POST"
            && request.header(IdempotencyKey.headerName) != nil
            && IdempotencyKey.errorCode(response.body) == IdempotencyKey.inProgress
    }

    static let sleep: @Sendable (TimeInterval) async throws -> Void = { seconds in
        try await Task.sleep(nanoseconds: HTTPClient.sleepNanoseconds(seconds))
    }
}

struct RetryingExecutor: RequestExecutor {
    let core: RetryingExecutorCore

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        try await core.execute(request)
    }

    var supportsUploadProgress: Bool { core.inner.supportsUploadProgress }
}

struct StagingRetryingExecutor: RequestExecutor, PageWalkStaging {
    let core: RetryingExecutorCore
    let staging: any PageWalkStaging

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        try await core.execute(request)
    }

    var supportsUploadProgress: Bool { core.inner.supportsUploadProgress }

    func beginWalk(_ id: String) async {
        await staging.beginWalk(id)
    }

    func finishWalk(_ id: String, commit: Bool) async {
        await staging.finishWalk(id, commit: commit)
    }
}
