"""The ``web_origins`` setting (SPEC section 24 step 2, section 25 acceptedOrigins)."""

from __future__ import annotations

import dataclasses

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client, Config, SubscriptionLink, UsageError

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
