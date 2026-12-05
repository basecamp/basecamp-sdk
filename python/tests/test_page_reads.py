"""Single-page reads (SPEC section 8, Single-Page Reads): the ``*_page`` siblings."""

from __future__ import annotations

import dataclasses

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client, Page
from basecamp._pagination import next_page_url, parse_optional_total_count
from basecamp.config import Config
from basecamp.errors import ApiError, ErrorCode, UsageError
from basecamp.hooks import BasecampHooks

ORIGIN = "https://3.basecampapi.com"
PROJECTS = f"{ORIGIN}/12345/projects.json"
PROGRESS = f"{ORIGIN}/12345/reports/users/progress/7.json"


def _project(i: int) -> dict:
    return {"id": i, "name": f"Project {i}", "status": "active"}


def _progress_body(person_id: int, event_ids: list[int]) -> dict:
    events = [{"id": i, "kind": "todo_created"} for i in event_ids]
    return {"person": {"id": person_id, "name": "Test"}, "events": events}


@pytest.fixture()
def account():
    client = Client(access_token="test-token")
    yield client.for_account("12345")
    client.close()


class TestPage:
    def test_has_next_follows_next(self):
        assert Page(items=[1], next="https://x/2", total_count=None).has_next is True
        assert Page(items=[1], next=None, total_count=3).has_next is False

    def test_is_frozen_and_iterable(self):
        page = Page(items=[1, 2], next=None, total_count=None)
        assert list(page) == [1, 2]
        with pytest.raises(dataclasses.FrozenInstanceError):
            page.next = "x"  # type: ignore[misc]

    def test_items_cannot_be_changed_through_the_page(self):
        source = [1, 2]
        page = Page(items=source)
        assert page.items == (1, 2)
        source.append(3)
        assert page.items == (1, 2)
        with pytest.raises(AttributeError):
            page.items.append(3)  # type: ignore[attr-defined]

    def test_an_empty_page_is_still_truthy(self):
        # A page with no items can still carry a next: it is a page, not a falsy collection.
        assert Page(items=[], next="https://x/2")
        assert Page()
        assert list(Page(items=[], next="https://x/2")) == []


class TestTotalCount:
    @pytest.mark.parametrize(
        ("value", "expected"),
        [
            ("75", 75),
            ("0", 0),
            (" 12 ", 12),
            ("-1", None),
            ("+3", None),
            ("1_000", None),
            ("abc", None),
            ("1.5", None),
            ("", None),
            ("\u0661", None),  # ARABIC-INDIC DIGIT ONE: int() takes it, a decimal header does not
            ("9" * 5000, None),  # past int()'s default 4300-digit string limit, where it raises
        ],
    )
    def test_parses_only_a_non_negative_decimal_integer(self, value, expected):
        assert parse_optional_total_count({"x-total-count": value}) == expected

    def test_absent_is_none(self):
        assert parse_optional_total_count({}) is None

    @respx.mock
    @pytest.mark.parametrize("value", ["-5", "1_000", "abc"])
    def test_a_page_read_reports_a_malformed_count_as_none(self, account, value):
        respx.get(PROJECTS).mock(return_value=httpx.Response(200, json=[], headers={"X-Total-Count": value}))
        assert account.projects.list_page().total_count is None


class TestNextPageUrl:
    """SPEC step 5: resolve against the URL that answered, check against the request URL."""

    def test_relative_link_resolves_against_the_answering_url(self):
        answered = f"{ORIGIN}/12345/moved/projects.json"
        assert next_page_url('<?page=2>; rel="next"', answered, PROJECTS) == f"{answered}?page=2"

    def test_origin_is_checked_against_the_request_url_not_the_answering_url(self):
        # A redirect to another origin must not widen what a next link may name.
        elsewhere = "https://elsewhere.example.com/12345/projects.json"
        with pytest.raises(ApiError, match="different origin"):
            next_page_url('<?page=2>; rel="next"', elsewhere, PROJECTS)

    def test_an_ipv6_host_is_not_confused_with_a_port(self):
        from basecamp import _security

        assert not _security.same_origin("http://[::1:8080]/12345/projects.json", "http://[::1]:8080")
        assert not _security.same_origin("https://[2001:db8::1:8443]/x", "https://[2001:db8::1]:8443")
        assert _security.same_origin("http://[::1]:8080/x", "http://[::1]:8080")

    @pytest.mark.parametrize(
        "link",
        [
            '<https://user:pw@3.basecampapi.com/12345/projects.json?page=2>; rel="next"',
            '<https://xn--zz-.com/12345/projects.json?page=2>; rel="next"',
        ],
    )
    def test_a_link_with_userinfo_or_an_invalid_host_is_refused(self, link):
        with pytest.raises(ApiError, match="different origin"):
            next_page_url(link, PROJECTS, PROJECTS)


class TestProjectsListPage:
    @respx.mock
    def test_first_page_returns_items_next_and_total_count(self, account):
        route = respx.get(PROJECTS).mock(
            return_value=httpx.Response(
                200,
                json=[_project(1), _project(2)],
                headers={"Link": '</12345/projects.json?page=2>; rel="next"', "X-Total-Count": "75"},
            )
        )
        page = account.projects.list_page()

        assert route.call_count == 1
        assert [p["id"] for p in page.items] == [1, 2]
        assert page.next == f"{PROJECTS}?page=2"
        assert page.has_next is True
        assert page.total_count == 75

    @respx.mock
    def test_last_page_has_no_next_and_null_total_count(self, account):
        respx.get(PROJECTS).mock(return_value=httpx.Response(200, json=[_project(1)]))
        page = account.projects.list_page()

        assert page.next is None
        assert page.has_next is False
        assert page.total_count is None

    @respx.mock
    def test_query_params_and_page_reach_the_first_request(self, account):
        route = respx.get(PROJECTS).mock(return_value=httpx.Response(200, json=[]))
        account.projects.list_page(status="archived", page=3)
        assert route.calls.last.request.url.params["status"] == "archived"
        assert route.calls.last.request.url.params["page"] == "3"

    @respx.mock
    @pytest.mark.parametrize("page", [0, -1])
    def test_a_page_that_pins_nothing_is_not_sent(self, account, page):
        route = respx.get(PROJECTS).mock(return_value=httpx.Response(200, json=[]))
        account.projects.list_page(status="archived", page=page)
        assert "page" not in route.calls.last.request.url.params
        assert route.calls.last.request.url.params["status"] == "archived"

    @respx.mock
    def test_following_a_continuation_sends_one_request_to_that_url_verbatim(self, account):
        route = respx.get(PROJECTS).mock(
            side_effect=[
                httpx.Response(
                    200, json=[_project(1)], headers={"Link": '</12345/projects.json?page=2&x=y>; rel="next"'}
                ),
                httpx.Response(200, json=[_project(3)]),
            ]
        )
        continuation = account.projects.list_page().next
        assert isinstance(continuation, str)

        # Query arguments are ignored once a continuation is given.
        page = account.projects.list_page(status="trashed", page=9, continuation=str(continuation))

        assert route.call_count == 2
        assert str(route.calls.last.request.url) == f"{ORIGIN}/12345/projects.json?page=2&x=y"
        assert [p["id"] for p in page.items] == [3]
        assert page.next is None

    @respx.mock
    def test_a_continuation_needs_no_required_query_argument(self, account):
        route = respx.get(f"{ORIGIN}/12345/search.json").mock(return_value=httpx.Response(200, json=[]))
        account.search.search_page(continuation=f"{ORIGIN}/12345/search.json?q=hello&page=2")
        assert route.call_count == 1
        assert route.calls.last.request.url.params["q"] == "hello"
        with pytest.raises(UsageError, match="q is required unless a continuation is given"):
            account.search.search_page()
        with pytest.raises(UsageError, match="type is required"):
            account.recordings.list_page(continuation="")
        assert route.call_count == 1

    @respx.mock
    @pytest.mark.parametrize(
        "continuation",
        [
            f"{ORIGIN}/12345/people.json?page=2",  # another operation
            f"{ORIGIN}/99999/projects.json?page=2",  # another account
            f"{ORIGIN}/12345/projects.json/x?page=2",  # another path
            f"{ORIGIN}/1234%35/projects.json?page=2",  # the account's path, spelled another way
        ],
    )
    def test_continuation_for_another_path_is_refused_before_any_request(self, account, continuation):
        route = respx.route().mock(return_value=httpx.Response(200, json=[]))
        with pytest.raises(UsageError, match="another list"):
            account.projects.list_page(continuation=continuation)
        assert route.call_count == 0

    @respx.mock
    def test_cross_origin_next_link_is_refused(self, account):
        respx.get(PROJECTS).mock(
            return_value=httpx.Response(
                200,
                json=[_project(1)],
                headers={"Link": '<https://evil.example.com/12345/projects.json?page=2>; rel="next"'},
            )
        )
        with pytest.raises(ApiError, match="different origin"):
            account.projects.list_page()

    @pytest.mark.parametrize(
        "continuation",
        [
            "https://evil.example.com/12345/projects.json?page=2",
            "http://3.basecampapi.com/12345/projects.json?page=2",
            "https://3.basecampapi.com:8443/12345/projects.json?page=2",
            "/12345/projects.json?page=2",
            "projects.json?page=2",
            "//3.basecampapi.com/12345/projects.json",
            # Localhost is exempt from the transport's HTTPS guard, so only the
            # continuation's own origin check refuses these.
            "http://localhost/12345/projects.json?page=2",
            "http://localhost:1/12345/projects.json?page=2",
            # Userinfo would have httpx send Basic auth in place of the token.
            "https://user:pw@3.basecampapi.com/12345/projects.json?page=2",
            "https://user@3.basecampapi.com/12345/projects.json?page=2",
            # An invalid IDNA label raises IDNAError from httpx's parser.
            "https://xn--zz-.com/12345/projects.json?page=2",
        ],
    )
    def test_bad_continuation_is_refused_with_usage_before_any_request(self, account, continuation):
        with respx.mock(assert_all_called=False) as router:
            route = router.route().mock(return_value=httpx.Response(200, json=[]))
            with pytest.raises(UsageError) as exc:
                account.projects.list_page(continuation=continuation)
        assert exc.value.code == ErrorCode.USAGE
        assert route.call_count == 0

    def test_continuation_on_another_localhost_origin_is_refused_before_any_request(self):
        client = Client(config=Config(base_url="http://localhost:3000"), access_token="test-token")
        try:
            with respx.mock(assert_all_called=False) as router:
                route = router.route().mock(return_value=httpx.Response(200, json=[]))
                with pytest.raises(UsageError) as exc:
                    client.for_account("12345").projects.list_page(
                        continuation="http://localhost:1/12345/projects.json?page=2"
                    )
        finally:
            client.close()
        assert exc.value.code == ErrorCode.USAGE
        assert route.call_count == 0

    @respx.mock
    def test_empty_continuation_reads_the_first_page(self, account):
        route = respx.get(PROJECTS).mock(return_value=httpx.Response(200, json=[_project(1)]))
        account.projects.list_page(continuation="")
        assert route.call_count == 1

    @respx.mock
    def test_operation_hooks_name_the_walking_operation(self):
        seen: list[str] = []

        class Hooks(BasecampHooks):
            def on_operation_start(self, info):
                seen.append(info.operation)

        respx.get(PROJECTS).mock(return_value=httpx.Response(200, json=[]))
        client = Client(access_token="test-token", hooks=Hooks())
        try:
            client.for_account("12345").projects.list_page()
        finally:
            client.close()
        assert seen == ["list"]

    @respx.mock
    def test_never_fires_the_pagination_hook(self):
        seen: list[str] = []

        class Hooks(BasecampHooks):
            def on_operation_start(self, info):
                seen.append(f"operation:{info.operation}")

            def on_request_start(self, info):
                seen.append(f"request:{info.url}")

            def on_paginate(self, url, page):
                seen.append(f"paginate:{page}")

        respx.get(PROJECTS).mock(
            side_effect=[
                httpx.Response(200, json=[_project(1)], headers={"Link": '<?page=2>; rel="next"'}),
                httpx.Response(200, json=[_project(2)]),
            ]
        )
        client = Client(access_token="test-token", hooks=Hooks())
        try:
            projects = client.for_account("12345").projects
            first = projects.list_page()
            projects.list_page(continuation=first.next)
        finally:
            client.close()
        assert not [s for s in seen if s.startswith("paginate:")]
        assert seen == [
            "operation:list",
            f"request:{PROJECTS}",
            "operation:list",
            f"request:{PROJECTS}?page=2",
        ]

    @respx.mock
    def test_walk_is_unchanged(self, account):
        route = respx.get(PROJECTS).mock(
            side_effect=[
                httpx.Response(200, json=[_project(1)], headers={"Link": '</12345/projects.json?page=2>; rel="next"'}),
                httpx.Response(200, json=[_project(2)]),
            ]
        )
        result = account.projects.list()
        assert route.call_count == 2
        assert [p["id"] for p in result] == [1, 2]
        assert result.meta.total_count == 0


class TestPersonProgressPage:
    @respx.mock
    def test_returns_wrapper_with_events_page(self, account):
        route = respx.get(PROGRESS).mock(
            return_value=httpx.Response(
                200,
                json=_progress_body(7, [1, 2]),
                headers={"Link": '</12345/reports/users/progress/7.json?page=2>; rel="next"', "X-Total-Count": "3"},
            )
        )
        result = account.reports.person_progress_page(person_id=7)

        assert route.call_count == 1
        assert result["person"]["id"] == 7
        events = result["events"]
        assert isinstance(events, Page)
        assert [e["id"] for e in events.items] == [1, 2]
        assert events.next == f"{PROGRESS}?page=2"
        assert events.total_count == 3

    @respx.mock
    def test_continuation_page_wrapper_fields_come_from_that_response(self, account):
        respx.get(PROGRESS).mock(
            side_effect=[
                httpx.Response(
                    200,
                    json=_progress_body(7, [1, 2]),
                    headers={"Link": '</12345/reports/users/progress/7.json?page=2>; rel="next"'},
                ),
                httpx.Response(200, json={"person": {"id": 7, "name": "Renamed"}, "events": [{"id": 3}]}),
            ]
        )
        first = account.reports.person_progress_page(person_id=7)
        last = account.reports.person_progress_page(person_id=7, continuation=first["events"].next)

        assert last["person"]["name"] == "Renamed"
        assert [e["id"] for e in last["events"].items] == [3]
        assert last["events"].next is None
        assert last["events"].total_count is None

    @respx.mock
    def test_cross_origin_next_link_is_refused(self, account):
        respx.get(PROGRESS).mock(
            return_value=httpx.Response(
                200,
                json=_progress_body(7, [1]),
                headers={"Link": '<https://evil.example.com/x?page=2>; rel="next"'},
            )
        )
        with pytest.raises(ApiError, match="different origin"):
            account.reports.person_progress_page(person_id=7)

    def test_cross_origin_continuation_is_refused_before_any_request(self, account):
        with respx.mock(assert_all_called=False) as router:
            route = router.route().mock(return_value=httpx.Response(200, json=_progress_body(7, [])))
            with pytest.raises(UsageError):
                account.reports.person_progress_page(person_id=7, continuation="https://evil.example.com/x")
        assert route.call_count == 0


class TestAsyncPageReads:
    @respx.mock
    @pytest.mark.asyncio
    async def test_projects_list_page_and_continuation(self):
        route = respx.get(PROJECTS).mock(
            side_effect=[
                httpx.Response(
                    200,
                    json=[_project(1)],
                    headers={"Link": '</12345/projects.json?page=2>; rel="next"', "X-Total-Count": "2"},
                ),
                httpx.Response(200, json=[_project(2)]),
            ]
        )
        client = AsyncClient(access_token="test-token")
        try:
            account = client.for_account("12345")
            first = await account.projects.list_page()
            assert first.total_count == 2
            assert first.next == f"{PROJECTS}?page=2"
            last = await account.projects.list_page(continuation=first.next)
            assert [p["id"] for p in last.items] == [2]
            assert last.next is None
            assert route.call_count == 2
            assert str(route.calls.last.request.url) == f"{PROJECTS}?page=2"
            with pytest.raises(UsageError):
                await account.projects.list_page(continuation="/12345/projects.json?page=2")
        finally:
            await client.close()

    @respx.mock
    @pytest.mark.asyncio
    async def test_person_progress_page(self):
        respx.get(PROGRESS).mock(return_value=httpx.Response(200, json=_progress_body(7, [1])))
        client = AsyncClient(access_token="test-token")
        try:
            result = await client.for_account("12345").reports.person_progress_page(person_id=7)
        finally:
            await client.close()
        assert result["person"]["id"] == 7
        assert isinstance(result["events"], Page)
        assert result["events"].has_next is False


class TestWalkPageThatPinsNothing:
    """SPEC section 8: a walk's first request carries no ``page`` unless it is positive."""

    @respx.mock
    @pytest.mark.parametrize("page", [0, -1])
    def test_bare_array_walk_does_not_send_it_and_still_walks(self, account, page):
        route = respx.get(PROJECTS).mock(
            side_effect=[
                httpx.Response(200, json=[_project(1)], headers={"Link": '</12345/projects.json?page=2>; rel="next"'}),
                httpx.Response(200, json=[_project(2)]),
            ]
        )
        result = account.projects.list(status="archived", page=page)
        first = route.calls[0].request.url.params
        assert "page" not in first
        assert first["status"] == "archived"
        assert route.call_count == 2
        assert [p["id"] for p in result] == [1, 2]

    @respx.mock
    def test_bare_array_walk_still_sends_a_positive_page(self, account):
        route = respx.get(PROJECTS).mock(return_value=httpx.Response(200, json=[]))
        account.projects.list(page=2)
        assert route.calls.last.request.url.params["page"] == "2"

    @respx.mock
    @pytest.mark.parametrize("page", [0, -1])
    def test_keyed_walk_does_not_send_it(self, account, page):
        route = respx.get(PROGRESS).mock(return_value=httpx.Response(200, json=_progress_body(7, [1])))
        result = account.reports._paginate_key(
            "/reports/users/progress/7.json", "events", params={"page": page}, operation="GetPersonProgress"
        )
        assert "page" not in route.calls.last.request.url.params
        assert [e["id"] for e in result] == [1]

    @respx.mock
    @pytest.mark.parametrize("page", [0, -1])
    def test_wrapped_walk_does_not_send_it_and_still_walks(self, account, page):
        route = respx.get(PROGRESS).mock(
            side_effect=[
                httpx.Response(
                    200,
                    json=_progress_body(7, [1]),
                    headers={"Link": '</12345/reports/users/progress/7.json?page=2>; rel="next"'},
                ),
                httpx.Response(200, json=_progress_body(7, [2])),
            ]
        )
        result = account.reports.person_progress(person_id=7, page=page)
        assert "page" not in route.calls[0].request.url.params
        assert route.call_count == 2
        assert [e["id"] for e in result["events"]] == [1, 2]

    @respx.mock
    @pytest.mark.asyncio
    @pytest.mark.parametrize("page", [0, -1])
    async def test_async_walks_do_not_send_it(self, page):
        projects = respx.get(PROJECTS).mock(return_value=httpx.Response(200, json=[]))
        progress = respx.get(PROGRESS).mock(return_value=httpx.Response(200, json=_progress_body(7, [1])))
        client = AsyncClient(access_token="test-token")
        try:
            account = client.for_account("12345")
            await account.projects.list(page=page)
            await account.reports.person_progress(person_id=7, page=page)
            await account.reports._paginate_key(
                "/reports/users/progress/7.json", "events", params={"page": page}, operation="GetPersonProgress"
            )
        finally:
            await client.close()
        assert "page" not in projects.calls.last.request.url.params
        assert progress.call_count == 2
        assert all("page" not in c.request.url.params for c in progress.calls)


class TestARedirectIsNotAPage:
    """The transport follows no redirect, so a 3xx reaches the page read. It fails as its status."""

    @staticmethod
    def _redirect() -> httpx.Response:
        # A body and a Link a walk that decoded it as a page would continue on.
        return httpx.Response(
            302,
            json=[_project(99)],
            headers={
                "Location": "https://other.example.com/12345/projects.json?page=2",
                "Link": '</12345/projects.json?page=3>; rel="next"',
                "X-Request-Id": "req-302",
                "Retry-After": "7",
            },
        )

    @respx.mock
    def test_a_walk_raises_on_a_later_page_redirect(self, account):
        route = respx.get(PROJECTS).mock(
            side_effect=[
                httpx.Response(200, json=[_project(1)], headers={"Link": '</12345/projects.json?page=2>; rel="next"'}),
                self._redirect(),
                httpx.Response(200, json=[_project(3)]),
            ]
        )
        with pytest.raises(ApiError) as raised:
            account.projects.list()
        assert raised.value.http_status == 302
        assert route.call_count == 2

    @respx.mock
    def test_a_walk_raises_on_a_first_page_redirect(self, account):
        respx.get(PROJECTS).mock(return_value=self._redirect())
        with pytest.raises(ApiError) as raised:
            account.projects.list()
        assert raised.value.http_status == 302

    @respx.mock
    def test_a_page_read_raises_on_a_redirect(self, account):
        respx.get(PROJECTS).mock(return_value=self._redirect())
        with pytest.raises(ApiError) as raised:
            account.projects.list_page()
        assert raised.value.http_status == 302
        assert raised.value.request_id == "req-302"
        assert raised.value.retry_after == 7

    @pytest.mark.asyncio
    @respx.mock
    async def test_the_async_walk_raises_on_a_later_page_redirect(self):
        route = respx.get(PROJECTS).mock(
            side_effect=[
                httpx.Response(200, json=[_project(1)], headers={"Link": '</12345/projects.json?page=2>; rel="next"'}),
                self._redirect(),
            ]
        )
        async with AsyncClient(access_token="test-token") as client:
            with pytest.raises(ApiError) as raised:
                await client.for_account("12345").projects.list()
        assert raised.value.http_status == 302
        assert route.call_count == 2
