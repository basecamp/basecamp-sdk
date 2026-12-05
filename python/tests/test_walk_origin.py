"""Walks resolve a next link against each page's final URL and check it against the
API origin (SPEC section 8, after "Cross-origin pagination Link headers are
rejected"): a port of Go's
TestExecutor_WalksResolveAgainstFinalURLAndCheckTheAPIOrigin.

tests/test_executor.py TestWalkRule already covers the bare-array walk's
absolute link back from a foreign final URL and its relative link on that
origin, sync and async; those cases are not repeated here."""

from __future__ import annotations

import json

import httpx
import pytest

from basecamp import Client, Config, ExecutorResponse

BASE = "https://3.basecampapi.com"
MIRROR = "https://mirror.example.com"
FAST = Config(base_url=BASE, max_retries=1, base_delay=0.001, max_jitter=0.0)

LIST_BODY = [{"id": 1, "name": "p"}]
WRAPPED_BODY = {"person": {"id": 1, "name": "x"}, "events": []}

PAGINATE = (LIST_BODY, lambda a: a.projects.list())
WRAPPED = (WRAPPED_BODY, lambda a: a.reports.person_progress(person_id=1))
WALKS = [pytest.param(*PAGINATE, id="paginate"), pytest.param(*WRAPPED, id="paginate-wrapped")]


def _pages(body, finals, links):
    """Answer request n with page n: its final URL (no redirect history) and its Link."""

    class Pages:
        def __init__(self):
            self.requests = []

        def execute(self, request):
            n = len(self.requests)
            self.requests.append(request)
            headers = {"Content-Type": "application/json"}
            if n < len(links) and links[n]:
                headers["Link"] = f'<{links[n]}>; rel="next"'
            final = finals[n] if n < len(finals) else None
            return ExecutorResponse(status=200, headers=headers, body=json.dumps(body).encode(), url=final)

    return Pages()


def _account(executor):
    return Client(executor=executor, config=FAST).for_account("1")


def _default_stack_error(body, walk, target):
    def handler(request):
        return httpx.Response(200, json=body, headers={"Link": f'<{target}>; rel="next"'})

    client = Client(access_token="t", config=FAST, transport=httpx.MockTransport(handler))
    with pytest.raises(Exception) as info:
        walk(client.for_account("1"))
    return info.value


@pytest.mark.parametrize(("body", "walk"), WALKS)
def test_a_relative_link_resolves_against_each_pages_final_url(body, walk):
    ex = _pages(
        body,
        [f"{BASE}/1/moved/first.json", f"{BASE}/1/elsewhere/second.json"],
        ["next.json?page=2", "after.json?page=3"],
    )
    walk(_account(ex))
    assert [r.url for r in ex.requests[1:]] == [
        f"{BASE}/1/moved/next.json?page=2",
        f"{BASE}/1/elsewhere/after.json?page=3",
    ]


def test_an_absolute_link_back_to_the_api_origin_is_followed():
    body, walk = WRAPPED
    ex = _pages(body, [f"{MIRROR}/1/first.json"], [f"{BASE}/1/projects.json?page=2"])
    walk(_account(ex))
    assert [r.url for r in ex.requests[1:]] == [f"{BASE}/1/projects.json?page=2"]


@pytest.mark.parametrize(
    ("body", "walk", "link"),
    [
        pytest.param(*PAGINATE, f"{MIRROR}/1/next.json?page=2", id="paginate-absolute"),
        pytest.param(*WRAPPED, "next.json?page=2", id="paginate-wrapped-relative"),
        pytest.param(*WRAPPED, f"{MIRROR}/1/next.json?page=2", id="paginate-wrapped-absolute"),
    ],
)
def test_a_link_on_the_final_urls_foreign_origin_is_refused(body, walk, link):
    ex = _pages(body, [f"{MIRROR}/1/first.json"], [link])
    with pytest.raises(Exception) as info:
        walk(_account(ex))
    expected = _default_stack_error(body, walk, f"{MIRROR}/1/next.json?page=2")
    assert (type(info.value), str(info.value)) == (type(expected), str(expected))
    assert len(ex.requests) == 1


class TestPageRead:
    def test_a_foreign_final_url_with_a_link_back_gives_an_api_continuation(self):
        ex = _pages(LIST_BODY, [f"{MIRROR}/1/first.json"], [f"{BASE}/1/projects.json?page=2"])
        page = _account(ex).projects.list_page()
        assert page.next == f"{BASE}/1/projects.json?page=2"

    @pytest.mark.parametrize("link", ["next.json?page=2", f"{MIRROR}/1/next.json?page=2"])
    def test_a_link_on_the_foreign_origin_is_refused(self, link):
        ex = _pages(LIST_BODY, [f"{MIRROR}/1/first.json"], [link])
        with pytest.raises(Exception) as info:
            _account(ex).projects.list_page()
        expected = _default_stack_error(LIST_BODY, lambda a: a.projects.list(), f"{MIRROR}/1/next.json?page=2")
        assert (type(info.value), str(info.value)) == (type(expected), str(expected))
