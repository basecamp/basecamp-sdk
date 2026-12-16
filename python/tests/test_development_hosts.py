"""Development HTTP hosts (SPEC section 9 "Development Hosts").

``Config(development_http_hosts=...)`` names hosts a client may reach over plain
http, as it may localhost. The exemption is the scheme only: a listed host is
never let past a same-origin check the way localhost is.
"""

from __future__ import annotations

import asyncio
import json
import re

import httpx
import pytest

from basecamp import AsyncClient, Client, Config, ConfigRefusal, ExecutorResponse
from basecamp._executor_http import build_api_url
from basecamp._security import is_development_host, normalize_development_http_hosts, permits_cleartext
from basecamp.download import download_sync
from basecamp.errors import ApiError, UsageError

DEV = "3.basecamp.10.0.1.1.nip.io"
STORAGE = "storage.3.basecamp.10.0.1.1.nip.io"
BASE = f"http://{DEV}:3001"
STORAGE_ORIGIN = f"http://{STORAGE}:3001"
PROJECTS = [{"id": 1, "name": "p"}]


def _config(base: str = BASE, hosts=(DEV,)) -> Config:
    return Config(base_url=base, development_http_hosts=hosts, max_retries=1, base_delay=0.001, max_jitter=0.0)


class _Recorder:
    """A MockTransport that answers by URL and records every request, whatever its host."""

    def __init__(self, answer):
        self.requests: list[httpx.Request] = []
        self._answer = answer

    def _handle(self, request: httpx.Request) -> httpx.Response:
        self.requests.append(request)
        return self._answer(request)

    def transport(self) -> httpx.MockTransport:
        return httpx.MockTransport(self._handle)


def _projects(request: httpx.Request) -> httpx.Response:
    return httpx.Response(200, json=PROJECTS)


class TestConfig:
    def test_listed_http_base_constructs(self):
        assert _config().base_url == BASE

    def test_default_is_empty(self):
        assert Config().development_http_hosts == frozenset()

    def test_entries_are_lowercased_into_a_frozenset(self):
        config = _config(hosts=["3.BaseCamp.10.0.1.1.NIP.io", DEV])
        assert config.development_http_hosts == frozenset({DEV})

    @pytest.mark.parametrize("hosts", [(DEV,), [DEV], {DEV}, frozenset({DEV}), (h for h in [DEV])])
    def test_any_iterable_of_str(self, hosts):
        assert _config(hosts=hosts).development_http_hosts == frozenset({DEV})

    def test_case_insensitive_base_match(self):
        Config(base_url="http://3.BASECAMP.10.0.1.1.nip.io:3001", development_http_hosts=[DEV])
        Config(base_url=BASE, development_http_hosts=[DEV.upper()])

    @pytest.mark.parametrize("port", ["", ":80", ":3001", ":8443"])
    def test_any_port(self, port):
        Config(base_url=f"http://{DEV}{port}", development_http_hosts=[DEV])

    def test_ipv4_literal(self):
        Config(base_url="http://192.168.1.5:3000", development_http_hosts=["192.168.1.5"])

    def test_https_base_on_a_listed_host(self):
        Config(base_url=f"https://{DEV}", development_http_hosts=[DEV])

    def test_unlisted_http_base_is_usage(self):
        with pytest.raises(UsageError):
            Config(base_url="http://evil.example.com", development_http_hosts=[DEV])

    def test_without_the_option_http_base_is_usage(self):
        with pytest.raises(UsageError):
            Config(base_url=BASE)

    def test_listing_a_does_not_admit_b(self):
        with pytest.raises(UsageError):
            Config(base_url="http://b.test", development_http_hosts=["a.test"])

    def test_subdomain_of_a_listed_host_is_not_matched(self):
        with pytest.raises(UsageError):
            Config(base_url=STORAGE_ORIGIN, development_http_hosts=[DEV])

    def test_parent_of_a_listed_host_is_not_matched(self):
        with pytest.raises(UsageError):
            Config(base_url="http://10.0.1.1.nip.io:3001", development_http_hosts=[DEV])

    def test_userinfo_naming_a_listed_host_does_not_match(self):
        with pytest.raises(UsageError):
            Config(base_url=f"http://{DEV}@evil.test", development_http_hosts=[DEV])

    @pytest.mark.parametrize(
        "entry",
        [
            "",
            "http://a.test",
            "a.test:3001",
            "a.test/path",
            "*",
            "*.a.test",
            "user@a.test",
            "a.test?x",
            "a.test#x",
            " a.test",
            "a.test ",
            "a b.test",
            "a\\b.test",
            "a%2eb.test",
            "[::1]",
            "192.168.001.005",
        ],
    )
    def test_malformed_entry_is_usage(self, entry):
        with pytest.raises(UsageError):
            Config(development_http_hosts=[entry])

    def test_a_bare_string_is_usage(self):
        with pytest.raises(UsageError, match="not a single string"):
            Config(development_http_hosts=DEV)  # type: ignore[arg-type]

    def test_a_non_string_entry_is_usage(self):
        with pytest.raises(UsageError):
            Config(development_http_hosts=[1])  # type: ignore[list-item]

    def test_from_env_never_sets_it(self, monkeypatch):
        monkeypatch.setenv("BASECAMP_DEVELOPMENT_HTTP_HOSTS", DEV)
        assert Config.from_env().development_http_hosts == frozenset()


DEV_HOST_CANDIDATES = [
    DEV,
    "a.test",
    "A.TEST",
    "localhost",
    "192.168.1.5",
    "Bücher.test",
    "xn--bcher-kva.test",
    "",
    " ",
    "a.test ",
    "http://a.test",
    "a.test:3001",
    "a.test/path",
    "user@a.test",
    "*",
    "*.a.test",
    "a.test?x",
    "a.test#x",
    "a b.test",
    "a\\b.test",
    "a%2eb.test",
    "[::1]",
    "192.168.001.005",
    "xn--.test",
    1,
    None,
    b"a.test",
]


class TestDevelopmentHttpHostRefusal:
    """``Config.development_http_host_refusal`` is the check the constructor applies."""

    @pytest.mark.parametrize("entry", [DEV, "a.test", "A.TEST", "192.168.1.5", "Bücher.test", "localhost"])
    def test_accepts_a_bare_host(self, entry):
        assert Config.development_http_host_refusal(entry) is None

    @pytest.mark.parametrize(
        "entry",
        [
            "",
            " a.test",
            "http://a.test",
            "a.test:3001",
            "a.test/path",
            "user@a.test",
            "*.a.test",
            "[::1]",
            "192.168.001.005",
        ],
    )
    def test_refuses_a_malformed_entry_with_a_reason(self, entry):
        refusal = Config.development_http_host_refusal(entry)
        assert isinstance(refusal, ConfigRefusal)
        assert refusal.entry == entry
        assert refusal.reason
        assert str(refusal) == f"{entry!r}: {refusal.reason}"

    def test_refuses_a_non_string_rather_than_raising(self):
        refusal = Config.development_http_host_refusal(1)
        assert refusal == ConfigRefusal(entry="1", reason="must be a string")

    def test_the_constructor_raises_with_the_reason(self):
        refusal = Config.development_http_host_refusal("a.test:3001")
        assert refusal is not None
        with pytest.raises(UsageError, match=re.escape(refusal.reason)):
            Config(development_http_hosts=["a.test:3001"])

    @pytest.mark.parametrize("entry", DEV_HOST_CANDIDATES)
    def test_parity_with_the_constructor(self, entry):
        refused = Config.development_http_host_refusal(entry) is not None
        try:
            Config(development_http_hosts=[entry])
        except UsageError:
            assert refused, f"the constructor refused {entry!r} and the check accepted it"
        else:
            assert not refused, f"the check refused {entry!r} and the constructor accepted it"


class TestPredicate:
    def test_permits_cleartext(self):
        hosts = normalize_development_http_hosts([DEV])
        assert permits_cleartext(f"{BASE}/x", hosts)
        assert permits_cleartext("http://localhost:3000/x", hosts)
        assert not permits_cleartext(f"{STORAGE_ORIGIN}/x", hosts)
        assert not permits_cleartext(f"ws://{DEV}/x", hosts)
        assert not permits_cleartext(f"{BASE}/x")

    def test_matches_the_host_the_transport_dials(self):
        hosts = normalize_development_http_hosts(["listed.test"])
        assert not is_development_host("http://listed.test@evil.test/", hosts)
        assert is_development_host("HTTP://LISTED.TEST:9/", hosts)

    def test_idna_entry_matches_either_spelling(self):
        hosts = normalize_development_http_hosts(["Bücher.test"])
        assert hosts == frozenset({"xn--bcher-kva.test"})
        assert is_development_host("http://bücher.test/", hosts)
        assert is_development_host("http://xn--bcher-kva.test/", hosts)


class TestBuildApiUrl:
    hosts = frozenset({DEV, STORAGE})

    def test_same_origin_http_absolute_url_on_a_listed_host(self):
        assert build_api_url(f"{BASE}/a.json", BASE, self.hosts) == f"{BASE}/a.json"

    def test_cross_origin_http_url_to_another_listed_host_is_refused(self):
        with pytest.raises(UsageError, match="origin"):
            build_api_url(f"{STORAGE_ORIGIN}/a.json", BASE, self.hosts)

    def test_listed_http_url_from_an_https_base_is_refused(self):
        with pytest.raises(UsageError):
            build_api_url(f"http://{DEV}/a.json", f"https://{DEV}", self.hosts)

    def test_unlisted_http_url_is_https_usage(self):
        with pytest.raises(UsageError, match="HTTPS"):
            build_api_url("http://evil.test/a.json", BASE, self.hosts)

    def test_localhost_keeps_its_waiver(self):
        assert build_api_url("http://localhost:9/a.json", BASE, self.hosts) == "http://localhost:9/a.json"


class TestSyncClient:
    def test_request_is_sent_to_the_listed_host_with_the_bearer(self):
        rec = _Recorder(_projects)
        client = Client(config=_config(), access_token="t", transport=rec.transport())
        assert [p["id"] for p in client.for_account("999").projects.list()] == [1]
        assert len(rec.requests) == 1
        assert str(rec.requests[0].url) == f"{BASE}/999/projects.json"
        assert rec.requests[0].headers["Authorization"] == "Bearer t"

    def test_link_to_another_listed_host_is_refused_and_gets_no_bearer(self):
        def answer(request):
            return httpx.Response(
                200, json=PROJECTS, headers={"Link": f'<{STORAGE_ORIGIN}/999/projects.json?page=2>; rel="next"'}
            )

        rec = _Recorder(answer)
        client = Client(config=_config(hosts=[DEV, STORAGE]), access_token="t", transport=rec.transport())
        with pytest.raises(ApiError, match="different origin"):
            list(client.for_account("999").projects.list())
        assert [r.url.host for r in rec.requests] == [DEV]

    def test_absolute_url_to_another_listed_host_is_refused_before_the_wire(self):
        rec = _Recorder(_projects)
        client = Client(config=_config(hosts=[DEV, STORAGE]), access_token="t", transport=rec.transport())
        with pytest.raises(UsageError):
            client.http.get(f"{STORAGE_ORIGIN}/999/projects.json")
        with pytest.raises(UsageError):
            client.http.get_absolute(f"{STORAGE_ORIGIN}/authorization.json")
        assert rec.requests == []

    def test_https_base_link_down_to_a_listed_http_host_is_refused(self):
        base = f"https://{DEV}"

        def answer(request):
            return httpx.Response(
                200, json=PROJECTS, headers={"Link": f'<http://{DEV}/999/projects.json?page=2>; rel="next"'}
            )

        rec = _Recorder(answer)
        client = Client(config=_config(base=base), access_token="t", transport=rec.transport())
        with pytest.raises(ApiError, match="different origin"):
            list(client.for_account("999").projects.list())
        assert len(rec.requests) == 1
        with pytest.raises(UsageError):
            client.http.get(f"http://{DEV}/999/projects.json")
        assert len(rec.requests) == 1

    def test_download_hop2_to_a_listed_http_storage_host_carries_no_authorization(self):
        def answer(request):
            if request.url.host == DEV:
                return httpx.Response(302, headers={"Location": f"{STORAGE_ORIGIN}/blob?sig=x"})
            return httpx.Response(200, content=b"bytes", headers={"content-type": "text/plain"})

        rec = _Recorder(answer)
        config = _config(hosts=[DEV, STORAGE])
        client = Client(config=config, access_token="t", transport=rec.transport())
        result = download_sync(f"{BASE}/999/blobs/k/download/f.txt", http_client=client.http, config=config)
        assert result.body == b"bytes"
        hop1, hop2 = rec.requests
        assert str(hop1.url).startswith(f"{BASE}/999/blobs/")
        assert hop1.headers["Authorization"] == "Bearer t"
        assert str(hop2.url) == f"{STORAGE_ORIGIN}/blob?sig=x"
        assert "Authorization" not in hop2.headers

    # A plain-http signed URL is refused before hop 2 is sent unless it is on
    # localhost, or hop 1 was itself plain http and it is on a listed
    # development host: an https hop 1 never downgrades (parity with Rust).
    @pytest.mark.parametrize("use_async", [False, True], ids=["sync", "async"])
    @pytest.mark.parametrize(
        ("base", "location", "ok"),
        [
            ("https://3.basecampapi.com", "http://storage.example.com/blob?sig=SECRET", False),
            ("https://3.basecampapi.com", f"{STORAGE_ORIGIN}/blob?sig=SECRET", False),
            ("https://3.basecampapi.com", "http://localhost:9/blob?sig=SECRET", True),
            ("https://3.basecampapi.com", "https://storage.example.com/blob?sig=SECRET", True),
            (BASE, f"{STORAGE_ORIGIN}/blob?sig=SECRET", True),
            (BASE, "http://storage.example.com/blob?sig=SECRET", False),
        ],
        ids=[
            "https-to-remote-http",
            "https-to-listed-http",
            "https-to-local-http",
            "https-to-https",
            "http-to-listed-http",
            "http-to-remote-http",
        ],
    )
    def test_download_hop2_scheme(self, base, location, ok, use_async):
        api_host = httpx.URL(base).host

        def answer(request):
            if request.url.host == api_host:
                return httpx.Response(302, headers={"Location": location})
            return httpx.Response(200, content=b"bytes")

        rec = _Recorder(answer)
        config = _config(base=base, hosts=[DEV, STORAGE])
        url = f"{base}/999/blobs/k/download/f.txt"
        if use_async:
            client = AsyncClient(config=config, access_token="t", transport=rec.transport())

            def run():
                return asyncio.run(client.for_account("999").download_url(url))
        else:
            client = Client(config=config, access_token="t", transport=rec.transport())

            def run():
                return client.for_account("999").download_url(url)

        if ok:
            assert run().body == b"bytes"
            assert len(rec.requests) == 2
            return
        with pytest.raises(UsageError, match="insecure origin") as info:
            run()
        assert "SECRET" not in str(info.value) and "/blob" not in str(info.value)
        assert len(rec.requests) == 1

    def test_executor_client_builds_urls_on_the_listed_host(self):
        class Executor:
            def __init__(self):
                self.requests = []

            def execute(self, request):
                self.requests.append(request)
                return ExecutorResponse(
                    status=200, headers={"Content-Type": "application/json"}, body=json.dumps(PROJECTS).encode()
                )

        ex = Executor()
        client = Client(config=_config(hosts=[DEV, STORAGE]), executor=ex)
        list(client.for_account("999").projects.list())
        assert [r.url for r in ex.requests] == [f"{BASE}/999/projects.json"]
        with pytest.raises(UsageError):
            client.http.get(f"{STORAGE_ORIGIN}/999/projects.json")
        assert len(ex.requests) == 1


class TestAsyncClient:
    def test_request_is_sent_to_the_listed_host_with_the_bearer(self):
        rec = _Recorder(_projects)

        async def run():
            client = AsyncClient(config=_config(), access_token="t", transport=rec.transport())
            try:
                return [p["id"] for p in await client.for_account("999").projects.list()]
            finally:
                await client.close()

        assert asyncio.run(run()) == [1]
        assert str(rec.requests[0].url) == f"{BASE}/999/projects.json"
        assert rec.requests[0].headers["Authorization"] == "Bearer t"

    def test_link_to_another_listed_host_is_refused(self):
        def answer(request):
            return httpx.Response(
                200, json=PROJECTS, headers={"Link": f'<{STORAGE_ORIGIN}/999/projects.json?page=2>; rel="next"'}
            )

        rec = _Recorder(answer)

        async def run():
            client = AsyncClient(config=_config(hosts=[DEV, STORAGE]), access_token="t", transport=rec.transport())
            try:
                await client.for_account("999").projects.list()
            finally:
                await client.close()

        with pytest.raises(ApiError, match="different origin"):
            asyncio.run(run())
        assert [r.url.host for r in rec.requests] == [DEV]

    def test_absolute_url_to_another_listed_host_is_refused(self):
        rec = _Recorder(_projects)

        async def run():
            client = AsyncClient(config=_config(hosts=[DEV, STORAGE]), access_token="t", transport=rec.transport())
            try:
                with pytest.raises(UsageError):
                    await client.http.get(f"{STORAGE_ORIGIN}/999/projects.json")
                with pytest.raises(UsageError):
                    await client.http.get_absolute(f"{STORAGE_ORIGIN}/authorization.json")
            finally:
                await client.close()

        asyncio.run(run())
        assert rec.requests == []
