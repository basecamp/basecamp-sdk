"""The ``web_origins`` setting (SPEC section 24 step 2, section 25 acceptedOrigins)."""

from __future__ import annotations

import dataclasses
import re

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client, Config, ConfigRefusal, SubscriptionLink, UsageError

ORIGIN = "https://staging-3.example.test"
PATH = "/999/buckets/5/recordings/42/subscription"


def _account(account_id: str = "999", **config):
    return Client(config=Config(base_url=ORIGIN, **config), access_token="test-token").for_account(account_id)


@pytest.mark.parametrize(
    "origin",
    [
        "https://app.example.test",
        "https://APP.example.test/",
        "https://app.example.test:443",
        "https://web.example.test:8443",
        "http://3.basecamp.localhost:3001",
        "http://dev.example.test:3001",
    ],
)
@respx.mock
def test_a_link_on_a_listed_origin_goes_to_the_base_urls_origin_with_the_credential(origin):
    # respx refuses any other request, the listed origin's included.
    route = respx.delete(ORIGIN + PATH).mock(return_value=httpx.Response(204))
    account = _account(web_origins=[origin], development_http_hosts=["dev.example.test"])

    account.subscriptions.unsubscribe_by_link(SubscriptionLink(origin.rstrip("/") + PATH))

    assert route.call_count == len(respx.calls) == 1
    assert route.calls[0].request.headers["Authorization"] == "Bearer test-token"


@pytest.mark.asyncio
@respx.mock
async def test_the_async_client_takes_it_too():
    route = respx.delete(ORIGIN + PATH).mock(return_value=httpx.Response(204))
    config = Config(base_url=ORIGIN, web_origins=["https://app.example.test"])
    async with AsyncClient(config=config, access_token="test-token") as client:
        account = client.for_account("999")
        await account.subscriptions.unsubscribe_by_link(SubscriptionLink("https://app.example.test" + PATH))
        resolved = client.for_account("1234567").resolve_url("https://app.example.test/1234567/buckets/1/todos/2")

    assert route.call_count == 1
    assert resolved.outcome == "resource"


@pytest.mark.parametrize(
    "link",
    [
        "https://x.app.example.test" + PATH,
        "https://example.test" + PATH,
        "https://app.example.test.evil.test" + PATH,
        "https://app.example.test." + PATH,
        "https://app.example.test:8443" + PATH,
        "http://app.example.test" + PATH,
        "https://u@app.example.test" + PATH,
        "https://app.basecamp.com" + PATH,
        "https://app.example.test/1234/buckets/5/recordings/42/subscription",
        "https://app.example.test/999/my/bookmarks/x",
        "https://app.example.test" + PATH + "?x=1",
    ],
)
@respx.mock
def test_the_match_is_exact_and_a_refusal_sends_nothing(link):
    with pytest.raises(UsageError):
        _account(web_origins=["https://app.example.test"]).subscriptions.unsubscribe_by_link(SubscriptionLink(link))
    assert not respx.calls


def test_none_is_listed_by_default():
    assert Config().web_origins == ()
    with pytest.raises(UsageError):
        _account().subscriptions.unsubscribe_by_link(SubscriptionLink("https://app.example.test" + PATH))


@pytest.mark.parametrize(
    "origins",
    [
        *(
            ["https://fine.example.test", entry]
            for entry in (
                "",
                "app.example.test",
                "https://",
                "https://*.example.test",
                "https://app.example.test/999",
                "https://app.example.test//",
                "https://app.example.test?x",
                "https://app.example.test#x",
                "https://u:p@app.example.test",
                "https://app.example.test:0",
                "https://app.example.test:",
                "ftp://app.example.test",
                " https://app.example.test",
                "http://app.example.test",
                1,
            )
        ),
        "https://app.example.test",
        None,
    ],
)
def test_a_malformed_value_is_refused_at_construction(origins):
    with pytest.raises(UsageError):
        Config(web_origins=origins)


def test_a_one_shot_iterable_is_kept():
    config = Config(web_origins=(origin for origin in ["https://app.example.test"]))
    assert dataclasses.replace(config, timeout=5.0).web_origins == ("https://app.example.test",)
    assert hash(config)


def test_it_is_resolve_urls_default_which_a_calls_origins_add_to():
    account = _account("1234567", web_origins=["https://app.example.test"])

    def outcome(origin, **kwargs):
        return account.resolve_url(origin + "/1234567/buckets/1/todos/2", **kwargs).outcome

    assert outcome("https://app.example.test") == "resource"
    assert outcome("https://app.example.test", origins=["https://call.example.test"]) == "resource"
    assert outcome("https://call.example.test", origins=["https://call.example.test"]) == "resource"
    assert outcome("https://call.example.test") == "foreign"


WEB_ORIGIN_CANDIDATES = [
    "https://app.example.test",
    "https://APP.example.test/",
    "https://app.example.test:8443",
    "HTTPS://app.example.test",
    "http://localhost:3000",
    "http://3.basecamp.localhost:3001",
    "http://127.0.0.1:3000",
    "http://dev.example.test:3001",
    "http://DEV.example.test",
    "http://app.example.test",
    "http://bad.test:3001",
    "",
    " https://app.example.test",
    "https://app.example.test ",
    "app.example.test",
    "https://",
    "https://*.example.test",
    "https://app.example.test/999",
    "https://app.example.test?x",
    "https://app.example.test#x",
    "https://u:p@app.example.test",
    "https://app.example.test:0",
    "https://app.example.test:",
    "https://bücher.example.test",
    "ftp://app.example.test",
    1,
    None,
]

# The development hosts an app might pass unfiltered: one listed with an upper
# case, one malformed (a port) whose host must not count, and junk.
DEV_HOST_LISTS = [
    (),
    ("dev.example.test",),
    ("DEV.EXAMPLE.TEST",),
    ("dev.example.test", "bad.test:3001", "", 1),
    ("bad.test:3001",),
]


@pytest.mark.parametrize(
    "origin", ["https://app.example.test", "https://app.example.test:8443/", "http://localhost:3000"]
)
def test_the_check_accepts_a_well_formed_origin(origin):
    assert Config.web_origin_refusal(origin) is None


@pytest.mark.parametrize(
    "origin",
    [
        "",
        "app.example.test",
        "https://*.example.test",
        "https://app.example.test/999",
        "https://u@app.example.test",
        "http://app.example.test",
    ],
)
def test_the_check_refuses_a_malformed_origin_with_a_reason(origin):
    refusal = Config.web_origin_refusal(origin)
    assert isinstance(refusal, ConfigRefusal)
    assert refusal.entry == origin
    assert refusal.reason
    assert str(refusal) == f"{origin!r}: {refusal.reason}"


def test_the_check_refuses_a_non_string_rather_than_raising():
    assert Config.web_origin_refusal(None) == ConfigRefusal(entry="None", reason="it is not a string")


def test_http_on_a_listed_development_host_case_insensitively():
    assert Config.web_origin_refusal("http://dev.example.test:3001") is not None
    assert Config.web_origin_refusal("http://dev.example.test:3001", ["DEV.example.TEST"]) is None
    assert Config.web_origin_refusal("http://DEV.example.test:3001", ["dev.example.test"]) is None


def test_an_invalid_development_host_entry_is_ignored():
    # "bad.test:3001" carries a port, so the Config an app builds after
    # filtering does not list bad.test, and http on it stays refused.
    hosts = ["dev.example.test", "bad.test:3001"]
    assert Config.web_origin_refusal("http://bad.test:3001", hosts) is not None
    assert Config.web_origin_refusal("http://dev.example.test", hosts) is None


def test_a_single_string_of_development_hosts_is_usage():
    with pytest.raises(UsageError, match="not a single string"):
        Config.web_origin_refusal("http://dev.example.test", "dev.example.test")  # type: ignore[arg-type]


def test_the_constructor_raises_with_the_reason():
    refusal = Config.web_origin_refusal("https://app.example.test/999")
    assert refusal is not None
    with pytest.raises(UsageError, match=re.escape(refusal.reason)):
        Config(web_origins=["https://app.example.test/999"])


@pytest.mark.parametrize("hosts", DEV_HOST_LISTS)
@pytest.mark.parametrize("origin", WEB_ORIGIN_CANDIDATES)
def test_parity_with_the_constructor(origin, hosts):
    # The constructor refuses a malformed development host outright, so it is
    # built with the list the app would build it with: filtered by the check.
    accepted_hosts = [h for h in hosts if Config.development_http_host_refusal(h) is None]
    refused = Config.web_origin_refusal(origin, hosts) is not None
    try:
        Config(web_origins=[origin], development_http_hosts=accepted_hosts)
    except UsageError:
        assert refused, f"the constructor refused {origin!r} and the check accepted it"
    else:
        assert not refused, f"the check refused {origin!r} and the constructor accepted it"


def test_a_check_refuses_an_entry_whose_repr_raises():
    class Hostile:
        def __repr__(self) -> str:
            raise RuntimeError("no")

    refusal = Config.web_origin_refusal(Hostile())
    assert refusal is not None
    assert refusal.entry == "<Hostile>"
    assert Config.development_http_host_refusal(Hostile()) is not None
