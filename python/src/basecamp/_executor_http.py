"""The executor-backed twin of ``HttpClient`` / ``AsyncHttpClient`` (SPEC section 13).

A client built with ``executor=`` gets one of these as ``client.http``. It has the
same request methods the services call, so generated operations, walks and
composites reach it unchanged, but each call (each page) is exactly one
``executor.execute``: no auth, no retry, no redirect policy. It builds the
request the default stack would build (URL with query, JSON or multipart body,
the descriptive headers, the caller's validated headers), fires the request
hooks once with attempt 1, and maps what comes back as SPEC section 6 does.
"""

from __future__ import annotations

import dataclasses
import time
from collections.abc import Iterable, Mapping
from typing import Any

import httpx

from basecamp import _consistency, _security
from basecamp import request_options as _request_options
from basecamp._consistency import Consistency, KeyedCall, Outgoing
from basecamp._version import API_VERSION, VERSION
from basecamp.errors import (
    BasecampError,
    CacheMissError,
    NetworkError,
    UsageError,
    error_from_response,
    only_if_cached,
    outcome_unknown_from_response,
)
from basecamp.executor import (
    ExecutorCacheMiss,
    ExecutorRequest,
    ExecutorResponse,
    ExecutorTimeout,
    RequestBody,
    RetryPolicy,
)
from basecamp.hooks import BasecampHooks, OperationInfo, RequestInfo, RequestResult, safe_hook
from basecamp.request_options import RequestOptions, _is_async_callable

_IDEMPOTENT_METHODS = frozenset({"GET", "HEAD", "PUT", "DELETE"})

_DOWNLOAD_INFO = OperationInfo(service="Account", operation="DownloadURL", resource_type="download")


def build_api_url(path: str, base_url: str, development_hosts: Iterable[str] = frozenset()) -> str:
    """Join a path onto the base URL, or check an absolute one (shared with HttpClient).

    An absolute http URL passes on localhost, as before, or on a listed
    development host that is also the base URL's origin: a development host is
    exempt from HTTPS only, never from the same-origin rule.
    """
    # Schemes are case-insensitive (RFC 3986): detect absolute URLs on a
    # lowercased copy so HTTPS://... is not mis-joined onto the base URL.
    lower_path = path.lower()
    if lower_path.startswith("https://"):
        if _security.is_localhost(path) or _security.same_origin(path, base_url):
            return path
        raise UsageError(f"URL origin does not match configured base URL: {_security.truncate(path)}")
    if lower_path.startswith("http://"):
        if not _security.permits_cleartext(path, development_hosts):
            raise UsageError(f"URL must use HTTPS: {_security.truncate(path)}")
        if not (_security.is_localhost(path) or _security.same_origin(path, base_url)):
            raise UsageError(f"URL origin does not match configured base URL: {_security.truncate(path)}")
        return path
    if not path.startswith("/"):
        path = f"/{path}"
    return f"{base_url}{path}"


#: behavior-model.json's declared defaults, for an operation that names none.
_DEFAULT_RETRY_MAX = 3
_DEFAULT_RETRY_ON = frozenset({429, 503})
_DEFAULT_BASE_DELAY_MS = 1000
_DEFAULT_BACKOFF = "exponential"
#: SPEC section 14's declared hop-1 set for downloads.
_DOWNLOAD_RETRY_ON = frozenset({429, 502, 503, 504})


def retry_policy_for(
    op_meta: Mapping[str, Any],
    method: str,
    *,
    download: bool = False,
    cap: int | None = None,
    base_delay: float | None = None,
    honoured: bool = False,
) -> RetryPolicy:
    """The operation's own retry policy, from the metadata the default stack reads.

    Retry-eligible exactly as the default stack decides: a GET (every GET takes
    the retry loop), an operation the behavior model marks idempotent, or a
    keyed create built while the client's API origin honours ``Idempotency-Key``
    (``honoured``, SPEC section 7 Gate 2). Not eligible means ``max_attempts == 1``.
    """
    retry = op_meta.get("retry") or {}
    eligible = method.upper() == "GET" or bool(op_meta.get("idempotent", False)) or honoured
    declared_max = retry.get("max")
    # Under the client's cap (SPEC section 13): the declared ceiling only lowers it.
    limit = max(cap, 1) if isinstance(cap, int) else _DEFAULT_RETRY_MAX
    max_attempts = min(limit, declared_max) if isinstance(declared_max, int) and declared_max > 0 else limit
    statuses = retry.get("retry_on")
    if download:
        retry_on = _DOWNLOAD_RETRY_ON
    elif statuses is None:
        retry_on = _DEFAULT_RETRY_ON
    else:
        retry_on = frozenset(statuses)
    return RetryPolicy(
        max_attempts=max_attempts if eligible else 1,
        retry_on=retry_on,
        # The client's base delay, which is what the default stack waits; an
        # operation's declared base delay is not applied at runtime today.
        base_delay_ms=int(base_delay * 1000) if base_delay is not None else _DEFAULT_BASE_DELAY_MS,
        backoff=str(retry.get("backoff", _DEFAULT_BACKOFF)),
    )


def check_sync_executor(executor: object) -> None:
    execute = getattr(executor, "execute", None)
    if not callable(execute):
        raise UsageError("executor must have an execute(request) method")
    if _is_async_callable(execute):
        raise UsageError("Client(executor=...) needs a sync execute(); give an async executor to AsyncClient")


def check_async_executor(executor: object) -> None:
    execute = getattr(executor, "execute", None)
    if not callable(execute):
        raise UsageError("executor must have an async execute(request) method")
    if not _is_async_callable(execute):
        raise UsageError("AsyncClient(executor=...) needs an async execute(); give a sync executor to Client")


def _malformed(what: str) -> UsageError:
    # SPEC section 13: a reply the client cannot read is the app's executor
    # misbehaving, not the API answering — usage, as Ruby's executor_reply
    # maps it, never a raw TypeError past the request hook.
    return UsageError(f"executor.execute returned a malformed ExecutorResponse: {what}")


def _well_formed(result: object) -> tuple[int, list[tuple[str, str]], bytes, str | None]:
    """An executor's reply, checked field by field before httpx sees any of it."""
    if not isinstance(result, ExecutorResponse):
        raise UsageError(f"executor.execute must return an ExecutorResponse, got {type(result).__name__}")
    status = result.status
    # SPEC section 13 "A final status, 200 to 599": a 1xx is an interim
    # response the executor's stack should have consumed.
    if type(status) is not int or not 200 <= status <= 599:
        raise _malformed(f"status must be a final HTTP status, an int from 200 to 599, got {status!r}")
    raw = result.headers
    if isinstance(raw, Mapping):
        pairs: list = list(raw.items())
    elif isinstance(raw, list | tuple):
        pairs = list(raw)
    else:
        raise _malformed(f"headers must be a mapping or a list of (name, value) pairs, got {type(raw).__name__}")
    headers: list[tuple[str, str]] = []
    for pair in pairs:
        if not (isinstance(pair, tuple | list) and len(pair) == 2 and all(isinstance(p, str) for p in pair)):
            raise _malformed("every header name and value must be a str")
        headers.append((pair[0], pair[1]))
    body = result.body
    if body is None:
        body = b""
    elif isinstance(body, bytes | bytearray | memoryview):
        body = bytes(body)
    else:
        raise _malformed(f"body must be bytes, got {type(body).__name__}")
    url = result.url
    if url is not None and not isinstance(url, str):
        raise _malformed(f"url must be a str or None, got {type(url).__name__}")
    return status, headers, body, url or None


def _revalidated(prepared: _Prepared, response: httpx.Response, result: object) -> bool:
    """Whether the executor says its cache revalidated this response (SPEC section 13).

    Read only on a GET answered 2xx: on anything else the flag is ignored, and a
    304 returned as the status is still api_error whatever it says.
    """
    return (
        prepared.request.method.upper() == "GET"
        and 200 <= response.status_code < 300
        and isinstance(result, ExecutorResponse)
        and result.not_modified is True
    )


class _Prepared:
    __slots__ = (
        "request",
        "display_url",
        "download",
        "only_if_cached",
        "cache_only",
        "options",
        "outgoing",
        "idempotency_key",
    )

    def __init__(
        self,
        request: ExecutorRequest,
        display_url: str,
        download: bool,
        *,
        options: RequestOptions | None = None,
        outgoing: Outgoing | None = None,
        idempotency_key: str | None = None,
    ) -> None:
        self.request = request
        self.display_url = display_url
        self.download = download
        # The directive as handed over: a 504 answering it is a cache miss.
        self.only_if_cached = only_if_cached(_header(request.headers, "cache-control"))
        # Cache-only to every consistency consumer: a GET or HEAD only (SPEC
        # section 13); a write carrying the directive still reached the origin.
        self.cache_only = _consistency.cache_only_request(request.method, request.headers)
        self.options = options
        # What the client's jar put on the request (None: it captures nothing).
        self.outgoing = outgoing
        # The key the request carried, when it is a keyed create (None on
        # the keyless resend of a refused minted key).
        self.idempotency_key = idempotency_key


def _header(headers: Any, name: str) -> str | None:
    for key, value in headers.items():
        if key.lower() == name:
            return value
    return None


class _ExecutorHttpBase:
    USER_AGENT = f"basecamp-sdk-python/{VERSION} (api:{API_VERSION})"

    def __init__(
        self,
        config,
        executor,
        hooks: BasecampHooks | None = None,
        *,
        user_agent: str | None = None,
        metadata: dict | None = None,
        consistency: Consistency | None = None,
    ) -> None:
        self._config = config
        self._executor = executor
        # The client's jar and its API origin's key support (SPEC section 13): tokens
        # go out in ExecutorRequest.headers and come back in its response's.
        self._consistency = consistency
        self._hooks = hooks or BasecampHooks()
        self._metadata = metadata or {}
        self._user_agent = user_agent or self.USER_AGENT

    @property
    def base_url(self) -> str:
        return self._config.base_url

    @property
    def executor(self):
        return self._executor

    def _build_url(self, path: str) -> str:
        return build_api_url(path, self._config.base_url, self._config.development_http_hosts)

    def _prepare(
        self,
        method: str,
        url: str,
        *,
        params: dict | None = None,
        json_body: dict | None = None,
        content: bytes | RequestBody | None = None,
        content_type: str | None = None,
        files: dict | None = None,
        accept: str | None = "application/json",
        operation: str | None = None,
        info: OperationInfo | None = None,
        request_options: RequestOptions | None = None,
        download: bool = False,
        keyed: KeyedCall | None = None,
    ) -> _Prepared:
        options = _request_options.effective(request_options)
        if options is not None and options.configure is not None:
            # configure mutates the default executor's native request, which an
            # app executor never builds (SPEC section 13).
            raise UsageError(
                "request_options configure is not supported on a client with an executor; "
                "the executor receives the request and its options instead"
            )
        stream_body = content if isinstance(content, RequestBody) else None
        # The default stack's own builder, so the URL, query and body bytes
        # cannot drift from what it would send.
        built = httpx.Request(
            method,
            url,
            params=params,
            json=json_body,
            content=None if isinstance(content, RequestBody) else content,
            files=files,
        )
        headers: dict[str, str] = {"User-Agent": self._user_agent}
        if accept is not None:
            headers["Accept"] = accept
        body: RequestBody | None = None
        if stream_body is not None:
            ctype = content_type or stream_body.content_type
            if ctype is None:
                raise UsageError("a RequestBody needs a content_type")
            headers["Content-Type"] = ctype
            body = stream_body if stream_body.content_type == ctype else stream_body.with_content_type(ctype)
        else:
            ctype = content_type or built.headers.get("content-type")
            if ctype:
                headers["Content-Type"] = ctype
            if json_body is not None or files or content is not None:
                body = RequestBody.from_bytes(built.read(), content_type=ctype)
        op_meta = (self._metadata.get(operation) or {}) if operation else {}
        consistency = self._consistency
        # SPEC section 13 "Idempotency Keys": a keyed create carries the
        # caller's key or the one minted for the call (an app executor that
        # resends must resend it); the keyless resend of a refused minted key
        # carries none.
        key = keyed.sending if keyed is not None else None
        if key is not None:
            headers["Idempotency-Key"] = key
        # SPEC section 13 "Read-Your-Writes Tokens": after the SDK's own
        # headers, before the caller's, so a caller's replaces them.
        outgoing = (
            consistency.attach(
                method,
                headers,
                options,
                cache_only=_consistency.cache_only(method, options),
                on_origin=_security.same_origin(str(built.url), self._config.base_url),
            )
            if consistency is not None
            else None
        )
        if options is not None:
            for name, value in options.headers.items():
                # Case-insensitively: a caller's fresh-after replaces the
                # SDK's Fresh-After rather than going out beside it.
                for existing in [k for k in headers if k.lower() == name.lower()]:
                    del headers[existing]
                headers[name] = value
        # SPEC section 7 Gate 2: a keyed create is retry-eligible when the
        # request is built while the origin honours keys.
        honoured = key is not None and consistency is not None and consistency.honoured()
        idempotent = method.upper() in _IDEMPOTENT_METHODS or bool(op_meta.get("idempotent", False)) or honoured
        retry_policy = retry_policy_for(
            op_meta,
            method,
            download=download,
            cap=self._config.max_retries,
            base_delay=self._config.base_delay,
            honoured=honoured,
        )
        if RequestBody._sends_once(body):
            # A body that can be opened once is sent once (SPEC section 18).
            retry_policy = dataclasses.replace(retry_policy, max_attempts=1)
        full_url = str(built.url)
        request = ExecutorRequest(
            method=method,
            url=full_url,
            headers=headers,
            body=body,
            idempotent=idempotent,
            operation=_DOWNLOAD_INFO if download else info,
            operation_id="DownloadURL" if download else operation,
            request_options=options if options is not None else RequestOptions(),
            retry_policy=retry_policy,
        )
        display = _security.display_url(full_url) if download else full_url
        return _Prepared(request, display, download, options=options, outgoing=outgoing, idempotency_key=key)

    def _response(self, prepared: _Prepared, result: object) -> httpx.Response:
        status, headers, body, final_url = _well_formed(result)
        request = prepared.request
        try:
            native_request = httpx.Request(request.method, final_url or request.url)
        except Exception:  # noqa: BLE001 - an unparseable final URL is no URL to resolve against
            native_request = httpx.Request(request.method, request.url)
            final_url = None
        try:
            return httpx.Response(status, headers=headers, content=body, request=native_request)
        except Exception as e:  # noqa: BLE001 - anything httpx still refuses is the same malformed reply
            raise _malformed(f"httpx refused it ({type(e).__name__})") from e

    def _error_for(self, prepared: _Prepared, response: httpx.Response) -> BasecampError | None:
        status = response.status_code
        if 200 <= status < 300:
            return None
        if prepared.download and status < 400:
            # Hop 1's redirect: download.py reads Location and fetches hop 2.
            return None
        body = response.content[: _security.MAX_ERROR_BODY_BYTES] if response.content else None
        key = prepared.idempotency_key
        if key is not None:
            # SPEC section 13 "Refusals": a keyed create's refusal whose
            # outcome is unknown; any other error carries the key too.
            refusal = outcome_unknown_from_response(status, body, dict(response.headers), key)
            if refusal is not None:
                return refusal
        error = error_from_response(
            status,
            body,
            dict(response.headers),
            request_only_if_cached=prepared.only_if_cached,
            request_url=str(response.request.url),
        )
        error.idempotency_key = key
        return error

    @staticmethod
    def _mapped_exception(prepared: _Prepared, error: Exception) -> Exception:
        """What the caller (and on_request_end) sees for an error the executor raised.

        SPEC section 13: the executor's own errors are the app's. Only the
        outcomes the SDK acts on are translated; anything else is returned as
        the same instance, never wrapped, copied or re-rendered.
        """
        key = prepared.idempotency_key
        if isinstance(error, BasecampError):
            # Already mapped (a DefaultExecutor's NetworkError, an executor that
            # raises the SDK's own errors): surfaced as it is, with the key a
            # keyed create sent (SPEC section 13). A keyed create's network
            # error is not retryable: a blind resend may duplicate it.
            if key is not None and error.idempotency_key is None:
                error.idempotency_key = key
                if isinstance(error, NetworkError):
                    error.retryable = False
            return error
        if isinstance(error, ExecutorCacheMiss):
            return CacheMissError()
        if isinstance(error, ExecutorTimeout):
            timed_out = NetworkError("Request timed out")
            if key is not None:
                timed_out.idempotency_key = key
                timed_out.retryable = False
            return timed_out
        if prepared.download:
            # SPEC sections 9 and 13: hop 1's URL can carry a signed query, and
            # the executor's error may render it, so hop 1 keeps the fixed
            # network error, never the executor's instance.
            return NetworkError("Network error")
        return error

    def _keyed_call(self, method: str, kwargs: Mapping[str, Any]) -> KeyedCall | None:
        """SPEC section 13: a keyed create's call state, its key minted once per call."""
        if self._consistency is None or kwargs.get("download"):
            return None
        operation = kwargs.get("operation")
        op_meta = (self._metadata.get(operation) or {}) if operation else {}
        if not _consistency.keyed_post(method, operation, op_meta):
            return None
        return _consistency.keyed_call(_request_options.effective(kwargs.get("request_options")))

    @staticmethod
    def _resends(keyed: KeyedCall | None, error: BasecampError, kwargs: Mapping[str, Any]) -> bool:
        """A 400 idempotency_unsupported refusing the minted key: the executor gets the request once more, keyless.

        Never under an app executor's own retries: the SDK hands it one new
        request, which is never retried itself. A body that opens once cannot
        be sent again.
        """
        return (
            keyed is not None
            and keyed.refused_unsupported(error)
            and not RequestBody._sends_once(kwargs.get("content"))
        )

    def _start(self, prepared: _Prepared) -> RequestInfo:
        info = RequestInfo(method=prepared.request.method, url=prepared.display_url, attempt=1)
        safe_hook(self._hooks.on_request_start, info)
        return info

    def _finish(self, prepared: _Prepared, info: RequestInfo, start: float, result: object) -> httpx.Response:
        """Map an executor's reply and end the request hook, whatever it was."""
        try:
            response = self._response(prepared, result)
        except BasecampError as e:
            self._end(info, start, error=e)
            raise
        # SPEC section 13: the executor's response headers are read before
        # anything is mapped, so an error status captures and tells the
        # client its key support too. Only a response on the API origin
        # counts, judged by the URL it answered: a redirect the executor
        # followed elsewhere is not captured, says nothing about key support,
        # and is unknown under require.
        answered_on_origin = _security.same_origin(str(response.request.url), self._config.base_url)
        consistency = self._consistency
        # A cache-only answer came from a store, not the origin: an old
        # response's headers capture no token and say nothing about key
        # support now. Judged by the request the executor was handed.
        if consistency is not None and answered_on_origin and not prepared.cache_only:
            consistency.received(prepared.outgoing, response.headers)
            consistency.observe(
                response.status_code, response.headers, revalidated=_revalidated(prepared, response, result)
            )
        error = self._error_for(prepared, response)
        self._end(
            info,
            start,
            status=response.status_code,
            error=error,
            retry_after=error.retry_after if error is not None else None,
            from_cache=_revalidated(prepared, response, result),
        )
        if error is not None:
            # Its error body's code is read for a keyed create's refusal
            # (SPEC section 13); the request was built here and holds no
            # credential.
            error._basecamp_response = response  # type: ignore[attr-defined]
            raise error
        if not prepared.download:
            _consistency.require_fresh(
                prepared.request.method,
                response,
                prepared.options,
                cache_only=prepared.cache_only,
                on_origin=answered_on_origin,
            )
        # The key the request carried as a keyed create, for an answer whose
        # body then fails to decode (SPEC section 13); None on the keyless resend.
        _consistency.mark_key(response, prepared.idempotency_key)
        return response

    def _end(
        self,
        info: RequestInfo,
        start: float,
        *,
        status: int | None = None,
        error=None,
        retry_after=None,
        from_cache: bool = False,
    ):
        safe_hook(
            self._hooks.on_request_end,
            info,
            RequestResult(
                status_code=status,
                duration=time.monotonic() - start,
                error=error,
                retry_after=retry_after,
                from_cache=from_cache,
            ),
        )

    def _absolute_refused(self) -> UsageError:
        return UsageError(
            "the Launchpad authorization endpoint is not an API operation and does not go through an executor; "
            "fetch it with the app's own credentials"
        )


class ExecutorHttpClient(_ExecutorHttpBase):
    """Sync: every API request is one ``executor.execute``."""

    def get(self, url: str, *, params=None, operation=None, info=None, request_options=None) -> httpx.Response:
        return self._send(
            "GET", self._build_url(url), params=params, operation=operation, info=info, request_options=request_options
        )

    def get_absolute(self, url: str, *, params: dict | None = None) -> httpx.Response:
        raise self._absolute_refused()

    def post(self, url: str, *, json_body=None, operation=None, info=None, request_options=None) -> httpx.Response:
        return self._send(
            "POST",
            self._build_url(url),
            json_body=json_body,
            operation=operation,
            info=info,
            request_options=request_options,
        )

    def put(self, url: str, *, json_body=None, operation=None, info=None, request_options=None) -> httpx.Response:
        return self._send(
            "PUT",
            self._build_url(url),
            json_body=json_body,
            operation=operation,
            info=info,
            request_options=request_options,
        )

    def delete(self, url: str, *, params=None, operation=None, info=None, request_options=None) -> httpx.Response:
        return self._send(
            "DELETE",
            self._build_url(url),
            params=params,
            operation=operation,
            info=info,
            request_options=request_options,
        )

    def post_raw(
        self,
        url: str,
        *,
        content,
        content_type,
        params=None,
        operation=None,
        info=None,
        request_options=None,
        method: str = "POST",
    ) -> httpx.Response:
        return self._send(
            method,
            self._build_url(url),
            params=params,
            content=content,
            content_type=content_type,
            operation=operation,
            info=info,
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
        params=None,
        operation=None,
        info=None,
        request_options=None,
    ) -> httpx.Response:
        safe_filename = filename.replace("\r", "").replace("\n", "")
        safe_content_type = content_type.replace("\r", "").replace("\n", "")
        files = {field: (safe_filename, content, safe_content_type)}
        return self._send(
            method,
            self._build_url(url),
            params=params,
            files=files,
            operation=operation,
            info=info,
            request_options=request_options,
        )

    def get_download(self, url: str) -> httpx.Response:
        return self._send("GET", self._build_url(url), accept=None, download=True)

    def close(self) -> None:
        # The executor is the app's; the client does not own it.
        pass

    def _send(self, method: str, url: str, **kwargs: Any) -> httpx.Response:
        keyed = self._keyed_call(method, kwargs)
        try:
            return self._send_once(method, url, keyed=keyed, **kwargs)
        except BasecampError as e:
            if not self._resends(keyed, e, kwargs):
                raise
        keyed.resent = True  # type: ignore[union-attr]
        return self._send_once(method, url, keyed=keyed, **kwargs)

    def _send_once(self, method: str, url: str, **kwargs: Any) -> httpx.Response:
        prepared = self._prepare(method, url, **kwargs)
        info = self._start(prepared)
        start = time.monotonic()
        severed: Exception
        executor_cause: BaseException | None
        try:
            result = self._executor.execute(prepared.request)
        except Exception as e:  # noqa: BLE001 - every executor failure is mapped below
            failure = self._mapped_exception(prepared, e)
            self._end(info, start, error=failure)
            if failure is e:
                # An SDK error, or the app's own (SPEC section 13): re-raised
                # as it is, its __cause__ and traceback untouched.
                raise
            # Raised below, outside this handler, so __context__ keeps
            # nothing: an executor's httpx error holds its request, and the
            # cause is its scrubbed stand-in (_security.scrubbed_cause).
            severed = failure
            executor_cause = None if prepared.download else _security.scrubbed_cause(e)
        except BaseException:
            # Cancellation and interrupts propagate unwrapped.
            self._end(info, start)
            raise
        else:
            return self._finish(prepared, info, start, result)
        # A failure the executor raised gets here. SPEC section 9: on a
        # download hop 1 the executor's error may render the signed URL, so it
        # is not the cause; neither __cause__ nor __context__ keeps it (as
        # _http.py severs it).
        raise severed from executor_cause


class AsyncExecutorHttpClient(_ExecutorHttpBase):
    """Async: every API request is one awaited ``executor.execute``."""

    async def get(self, url: str, *, params=None, operation=None, info=None, request_options=None) -> httpx.Response:
        return await self._send(
            "GET", self._build_url(url), params=params, operation=operation, info=info, request_options=request_options
        )

    async def get_absolute(self, url: str, *, params: dict | None = None) -> httpx.Response:
        raise self._absolute_refused()

    async def post(
        self, url: str, *, json_body=None, operation=None, info=None, request_options=None
    ) -> httpx.Response:
        return await self._send(
            "POST",
            self._build_url(url),
            json_body=json_body,
            operation=operation,
            info=info,
            request_options=request_options,
        )

    async def put(self, url: str, *, json_body=None, operation=None, info=None, request_options=None) -> httpx.Response:
        return await self._send(
            "PUT",
            self._build_url(url),
            json_body=json_body,
            operation=operation,
            info=info,
            request_options=request_options,
        )

    async def delete(self, url: str, *, params=None, operation=None, info=None, request_options=None) -> httpx.Response:
        return await self._send(
            "DELETE",
            self._build_url(url),
            params=params,
            operation=operation,
            info=info,
            request_options=request_options,
        )

    async def post_raw(
        self,
        url: str,
        *,
        content,
        content_type,
        params=None,
        operation=None,
        info=None,
        request_options=None,
        method: str = "POST",
    ) -> httpx.Response:
        return await self._send(
            method,
            self._build_url(url),
            params=params,
            content=content,
            content_type=content_type,
            operation=operation,
            info=info,
            request_options=request_options,
        )

    async def request_multipart(
        self,
        method: str,
        url: str,
        *,
        field: str,
        content: bytes,
        filename: str,
        content_type: str,
        params=None,
        operation=None,
        info=None,
        request_options=None,
    ) -> httpx.Response:
        safe_filename = filename.replace("\r", "").replace("\n", "")
        safe_content_type = content_type.replace("\r", "").replace("\n", "")
        files = {field: (safe_filename, content, safe_content_type)}
        return await self._send(
            method,
            self._build_url(url),
            params=params,
            files=files,
            operation=operation,
            info=info,
            request_options=request_options,
        )

    async def get_download(self, url: str) -> httpx.Response:
        return await self._send("GET", self._build_url(url), accept=None, download=True)

    async def close(self) -> None:
        pass

    async def _send(self, method: str, url: str, **kwargs: Any) -> httpx.Response:
        keyed = self._keyed_call(method, kwargs)
        try:
            return await self._send_once(method, url, keyed=keyed, **kwargs)
        except BasecampError as e:
            if not self._resends(keyed, e, kwargs):
                raise
        keyed.resent = True  # type: ignore[union-attr]
        return await self._send_once(method, url, keyed=keyed, **kwargs)

    async def _send_once(self, method: str, url: str, **kwargs: Any) -> httpx.Response:
        prepared = self._prepare(method, url, **kwargs)
        info = self._start(prepared)
        start = time.monotonic()
        severed: Exception
        executor_cause: BaseException | None
        try:
            result = await self._executor.execute(prepared.request)
        except Exception as e:  # noqa: BLE001 - every executor failure is mapped below
            failure = self._mapped_exception(prepared, e)
            self._end(info, start, error=failure)
            if failure is e:
                # An SDK error, or the app's own (SPEC section 13): re-raised
                # as it is, its __cause__ and traceback untouched.
                raise
            # Raised below, outside this handler, so __context__ keeps
            # nothing: an executor's httpx error holds its request, and the
            # cause is its scrubbed stand-in (_security.scrubbed_cause).
            severed = failure
            executor_cause = None if prepared.download else _security.scrubbed_cause(e)
        except BaseException:
            # asyncio.CancelledError propagates unwrapped.
            self._end(info, start)
            raise
        else:
            return self._finish(prepared, info, start, result)
        # A failure the executor raised gets here. SPEC section 9: on a
        # download hop 1 the executor's error may render the signed URL, so it
        # is not the cause; neither __cause__ nor __context__ keeps it (as
        # _http.py severs it).
        raise severed from executor_cause


__all__ = [
    "AsyncExecutorHttpClient",
    "ExecutorHttpClient",
    "build_api_url",
    "check_async_executor",
    "check_sync_executor",
]
