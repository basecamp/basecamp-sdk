"""Single-page reads (SPEC section 8, Single-Page Reads): the ``*_page`` siblings."""

from __future__ import annotations

import dataclasses

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client, Page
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
        assert len(page) == 2
        with pytest.raises(dataclasses.FrozenInstanceError):
            page.next = "x"  # type: ignore[misc]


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
    def test_following_a_continuation_sends_one_request_to_that_url_verbatim(self, account):
        first = respx.get(PROJECTS).mock(
            return_value=httpx.Response(
                200, json=[_project(1)], headers={"Link": '</12345/projects/archive.json?page=2>; rel="next"'}
            )
        )
        second = respx.get(f"{ORIGIN}/12345/projects/archive.json").mock(
            return_value=httpx.Response(200, json=[_project(3)])
        )
        continuation = account.projects.list_page().next
        assert isinstance(continuation, str)

        # Query arguments are ignored once a continuation is given.
        page = account.projects.list_page(status="trashed", page=9, continuation=str(continuation))

        assert first.call_count == 1
        assert second.call_count == 1
        assert str(second.calls.last.request.url) == f"{ORIGIN}/12345/projects/archive.json?page=2"
        assert [p["id"] for p in page.items] == [3]
        assert page.next is None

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
        ],
    )
    def test_bad_continuation_is_refused_with_usage_before_any_request(self, account, continuation):
        with respx.mock(assert_all_called=False) as router:
            route = router.route().mock(return_value=httpx.Response(200, json=[]))
            with pytest.raises(UsageError) as exc:
                account.projects.list_page(continuation=continuation)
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
