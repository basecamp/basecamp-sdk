from __future__ import annotations

import random
import time
from collections.abc import Callable

import httpx

from basecamp import _consistency, _security
from basecamp import request_options as _request_options
from basecamp._consistency import Consistency, KeyedCall
from basecamp._executor_http import build_api_url, retry_policy_for
from basecamp._version import API_VERSION, VERSION
from basecamp.config import policy_backoff, saturating_backoff
from basecamp.errors import (
    ApiError,
    AuthError,
    BasecampError,
    NetworkError,
    RateLimitError,
    UsageError,
    error_from_response,
    only_if_cached,
    outcome_unknown_from_response,
)
from basecamp.executor import ExecutorRequest, RequestBody, RetryPolicy
from basecamp.hooks import BasecampHooks, RequestInfo, RequestResult, safe_hook
from basecamp.request_options import RequestOptions


class HttpClient:
    """Sync HTTP client with retry, auth injection, and error mapping."""

    USER_AGENT = f"basecamp-sdk-python/{VERSION} (api:{API_VERSION})"

    def __init__(
        self,
        config,
        auth,
        hooks: BasecampHooks | None = None,
        *,
        user_agent: str | None = None,
        metadata: dict | None = None,
        transport: httpx.BaseTransport | None = None,
        consistency: Consistency | None = None,
    ):
        self._config = config
        # The client's jar and its API origin's key support (SPEC section 13).
        # None for a DefaultExecutor's own engine: under a client, the client
        # attached the tokens and the key and reads what comes back, so the
        # engine sends the request as given and returns the response unchanged.
        self._consistency = consistency
        # SPEC section 13 "Probe on ambiguity": sends the client's one
        # GetMyProfile on an account, through the generated operation. The
        # Client installs it; a DefaultExecutor's engine has none.
        self.prober: Callable[[str], None] | None = None
        self._auth = auth
        self._hooks = hooks or BasecampHooks()
        self._metadata = metadata or {}
        self._user_agent = user_agent or self.USER_AGENT
        # The caller's connection layer, kept for download hop 2 (SPEC
        # section 14 "Hop Transports"): an httpx transport sits below auth,
        # cookies, default headers and event hooks, so it carries none of
        # them to the storage host.
        self._transport = transport
        self._client = httpx.Client(
            timeout=httpx.Timeout(config.timeout, connect=10.0),
            follow_redirects=False,
            transport=transport,
        )

    @property
    def base_url(self) -> str:
        return self._config.base_url

    @property
    def signed_transport(self) -> httpx.BaseTransport | None:
        """The transport download hop 2 runs on: the caller's, or None for the SDK's own."""
        return self._transport

    def get(
        self,
        url: str,
        *,
        params: dict | None = None,
        operation: str | None = None,
        info: object = None,
        request_options: RequestOptions | None = None,
    ) -> httpx.Response:
        url = self._build_url(url)
        request_options = _request_options.effective(request_options)
        if _consistency.PROBING.get():
            # The support probe is one request: no retry, no 401 replay.
            response = self._single_request(
                "GET", url, params=params, operation=operation, request_options=request_options, refresh_replay=False
            )
        else:
            response = self._request_with_retry(
                "GET", url, params=params, operation=operation, request_options=request_options
            )
        # Judged by the URL the response answered: off the API origin, unknown.
        _consistency.require_fresh(
            "GET",
            response,
            request_options,
            cache_only=_consistency.sent_cache_only(response.request),
            on_origin=_security.same_origin(str(response.request.url), self._config.base_url),
        )
        return response

    def get_absolute(self, url: str, *, params: dict | None = None) -> httpx.Response:
        if not _security.permits_cleartext(url, self._config.development_http_hosts):
            _security.require_https(url, "URL")
        # Cross-origin is permitted only for the trusted Launchpad authorization
        # endpoint; any other foreign origin still trips the same-origin guard so
        # the bearer token never leaks off the configured host.
        allow_cross_origin = url == _security.LAUNCHPAD_AUTHORIZATION_URL
        return self._request_with_retry("GET", url, params=params, allow_cross_origin=allow_cross_origin)

    def post(
        self,
        url: str,
        *,
        json_body: dict | None = None,
        operation: str | None = None,
        info: object = None,
        request_options: RequestOptions | None = None,
    ) -> httpx.Response:
        url = self._build_url(url)
        request_options = _request_options.effective(request_options)
        return self._mutation("POST", url, json_body=json_body, operation=operation, request_options=request_options)

    def put(
        self,
        url: str,
        *,
        json_body: dict | None = None,
        operation: str | None = None,
        info: object = None,
        request_options: RequestOptions | None = None,
    ) -> httpx.Response:
        url = self._build_url(url)
        request_options = _request_options.effective(request_options)
        return self._mutation("PUT", url, json_body=json_body, operation=operation, request_options=request_options)

    def delete(
        self,
        url: str,
        *,
        params: dict | None = None,
        operation: str | None = None,
        info: object = None,
        request_options: RequestOptions | None = None,
    ) -> httpx.Response:
        url = self._build_url(url)
        request_options = _request_options.effective(request_options)
        return self._mutation("DELETE", url, params=params, operation=operation, request_options=request_options)

    def post_raw(
        self,
        url: str,
        *,
        content: bytes | RequestBody,
        content_type: str,
        params: dict | None = None,
        operation: str | None = None,
        info: object = None,
        request_options: RequestOptions | None = None,
        method: str = "POST",
    ) -> httpx.Response:
        url = self._build_url(url)
        request_options = _request_options.effective(request_options)
        return self._mutation(
            method,
            url,
            params=params,
            content=content,
            content_type=content_type,
            operation=operation,
            request_options=request_options,
        )

    def request_multipart(
        self,
        method: str,
        url: str,
        *,
        field: str,
        content: bytes,
        filename: str,
        content_type: str,
        params: dict | None = None,
        operation: str | None = None,
        info: object = None,
        request_options: RequestOptions | None = None,
    ) -> httpx.Response:
        url = self._build_url(url)
        request_options = _request_options.effective(request_options)
        # Sanitize user-provided values to prevent CRLF header injection
        safe_filename = filename.replace("\r", "").replace("\n", "")
        safe_content_type = content_type.replace("\r", "").replace("\n", "")
        files = {field: (safe_filename, content, safe_content_type)}
        return self._mutation(
            method, url, params=params, files=files, operation=operation, request_options=request_options
        )

    def get_download(self, url: str) -> httpx.Response:
        """Authenticated hop-1 GET for the download flow (SPEC section 14).

        Retries network errors plus the declared DOWNLOAD_RETRY_ON statuses —
        never 500 — under the public max_retries total-attempt cap, floored at
        one. DownloadURL has no behavior-model entry, so the policy is passed
        directly rather than looked up by operation.
        """
        url = self._build_url(url)
        # download=True projects this flow's hooks and transport errors (SPEC
        # section 9): the caller's URL can smuggle a signed query through the
        # rewrite into hop 1, and an httpx error retains the request it failed
        # on. The wire request keeps the query; only the renderings are
        # projected.
        return self._request_with_retry("GET", url, retry_on=self.DOWNLOAD_RETRY_ON, accept=None, download=True)

    def execute(self, request: ExecutorRequest) -> httpx.Response:
        """Send an ExecutorRequest through this stack (DefaultExecutor's engine).

        Today's policy, chosen as the request methods above choose it: a GET
        takes the retry loop, a mutation retries only when its operation is
        marked idempotent, the download hop uses its declared set. The final
        response comes back whatever its status; only a failure to get one
        (network, usage) raises.
        """
        download = request.operation_id == "DownloadURL"
        allow_cross_origin = request.url == _security.LAUNCHPAD_AUTHORIZATION_URL
        options = _request_options.effective(request.request_options)
        kwargs: dict = {
            "content": request.body,
            "prepared_headers": dict(request.headers),
            "allow_cross_origin": allow_cross_origin,
            "download": download,
            "request_options": options,
        }
        method = request.method.upper()
        operation = request.operation_id
        # SPEC section 13: the default executor honours the whole policy it is
        # handed; a request built by hand without one gets the operation's.
        policy = request.retry_policy
        if policy is None and (operation or download):
            meta = {} if download else (self._metadata.get(operation) or {})
            policy = retry_policy_for(
                meta, method, download=download, cap=self._config.max_retries, base_delay=self._config.base_delay
            )
        try:
            # ``idempotent`` is the request's word on whether a resend is safe:
            # a request marked otherwise is sent once, whatever its method, and
            # one marked so takes its policy (or the client default) whatever
            # its method or operation.
            if request.idempotent:
                return self._request_with_retry(
                    method,
                    request.url,
                    operation=None if download else operation,
                    retry_on=self.DOWNLOAD_RETRY_ON if download else None,
                    policy=policy,
                    # A keyed create the client built while its origin
                    # honours keys also retries a 409 idempotency_in_progress
                    # (SPEC section 13 "Retry"). Only a create's: a natively
                    # idempotent POST is retried on its declared set alone,
                    # whatever key a caller sent.
                    retry_in_progress=(
                        _consistency.header(request.headers, "idempotency-key") is not None
                        and _consistency.keyed_post(method, operation, self._metadata.get(operation or ""))
                    ),
                    **kwargs,
                )
            return self._single_request(method, request.url, **kwargs)
        except BasecampError as e:
            response = getattr(e, "_basecamp_response", None)
            if response is not None:
                return response
            raise

    def close(self) -> None:
        self._client.close()

    # -- internal --

    def _mutation(
        self,
        method: str,
        url: str,
        *,
        operation: str | None = None,
        request_options: RequestOptions | None = None,
        **send,
    ) -> httpx.Response:
        keyed = self._keyed_call(method, operation, request_options)
        if keyed is not None:
            return self._keyed_request(
                method, url, keyed=keyed, operation=operation, request_options=request_options, **send
            )
        if operation and self._is_retryable_operation(operation):
            return self._request_with_retry(method, url, operation=operation, request_options=request_options, **send)
        return self._single_request(method, url, request_options=request_options, operation=operation, **send)

    def _keyed_call(self, method: str, operation: str | None, options: RequestOptions | None) -> KeyedCall | None:
        """SPEC section 13 "Which requests carry a key": a POST of a generated, non-idempotent operation.

        Its key is the caller's (validated when the options were built) or a
        UUIDv7 minted here, once per call, outside the retry and 401 replay
        loops. Only the client's own stack mints; a DefaultExecutor's engine
        sends the request it was handed.
        """
        if self._consistency is None:
            return None
        if not _consistency.keyed_post(method, operation, self._metadata.get(operation or "")):
            return None
        return _consistency.keyed_call(options)

    def _keyed_request(self, method: str, url: str, *, keyed: KeyedCall, **kwargs) -> httpx.Response:
        """A keyed create: the retry loop, eligible only while the origin honours keys (SPEC section 7 Gate 2).

        Every error it fails with carries the key its last request sent.
        """
        try:
            return self._request_with_retry(method, url, keyed=keyed, **kwargs)
        except BasecampError as e:
            # An error its request reported carries the key that request
            # sent (none, when configure removed it); any other, the call's.
            reported = getattr(e, _consistency.KEY_REPORTED_ATTR, False)
            if not reported and e.idempotency_key is None and keyed.sending is not None:
                e.idempotency_key = keyed.sending
            raise

    def _keyed_eligible(self, keyed: KeyedCall) -> bool:
        """Read at each retry decision: the origin honours keys, and this is not the keyless resend."""
        return not keyed.resent and self._consistency is not None and self._consistency.honoured()

    def _keyed_retryable(
        self, keyed: KeyedCall, error: BasecampError, operation: str | None, url: str, *, can_resend: bool
    ) -> bool:
        """Whether a keyed create retries after ``error``, probing the origin first when that can decide it.

        SPEC section 13 "Probe on ambiguity": a lost response (a network error
        once the request may have been sent; never a status, a 5xx included),
        while the origin's support is unknown, sends one GetMyProfile on the
        create's account. A lost response is what an honoured origin resends. If that leaves
        the origin honoured, the create retries under the same key, the failed
        attempt counted. At most one probe per call, and only when the call
        could still resend (``can_resend``): an attempt is left in its budget,
        which a client that retries nothing, a body that sends once and an
        operation declared single-shot all leave at none. The call's time is
        never spent here: a timeout is httpx's, per attempt, and a caller's
        cancellation (async) is a ``CancelledError`` that never reaches this
        decision.
        """
        if _consistency.key_altered(error):
            # configure removed or replaced the call's key: a resend would not
            # carry the key that makes it safe, so nothing resends or probes.
            return False
        consistency = self._consistency
        if (
            can_resend
            and not keyed.resent
            and not keyed.probed
            and consistency is not None
            and consistency.support_unknown()
            and self.prober is not None
            and _consistency.lost_response(error)
        ):
            account = _consistency.account_of(url, self._config.base_url)
            if account is not None:
                keyed.probed = True
                self.prober(account)
        if not self._keyed_eligible(keyed):
            return False
        if isinstance(error, NetworkError):
            return True
        if _consistency.in_progress(error):
            return True
        return operation is not None and error.http_status in self._operation_retry_on(operation)

    def _request_with_retry(
        self,
        method: str,
        url: str,
        *,
        params: dict | None = None,
        json_body: dict | None = None,
        content: bytes | RequestBody | None = None,
        content_type: str | None = None,
        files: dict | None = None,
        prepared_headers: dict[str, str] | None = None,
        allow_cross_origin: bool = False,
        operation: str | None = None,
        retry_on: frozenset[int] | None = None,
        policy: RetryPolicy | None = None,
        accept: str | None = "application/json",
        download: bool = False,
        request_options: RequestOptions | None = None,
        retry_in_progress: bool = False,
        keyed: KeyedCall | None = None,
    ) -> httpx.Response:
        # max_retries is a TOTAL attempt count (config validation guarantees it
        # is >= 0). 0 is accepted as a compatibility exception and means a single
        # attempt with no retry.
        max_attempts = self._config.max_retries if self._config.max_retries > 0 else 1
        max_attempts = self._apply_operation_retry_max(operation, max_attempts)
        if RequestBody._sends_once(content):
            # A body that can be opened once is sent once: no retry, and no
            # refresh for a replay it cannot make (SPEC section 18).
            max_attempts = 1
        if policy is not None:
            # An executor request's own policy (SPEC section 13), which the SDK
            # filled under this cap and a wrapper may have narrowed.
            max_attempts = min(max_attempts, max(policy.max_attempts, 1))
            retry_on = policy.retry_on
        attempt = 0
        refreshed_once = False
        last_error: BasecampError | None = None
        # The error the previous attempt ended with: the call's error if a
        # resend is refused because configure changed its key.
        previous: BasecampError | None = None

        while True:
            attempt += 1
            if attempt > max_attempts:
                break

            # Each except suite only CLASSIFIES the attempt; the retry side
            # effects run below, outside every handler. An exception raised
            # inside an except suite bypasses that try's sibling handlers, so
            # refreshing there would let a NetworkError from the token endpoint
            # escape the loop with budget still on the table.
            error: BasecampError | None = None
            stale_auth: AuthError | None = None
            refused_resend: BasecampError | None = None
            try:
                return self._single_request(
                    method,
                    url,
                    params=params,
                    json_body=json_body,
                    content=content,
                    content_type=content_type,
                    files=files,
                    prepared_headers=prepared_headers,
                    attempt=attempt,
                    allow_cross_origin=allow_cross_origin,
                    accept=accept,
                    refresh_replay=False,
                    download=download,
                    request_options=request_options,
                    operation=operation,
                    idempotency_key=keyed.sending if keyed is not None else None,
                    resend_of=previous,
                )
            except _consistency.ResendKeyChanged as e:
                # SPEC section 13: a resend whose configure hook changed the
                # key was never sent; the call ends with the previous
                # attempt's error, raised below, outside every handler.
                refused_resend = e.previous
            except AuthError as e:
                # SPEC §4: the refresh replay is a request on the wire, so it
                # spends an attempt from THIS budget rather than an uncounted
                # one inside the single-request primitive. max_retries is a
                # total attempt count (#461), and a cap of one means one
                # request whatever would have caused the second.
                #
                # The budget is checked BEFORE refresh() so a rotation is never
                # burned on an attempt the loop has no room to make.
                # A create whose key configure altered is sent once: no replay.
                if (
                    refreshed_once
                    or e.http_status != 401
                    or RequestBody._sends_once(content)
                    or _consistency.key_altered(e)
                ):
                    raise
                if attempt >= max_attempts:
                    # A keyed create not retry-eligible is one request plus
                    # its one 401 replay, as every other non-idempotent
                    # mutation's (SPEC §4): the replay goes past the budget.
                    if keyed is None or self._keyed_eligible(keyed):
                        raise
                    max_attempts = attempt + 1
                stale_auth = e
            except (RateLimitError, NetworkError, ApiError) as e:
                error = e
            except BasecampError as e:
                # SPEC section 13 "Refusals": a 400 idempotency_unsupported
                # refusing the key the SDK minted is sent once more without
                # it: a new request outside the attempt budget, never retried
                # itself (keyed.resent makes the call ineligible).
                if keyed is None or not keyed.refused_unsupported(e) or RequestBody._sends_once(content):
                    raise
                keyed.resent = True
                max_attempts = attempt + 1
                previous = e
                continue

            if refused_resend is not None:
                raise refused_resend

            if stale_auth is not None:
                # SPEC §4 tracks refresh with an "attempted" boolean, not a
                # "succeeded" one, so mark it BEFORE invoking the provider: a
                # refresh that throws still counts as the one attempt this
                # request gets. Otherwise a transient token-endpoint failure
                # lets the NEXT 401 in the same request call refresh() again —
                # and if the first call reached the server and rotated the
                # token before its response was lost, the second spends a
                # refresh token that is already dead.
                refreshed_once = True
                try:
                    tp = getattr(self._auth, "token_provider", None)
                    refreshed = bool(tp and getattr(tp, "refreshable", False) and tp.refresh())
                except (RateLimitError, NetworkError, ApiError) as e:
                    # A token endpoint that times out is a transient failure of
                    # this attempt, not a terminal auth fault: it retries under
                    # the same budget, exactly as it did when the replay lived
                    # inside _single_request.
                    error = e
                else:
                    if not refreshed:
                        raise stale_auth
                    # No backoff: the token is fresh, and the server never asked
                    # us to wait. The replay still costs the attempt counted above.
                    previous = stale_auth
                    continue

            if error is not None:
                retryable = (
                    self._keyed_retryable(keyed, error, operation, url, can_resend=attempt < max_attempts)
                    if keyed is not None
                    else self._is_retryable_error(
                        error, operation, retry_on=retry_on, retry_in_progress=retry_in_progress
                    )
                )
                if not retryable:
                    raise error
                last_error = error
                previous = error
                if attempt >= max_attempts:
                    break
                delay = self._calculate_delay(attempt, error.retry_after, policy)
                safe_hook(
                    self._hooks.on_retry,
                    RequestInfo(method=method, url=_security.display_url(url) if download else url, attempt=attempt),
                    attempt + 1,
                    error,
                    delay,
                )
                time.sleep(delay)

        if last_error:
            raise last_error
        noun = "attempt" if max_attempts == 1 else "attempts"
        raise ApiError(f"Request failed after {max_attempts} {noun}")

    def _single_request(
        self,
        method: str,
        url: str,
        *,
        params: dict | None = None,
        json_body: dict | None = None,
        content: bytes | RequestBody | None = None,
        content_type: str | None = None,
        files: dict | None = None,
        prepared_headers: dict[str, str] | None = None,
        attempt: int = 1,
        _retry_count: int = 0,
        allow_cross_origin: bool = False,
        accept: str | None = "application/json",
        refresh_replay: bool = True,
        download: bool = False,
        request_options: RequestOptions | None = None,
        operation: str | None = None,
        idempotency_key: str | None = None,
        resend_of: BasecampError | None = None,
    ) -> httpx.Response:
        if not allow_cross_origin and not (
            _security.is_localhost(url) or _security.same_origin(url, self._config.base_url)
        ):
            raise UsageError(
                f"Refusing to send credentials to a different origin than base URL: {_security.truncate(url)}"
            )
        # download: the SPEC section 9 projection for a URL whose query can
        # carry a credential (download hop 1) — hooks see origin+path, and a
        # transport error is severed below; the wire request keeps url.
        info = RequestInfo(method=method, url=_security.display_url(url) if download else url, attempt=attempt)
        safe_hook(self._hooks.on_request_start, info)
        start = time.monotonic()

        severed: NetworkError
        sending = idempotency_key
        transport_cause: BaseException | None
        try:
            if prepared_headers is not None:
                # An ExecutorRequest's headers (DefaultExecutor.execute): sent as
                # given, caller headers included, with auth added below.
                headers = dict(prepared_headers)
            else:
                headers = self._request_headers(accept)
                if content_type:
                    headers["Content-Type"] = content_type
                if idempotency_key is not None:
                    headers["Idempotency-Key"] = idempotency_key
            # The client's own requests only: an ExecutorRequest's headers
            # already carry what the client above attached.
            # SPEC section 13: tokens go only to the API origin, and only its
            # responses are captured, judged or read for key support. Decided per hop,
            # by this request's own URL (download hop 2 is another origin).
            on_origin = not allow_cross_origin and _security.same_origin(url, self._config.base_url)
            outgoing = (
                self._consistency.attach(
                    method,
                    headers,
                    request_options,
                    cache_only=_consistency.cache_only(request_options),
                    on_origin=on_origin,
                )
                if self._consistency is not None and prepared_headers is None
                else None
            )
            if isinstance(content, RequestBody):
                if prepared_headers is None:
                    headers["Content-Type"] = content_type or content.content_type or "application/octet-stream"
                length = content.length
                if length is not None:
                    # An explicit length keeps httpx from chunking the stream.
                    headers["Content-Length"] = str(length)
                # Opened afresh for every send: each retry attempt and the 401
                # replay re-read the file or call the stream factory again.
                send_content: object = (
                    content.data if content.kind == "bytes" and content.on_progress is None else content.chunks()
                )
            else:
                send_content = content
            unauthenticated = dict(headers)
            self._auth.authenticate(headers)
            _request_options.refuse_unsendable_credentials(unauthenticated, headers)

            request = self._client.build_request(
                method,
                url,
                headers=headers,
                params=params,
                json=json_body,
                content=send_content,  # type: ignore[arg-type]
                files=files,
            )
            # SPEC section 13: the caller's headers and configure hook go on
            # last, after the SDK's own header decisions (auth included), on
            # every attempt, replay and page; the transport finds the options
            # in request.extensions. None (the empty default) touches nothing.
            if request_options is not None:
                _request_options.apply(request, request_options, set_headers=prepared_headers is None)
            # A keyed create reports, and retries under, the key its request
            # actually carries: configure may have removed or replaced it.
            sending = _consistency.sent_key(request, idempotency_key)
            # SPEC section 13, judged once per attempt on the request as
            # configured, before anything is sent: a resend whose key
            # configure changed is never sent, and a request configure made
            # cache-only is cache-only to every consumer below and to the
            # require check above (sent_cache_only of response.request).
            _consistency.check_resend_key(resend_of, idempotency_key, request)
            cache_only = _consistency.sent_cache_only(request)
            response = self._client.send(request)
            # SPEC section 13: read before anything is decoded or mapped, so a
            # 204 and an error response capture alike, and every API-origin
            # response, to any request, tells the client its key support. A
            # cache-only answer (the request as sent carries only-if-cached,
            # whoever put it there) never reached the origin: it replays an
            # old response's headers, so it captures no token and says
            # nothing about key support now.
            if self._consistency is not None and on_origin and not cache_only:
                if outgoing is not None:
                    self._consistency.received(outgoing, response.headers)
                self._consistency.observe(response.status_code, response.headers)

            # A 3xx is an error too, except on download hop 1, whose redirect the
            # download flow follows itself (SPEC section 14). The client never
            # follows a redirect of an API request (follow_redirects=False), so a
            # cross-origin one carries no credential anywhere; it is surfaced and
            # mapped (SPEC section 13 "Redirect Handling", section 6), never
            # handed to a decoder as if it were the answer.
            if response.status_code >= 400 or (response.status_code >= 300 and not download):
                error = self._handle_error(response, sending)
                _consistency.report_sent_key(error, idempotency_key, sending)
                # DefaultExecutor.execute returns the final response for any
                # status rather than raising; the loop's last word carries it.
                error._basecamp_response = _security.detached_response(response)  # type: ignore[attr-defined]
                # 401 replay for callers that come here directly (mutations),
                # which have no retry loop to own it. _request_with_retry
                # passes refresh_replay=False and replays from the loop so the
                # extra request draws from the attempt budget (SPEC §4).
                if (
                    refresh_replay
                    and isinstance(error, AuthError)
                    and error.http_status == 401
                    and _retry_count < 1
                    and not RequestBody._sends_once(content)
                ):
                    tp = getattr(self._auth, "token_provider", None)
                    if tp and getattr(tp, "refreshable", False) and tp.refresh():
                        return self._single_request(
                            method,
                            url,
                            params=params,
                            json_body=json_body,
                            content=content,
                            content_type=content_type,
                            files=files,
                            prepared_headers=prepared_headers,
                            attempt=attempt,
                            _retry_count=_retry_count + 1,
                            allow_cross_origin=allow_cross_origin,
                            accept=accept,
                            refresh_replay=refresh_replay,
                            download=download,
                            request_options=request_options,
                            operation=operation,
                            idempotency_key=idempotency_key,
                        )
                raise error

            duration = time.monotonic() - start
            safe_hook(
                self._hooks.on_request_end, info, RequestResult(status_code=response.status_code, duration=duration)
            )
            return response

        except BasecampError as e:
            duration = time.monotonic() - start
            safe_hook(self._hooks.on_request_end, info, RequestResult(duration=duration, error=e))
            raise
        except httpx.HTTPError as e:
            duration = time.monotonic() - start
            # The httpx error retains the request it failed on, Authorization
            # included, and on a download hop 1 any signed query in its URL
            # (SPEC section 9), where the error is fixed and unchained. Every
            # other request keeps the diagnostic, scrubbed.
            error = NetworkError("Network error") if download else NetworkError(f"Connection failed: {e}")
            _consistency.keyed_network_error(error, e, sending)
            _consistency.report_sent_key(error, idempotency_key, sending)
            safe_hook(self._hooks.on_request_end, info, RequestResult(duration=duration, error=error))
            # Raised below, outside this handler, so __context__ keeps
            # nothing; __cause__ is the httpx error's scrubbed stand-in
            # (_security.scrubbed_cause), or nothing on a download.
            severed = error
            transport_cause = None if download else _security.scrubbed_cause(e)
        except _consistency.ResendKeyChanged as e:
            # Never sent: the request ends with the error the call ends with.
            safe_hook(
                self._hooks.on_request_end, info, RequestResult(duration=time.monotonic() - start, error=e.previous)
            )
            raise
        except Exception as e:
            # Anything else the send raised (a configure hook, a body file
            # that will not open, a stream factory) is the caller's own error,
            # raised as it is; the request still ends for the hooks.
            safe_hook(self._hooks.on_request_end, info, RequestResult(duration=time.monotonic() - start, error=e))
            raise
        except BaseException:
            # An interrupt propagates as it is; the request still ends.
            safe_hook(self._hooks.on_request_end, info, RequestResult(duration=time.monotonic() - start))
            raise

        raise severed from transport_cause

    def _handle_error(self, response: httpx.Response, idempotency_key: str | None = None) -> BasecampError:
        body = response.content[: _security.MAX_ERROR_BODY_BYTES] if response.content else None
        if idempotency_key is not None:
            # SPEC section 13 "Refusals": a keyed create's 409 or 410 refusal
            # whose outcome is unknown; any other error carries the key too.
            refusal = outcome_unknown_from_response(response.status_code, body, dict(response.headers), idempotency_key)
            if refusal is not None:
                return refusal
        # A response built without a request (a test double, a transport's
        # own) has none to read: no Cache-Control decision, no URL to resolve
        # a Location against.
        try:
            cache_control = response.request.headers.get("cache-control")
            request_url: str | None = str(response.request.url)
        except RuntimeError:
            cache_control = None
            request_url = None
        error = error_from_response(
            response.status_code,
            body,
            dict(response.headers),
            request_only_if_cached=only_if_cached(cache_control),
            request_url=request_url,
        )
        error.idempotency_key = idempotency_key
        return error

    def _request_headers(self, accept: str | None = "application/json") -> dict[str, str]:
        # accept=None is the binary-download carve-out (SPEC section 14): hop 1
        # sends Authorization and User-Agent only, because it is not a JSON API
        # call. Every other caller keeps the JSON Accept.
        headers = {"User-Agent": self._user_agent}
        if accept is not None:
            headers["Accept"] = accept
        return headers

    def _build_url(self, path: str) -> str:
        return build_api_url(path, self._config.base_url, self._config.development_http_hosts)

    def _calculate_delay(
        self, attempt: int, server_retry_after: int | None = None, policy: RetryPolicy | None = None
    ) -> float:
        # Retry-After is server-directed and exempt from the ceiling (SPEC
        # section 7); only the locally-computed term saturates.
        if server_retry_after and server_retry_after > 0:
            return float(server_retry_after)
        # An executor request's own delay and curve (SPEC section 13).
        base = policy_backoff(policy, attempt) if policy else saturating_backoff(self._config.base_delay, attempt)
        # Backoff jitter spreads retries; it is a fairness device, not a security primitive.
        jitter = random.random() * self._config.max_jitter  # noqa: S311
        return base + jitter

    def _is_retryable_operation(self, operation: str) -> bool:
        op_meta = self._metadata.get(operation, {})
        return op_meta.get("idempotent", False)

    # behavior-model.json's declared default, used when an operation carries no
    # retry_on of its own.
    DEFAULT_RETRY_ON = frozenset({429, 503})

    # SPEC section 14's declared hop-1 set for downloads: a carve-out from the
    # ungoverned GET taxonomy (which retries 500). Authoritative in BOTH
    # directions, like an operation's declared retry_on.
    DOWNLOAD_RETRY_ON = frozenset({429, 502, 503, 504})

    def _is_retryable_error(
        self,
        error: BasecampError,
        operation: str | None,
        *,
        retry_on: frozenset[int] | None = None,
        retry_in_progress: bool = False,
    ) -> bool:
        # SPEC section 13 "Retry": on a retry-eligible keyed POST, a 409
        # idempotency_in_progress is the first attempt still running. Any other
        # 409 stays final, as the declared set below leaves it.
        if retry_in_progress and _consistency.in_progress(error):
            return True
        # A network error carries no HTTP status, so the declared status set does
        # not apply; SPEC section 7's network-error rule governs, and errors.py's
        # classification is the right signal there.
        if error.http_status is None:
            return error.retryable
        # An explicit declared set (the download flow) is authoritative in both
        # directions, exactly like an operation's declared retry_on below.
        if retry_on is not None:
            return error.http_status in retry_on
        # No operation id means no behavior-model metadata — today only the
        # Launchpad authorization GET issued by get_absolute(). Non-Smithy
        # traffic keeps its pre-Smithy retry contract; applying the generated
        # gate here would impose API policy on OAuth authorization traffic.
        if operation is None:
            return error.retryable
        # For a governed operation the DECLARED set is authoritative in BOTH
        # directions. It must not be widened by errors.py (which marks
        # 500/502/503/504 retryable for the caller's benefit), and it must not be
        # vetoed by it either: if an operation declares a status retryable, a
        # future errors.py classifying that status non-retryable must not
        # silently disable the declared retry.
        return error.http_status in self._operation_retry_on(operation)

    def _operation_retry_on(self, operation: str) -> frozenset[int]:
        retry = (self._metadata.get(operation) or {}).get("retry") or {}
        statuses = retry.get("retry_on")
        # `is None`, not truthiness: an operation that declares `retry_on: []`
        # means "never retry on any status", which is not the same as declaring
        # nothing. Collapsing the two would silently re-enable 429/503 retries on
        # an operation that opted out.
        if statuses is None:
            return self.DEFAULT_RETRY_ON
        return frozenset(statuses)

    def _apply_operation_retry_max(self, operation: str | None, max_attempts: int) -> int:
        # Apply the per-operation retry ceiling from metadata as an upper bound on
        # attempts: effective = min(client cap, operation's retry.max). The
        # ceiling can only reduce attempts below the client-configured cap, never
        # raise them, so a client that lowered its cap is still honored. An
        # operation with no metadata (or no retry.max) leaves the cap unchanged.
        if not operation:
            return max_attempts
        op_max = self._metadata.get(operation, {}).get("retry", {}).get("max")
        if isinstance(op_max, int) and 0 < op_max < max_attempts:
            return op_max
        return max_attempts
