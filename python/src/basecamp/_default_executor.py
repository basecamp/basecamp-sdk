"""The default request executor: today's stack, as an executor (SPEC section 13).

``Client()`` without ``executor=`` already runs this stack directly. These classes
expose it as an executor so an app can wrap it -- to log, or to route some
operations to its own runtime -- rather than replace it::

    default = basecamp.DefaultExecutor(access_token=token)


    class Routing:
        def execute(self, request):
            if request.operation_id == "GetProject":
                return my_runtime.execute(request)
            return default.execute(request)


    client = basecamp.Client(executor=Routing())

A client given any executor treats it as an app executor: one ``execute`` per
call, request hooks once around it. Inside, this executor runs auth and the 401
refresh-and-replay, the retry loop (with its own ``hooks``, none by default)
and the httpx transport, and returns the final response whatever its status.
"""

from __future__ import annotations

import json
from importlib import resources
from typing import Any

import httpx

from basecamp._async_http import AsyncHttpClient
from basecamp._http import HttpClient
from basecamp.async_auth import AsyncAuthStrategy, AsyncBearerAuth, AsyncStaticTokenProvider, AsyncTokenProvider
from basecamp.auth import AuthStrategy, BearerAuth, StaticTokenProvider, TokenProvider
from basecamp.config import Config
from basecamp.executor import ExecutorRequest, ExecutorResponse
from basecamp.hooks import BasecampHooks


def _load_metadata() -> dict:
    try:
        ref = resources.files("basecamp.generated") / "metadata.json"
        return json.loads(ref.read_text())
    except Exception:
        return {}


def _one_auth(access_token: object, token_provider: object, auth: object) -> None:
    given = sum(1 for x in (access_token, token_provider, auth) if x is not None)
    if given != 1:
        raise ValueError("Provide exactly one of: access_token, token_provider, auth")


def _response(response: httpx.Response) -> ExecutorResponse:
    # Redirects are not followed here, so the final response answered the
    # request's own URL: url stays None. This stack keeps no ETag cache and
    # sends no validators, so no response it returns is a revalidation:
    # not_modified stays False.
    return ExecutorResponse(
        status=response.status_code,
        headers=list(response.headers.multi_items()),
        body=response.content,
    )


class DefaultExecutor:
    """Sync: auth, 401 refresh-and-replay, retry and the httpx transport."""

    #: It streams a RequestBody chunk by chunk and calls on_progress after each.
    supports_upload_progress = True

    def __init__(
        self,
        *,
        config: Config | None = None,
        access_token: str | None = None,
        token_provider: TokenProvider | None = None,
        auth: AuthStrategy | None = None,
        hooks: BasecampHooks | None = None,
        user_agent: str | None = None,
        transport: httpx.BaseTransport | None = None,
    ) -> None:
        _one_auth(access_token, token_provider, auth)
        if access_token is not None:
            token_provider = StaticTokenProvider(access_token)
        if token_provider is not None and auth is None:
            auth = BearerAuth(token_provider)
        self.config = config or Config()
        self._http = HttpClient(
            self.config,
            auth,
            hooks or BasecampHooks(),
            user_agent=user_agent,
            metadata=_load_metadata(),
            transport=transport,
        )

    def execute(self, request: ExecutorRequest) -> ExecutorResponse:
        return _response(self._http.execute(request))

    def close(self) -> None:
        self._http.close()

    def __enter__(self) -> DefaultExecutor:
        return self

    def __exit__(self, *exc: Any) -> None:
        self.close()


class AsyncDefaultExecutor:
    """Async: auth, 401 refresh-and-replay, retry and the httpx transport."""

    #: It streams a RequestBody chunk by chunk and calls on_progress after each.
    supports_upload_progress = True

    def __init__(
        self,
        *,
        config: Config | None = None,
        access_token: str | None = None,
        token_provider: AsyncTokenProvider | None = None,
        auth: AsyncAuthStrategy | None = None,
        hooks: BasecampHooks | None = None,
        user_agent: str | None = None,
        transport: httpx.AsyncBaseTransport | None = None,
    ) -> None:
        _one_auth(access_token, token_provider, auth)
        if access_token is not None:
            token_provider = AsyncStaticTokenProvider(access_token)
        if token_provider is not None and auth is None:
            auth = AsyncBearerAuth(token_provider)
        self.config = config or Config()
        self._http = AsyncHttpClient(
            self.config,
            auth,
            hooks or BasecampHooks(),
            user_agent=user_agent,
            metadata=_load_metadata(),
            transport=transport,
        )

    async def execute(self, request: ExecutorRequest) -> ExecutorResponse:
        return _response(await self._http.execute(request))

    async def close(self) -> None:
        await self._http.close()

    async def __aenter__(self) -> AsyncDefaultExecutor:
        return self

    async def __aexit__(self, *exc: Any) -> None:
        await self.close()
