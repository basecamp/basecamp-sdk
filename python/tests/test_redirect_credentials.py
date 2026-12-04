"""SPEC section 13 "Redirect Handling": a redirect that leaves the API origin carries no credential.

The default stack never follows a redirect of an API request (its httpx client
is built with follow_redirects=False), so a cross-origin 302 is surfaced as the
3xx it is (section 6 maps it) and the foreign origin sees no request at all:
no Cookie, no Authorization, no caller header. Pinned over two real loopback
origins, so a stack change that started following redirects would fail here.
"""

from __future__ import annotations

import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import pytest

from basecamp import AsyncClient, Client, Config, RequestOptions
from basecamp.errors import BasecampError


class _Origin:
    def __init__(self, location=None):
        self.requests: list[dict[str, str]] = []
        origin = self

        class Handler(BaseHTTPRequestHandler):
            def do_GET(self):  # noqa: N802
                origin.requests.append({k.lower(): v for k, v in self.headers.items()})
                if origin.location is not None:
                    self.send_response(302)
                    self.send_header("Location", origin.location)
                    self.send_header("Content-Length", "0")
                    self.end_headers()
                    return
                body = b'{"id": 1}'
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

            def log_message(self, *args):
                pass

        self.location = location
        self.httpd = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.httpd.daemon_threads = True
        self.thread = threading.Thread(target=self.httpd.serve_forever, daemon=True)

    @property
    def base(self):
        return f"http://127.0.0.1:{self.httpd.server_address[1]}"

    def __enter__(self):
        self.thread.start()
        return self

    def __exit__(self, *exc):
        self.httpd.shutdown()
        self.httpd.server_close()


class CookieAuth:
    """A caller's auth strategy that sets a Cookie as well as the bearer token."""

    def authenticate(self, headers):
        headers["Authorization"] = "Bearer secret-token"
        headers["Cookie"] = "session=secret-cookie"


class AsyncCookieAuth:
    async def authenticate(self, headers):
        headers["Authorization"] = "Bearer secret-token"
        headers["Cookie"] = "session=secret-cookie"


OPTIONS = RequestOptions(headers={"X-Caller-Secret": "caller-value"})


@pytest.fixture
def origins():
    with _Origin() as foreign, _Origin() as api:
        api.location = f"{foreign.base}/signed/path?signature=secret-sig"
        yield api, foreign


def _config(api):
    return Config(base_url=api.base, max_retries=1, base_delay=0.001, max_jitter=0.0)


def _assert_nothing_leaked(api, foreign):
    # The API origin saw the credential: the strategy really set it.
    assert api.requests and api.requests[0]["cookie"] == "session=secret-cookie"
    assert api.requests[0]["authorization"] == "Bearer secret-token"
    assert api.requests[0]["x-caller-secret"] == "caller-value"
    # The foreign origin saw nothing at all; were it ever reached, it would have
    # to see none of the three.
    for seen in foreign.requests:
        assert "cookie" not in seen
        assert "authorization" not in seen
        assert "x-caller-secret" not in seen
    assert foreign.requests == []


def _assert_names_the_origin_only(message, foreign):
    assert foreign.base in message
    assert "/signed" not in message
    assert "secret-sig" not in message


def test_a_cross_origin_redirect_of_an_api_get_is_not_followed(origins):
    api, foreign = origins
    client = Client(auth=CookieAuth(), config=_config(api))
    with pytest.raises(BasecampError) as info:
        client.for_account("999").projects.get(project_id=1, request_options=OPTIONS)
    assert info.value.http_status == 302
    assert info.value.code == "api_error"
    _assert_names_the_origin_only(str(info.value), foreign)
    _assert_nothing_leaked(api, foreign)


def test_the_control_a_same_origin_api_get_succeeds(origins):
    api, foreign = origins
    api.location = None
    client = Client(auth=CookieAuth(), config=_config(api))
    assert client.for_account("999").projects.get(project_id=1)["id"] == 1


@pytest.mark.asyncio
async def test_async_a_cross_origin_redirect_of_an_api_get_is_not_followed(origins):
    api, foreign = origins
    client = AsyncClient(auth=AsyncCookieAuth(), config=_config(api))
    with pytest.raises(BasecampError) as info:
        await client.for_account("999").projects.get(project_id=1, request_options=OPTIONS)
    assert info.value.http_status == 302
    assert info.value.code == "api_error"
    _assert_names_the_origin_only(str(info.value), foreign)
    _assert_nothing_leaked(api, foreign)


@pytest.mark.parametrize(
    ("location", "named"),
    [
        ("https://storage.example.com:8443/a/b?sig=x", "https://storage.example.com:8443"),
        ("/elsewhere/path?token=x", "https://3.basecampapi.com"),
        ("//other.example/p?q=x", "https://other.example"),
    ],
)
def test_a_redirect_message_names_the_locations_origin_only(location, named):
    from basecamp.errors import error_from_response

    error = error_from_response(
        302, b"", {"Location": location}, request_url="https://3.basecampapi.com/999/projects/1.json"
    )
    assert (error.code, error.http_status, error.retryable) == ("api_error", 302, False)
    assert named in str(error)
    for secret in ("/a/b", "sig", "/elsewhere", "token", "/p", "q=x"):
        assert secret not in str(error)


def test_a_redirect_with_no_location_says_so():
    from basecamp.errors import error_from_response

    assert "no Location" in str(error_from_response(301, None, {}))
