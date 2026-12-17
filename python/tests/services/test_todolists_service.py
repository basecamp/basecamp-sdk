"""Tests for the todolist reposition and update/edit/replace surfaces (sync + async)."""

from __future__ import annotations

import json
from pathlib import Path

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client
from basecamp.errors import ApiError, NotFoundError
from basecamp.hooks import BasecampHooks, OperationInfo

BASE = "https://3.basecampapi.com/12345"

_FIXTURES = Path(__file__).resolve().parents[3] / "spec" / "fixtures"


def _todolist(name: str) -> dict:
    """Minimal Todolist payload for the metadata/hook tests.

    These tests are about operation identity and resource-id scoping, not
    payload shape — but a stub must not contradict the contract either.
    bubble_up_url is @required on Todolist (todolists/_todolist.json.jbuilder
    always passes bubbleupable: true), so it belongs here even though nothing
    below reads it. color and comments_app_url are @required for the same
    reason (#630): the jbuilder emits color in both branches of its
    todolist_group? conditional and comments_app_url from a route helper.
    Python's TypedDict does not decode strictly, so leaving them out would be
    invisible here and still a body BC3 cannot produce. Full-shape coverage
    lives in spec/fixtures, which `make check-fixture-coverage` validates.
    """
    return {
        "id": 2,
        "name": name,
        "description_attachments": [],
        "bubble_up_url": "https://3.basecampapi.com/12345/buckets/1/recordings/2/bubble_up.json",
        "color": "blue",
        "comments_app_url": "https://3.basecamp.com/12345/buckets/1/recordings/2/comments",
    }


def _todolist_full(**overrides) -> dict:
    """Full validated Todolist shape, with the write-path values under test.

    Sourced from the same fixture `make check-fixture-coverage` validates, so
    every required field is present; the overrides are only the values the
    body assertions trace through the GET → PUT round trip.
    """
    return {
        **json.loads((_FIXTURES / "todolists" / "get.json").read_text(encoding="utf-8")),
        "id": 2,
        "name": "Hardware",
        "title": "Hardware",
        "description": "<p>Ship the hardware</p>",
        **overrides,
    }


def _group_full(**overrides) -> dict:
    """Full validated group shape, from the group fixture.

    A group is a Todolist. BC3 has no group model — todolists/groups/{index,
    show}.json.jbuilder render todolists/_todolist.json.jbuilder — so the group
    fixture carries the same `description`/`description_attachments` a list
    does and reports `"type": "Todolist"`. Since #544 there is one declared
    shape for both, and the variants are told apart structurally:
    `group_position_url` here stands in for the list's `groups_url`. Never the
    type string.
    """
    return {
        **json.loads((_FIXTURES / "todolist_groups" / "get.json").read_text(encoding="utf-8")),
        **overrides,
    }


class _RecordingHooks(BasecampHooks):
    def __init__(self) -> None:
        self.operations: list[OperationInfo] = []

    def on_operation_start(self, info: OperationInfo) -> None:
        self.operations.append(info)


def _operation_names(hooks: _RecordingHooks) -> list[str]:
    return [f"{info.service}.{info.operation}" for info in hooks.operations]


def _put_body(route) -> dict:
    return json.loads(route.calls[-1].request.content)


def _sync_todolists(hooks: BasecampHooks | None = None):
    return Client(access_token="test-token", hooks=hooks).for_account("12345").todolists


def _async_todolists(hooks: BasecampHooks | None = None):
    return AsyncClient(access_token="test-token", hooks=hooks).for_account("12345").todolists


class TestSyncReposition:
    @respx.mock
    def test_reposition_sends_position(self):
        route = respx.put(f"{BASE}/todosets/todolists/42/position.json").mock(return_value=httpx.Response(204))

        result = _sync_todolists().reposition(todolist_id=42, position=3)

        assert result is None
        assert route.called
        assert _put_body(route)["position"] == 3

    @respx.mock
    def test_reposition_not_found(self):
        respx.put(f"{BASE}/todosets/todolists/999/position.json").mock(
            return_value=httpx.Response(404, json={"error": "Not found"})
        )

        with pytest.raises(NotFoundError):
            _sync_todolists().reposition(todolist_id=999, position=1)


class TestAsyncReposition:
    @pytest.mark.asyncio
    @respx.mock
    async def test_reposition_sends_position(self):
        route = respx.put(f"{BASE}/todosets/todolists/42/position.json").mock(return_value=httpx.Response(204))

        result = await _async_todolists().reposition(todolist_id=42, position=3)

        assert result is None
        assert route.called
        assert _put_body(route)["position"] == 3

    @pytest.mark.asyncio
    @respx.mock
    async def test_reposition_not_found(self):
        respx.put(f"{BASE}/todosets/todolists/999/position.json").mock(
            return_value=httpx.Response(404, json={"error": "Not found"})
        )

        with pytest.raises(NotFoundError):
            await _async_todolists().reposition(todolist_id=999, position=1)


# The get/replace path label is the unsuffixed ``{id}``. resource_id must still
# carry it (predicate is ``endswith("Id") or == "id"``); a suffix-only
# regression would silently drop resource_id here.
class TestSyncTodolistMetadata:
    @respx.mock
    def test_get_scopes_resource_to_todolist_id(self):
        respx.get(f"{BASE}/todolists/2.json").mock(return_value=httpx.Response(200, json=_todolist("Sprint Tasks")))

        hooks = _RecordingHooks()
        c = Client(access_token="test-token", hooks=hooks)
        c.for_account("12345").todolists.get(id=2)
        c.close()

        assert len(hooks.operations) == 1
        info = hooks.operations[0]
        assert info.service == "todolists"
        assert info.operation == "get"
        assert info.resource_id == 2

    @respx.mock
    def test_replace_scopes_resource_to_todolist_id(self):
        respx.put(f"{BASE}/todolists/2.json").mock(return_value=httpx.Response(200, json=_todolist("Updated List")))

        hooks = _RecordingHooks()
        c = Client(access_token="test-token", hooks=hooks)
        c.for_account("12345").todolists.replace(id=2, name="Updated List")
        c.close()

        assert len(hooks.operations) == 1
        info = hooks.operations[0]
        assert info.service == "todolists"
        assert info.operation == "replace"
        assert info.resource_id == 2


class TestAsyncTodolistMetadata:
    @pytest.mark.asyncio
    @respx.mock
    async def test_get_scopes_resource_to_todolist_id(self):
        respx.get(f"{BASE}/todolists/2.json").mock(return_value=httpx.Response(200, json=_todolist("Sprint Tasks")))

        hooks = _RecordingHooks()
        c = AsyncClient(access_token="test-token", hooks=hooks)
        await c.for_account("12345").todolists.get(id=2)
        await c.close()

        assert len(hooks.operations) == 1
        info = hooks.operations[0]
        assert info.service == "todolists"
        assert info.operation == "get"
        assert info.resource_id == 2

    @pytest.mark.asyncio
    @respx.mock
    async def test_replace_scopes_resource_to_todolist_id(self):
        respx.put(f"{BASE}/todolists/2.json").mock(return_value=httpx.Response(200, json=_todolist("Updated List")))

        hooks = _RecordingHooks()
        c = AsyncClient(access_token="test-token", hooks=hooks)
        await c.for_account("12345").todolists.replace(id=2, name="Updated List")
        await c.close()

        assert len(hooks.operations) == 1
        info = hooks.operations[0]
        assert info.service == "todolists"
        assert info.operation == "replace"
        assert info.resource_id == 2


class TestSyncGroupRead:
    """`todolists.get` answers for a group too, through the one flat shape (#544).

    Before #544 the spec declared three shapes for this one wire body, and the
    group arm modelled no `description` at all — so a group read through it lost
    the field outright. There is now a single `Todolist`, and the group route is
    the same route: `todolists/groups/show.json.jbuilder` renders
    `todolists/_todolist.json.jbuilder`.
    """

    @respx.mock
    def test_get_returns_a_group_with_its_description_and_position_url(self):
        group = _group_full()
        respx.get(f"{BASE}/todolists/7.json").mock(return_value=httpx.Response(200, json=group))

        result = _sync_todolists().get(id=7)

        # The field the pre-#544 group projection had nowhere to put.
        assert result["description"] == "<div>Phase one hardware work</div>"
        assert result["description_attachments"] == []
        assert result["name"] == "Phase 1"
        # Discrimination is structural, never the type string: a group reports
        # "Todolist" like any list and is told apart by which URL it carries.
        assert result["type"] == "Todolist"
        assert result["group_position_url"] == group["group_position_url"]
        assert "groups_url" not in result

    @respx.mock
    def test_get_returns_a_list_with_groups_url_and_no_group_position_url(self):
        """The other side of the XOR, so the discriminator is pinned both ways."""
        respx.get(f"{BASE}/todolists/2.json").mock(return_value=httpx.Response(200, json=_todolist_full()))

        result = _sync_todolists().get(id=2)

        assert result["type"] == "Todolist"
        assert result["groups_url"]
        assert "group_position_url" not in result
        assert result["description"] == "<p>Ship the hardware</p>"


class TestExpandedRead:
    """`todolists.get(expanded=True)` asks todolists#show for the list's to-dos,
    its groups (each expanded too) and its recent completions."""

    def _expanded(self) -> dict:
        return json.loads((_FIXTURES / "todolists" / "get-expanded.json").read_text(encoding="utf-8"))

    @respx.mock
    def test_sends_expanded_and_reads_the_nested_members(self):
        route = respx.get(f"{BASE}/todolists/1069479519.json").mock(
            return_value=httpx.Response(200, json=self._expanded())
        )

        result = _sync_todolists().get(id=1069479519, expanded=True)

        assert route.calls[-1].request.url.params["expanded"] == "true"
        assert result["plain_text_description"] == "Parts and wiring for the locator."
        assert [t["id"] for t in result["remaining_todos"]] == [1069479520]
        assert [t["id"] for t in result["recently_completed_todos"]] == [1069479525]
        group = result["groups"][0]
        assert group["id"] == 1069479600
        assert [t["id"] for t in group["remaining_todos"]] == [1069479601]

    @respx.mock
    def test_reads_a_person_id_inside_an_expanded_group_as_go_does(self):
        # A group's people are FlexibleInt64 sites too: an id out of int64 range
        # fails the read there, as it does at the list's own creator.
        for site in ("creator", "remaining_todos"):
            body = self._expanded()
            group = body["groups"][0]
            person = group["creator"] if site == "creator" else group["remaining_todos"][0]["creator"]
            person["id"] = "9223372036854775808"
            respx.get(f"{BASE}/todolists/1069479519.json").mock(return_value=httpx.Response(200, json=body))

            with pytest.raises(ApiError, match="GetTodolistOrGroup: person id at groups"):
                _sync_todolists().get(id=1069479519, expanded=True)

    @respx.mock
    def test_default_read_sends_no_expanded_param(self):
        route = respx.get(f"{BASE}/todolists/2.json").mock(return_value=httpx.Response(200, json=_todolist_full()))

        _sync_todolists().get(id=2)

        assert "expanded" not in route.calls[-1].request.url.params

    @respx.mock
    def test_not_found_on_an_expanded_read(self):
        respx.get(f"{BASE}/todolists/999.json").mock(return_value=httpx.Response(404, json={"error": "Not found"}))

        with pytest.raises(NotFoundError):
            _sync_todolists().get(id=999, expanded=True)

    @pytest.mark.asyncio
    @respx.mock
    async def test_async_sends_expanded(self):
        route = respx.get(f"{BASE}/todolists/1069479519.json").mock(
            return_value=httpx.Response(200, json=self._expanded())
        )

        result = await _async_todolists().get(id=1069479519, expanded=True)

        assert route.calls[-1].request.url.params["expanded"] == "true"
        assert result["groups"][0]["remaining_todos"][0]["id"] == 1069479601


class TestAsyncGroupRead:
    @pytest.mark.asyncio
    @respx.mock
    async def test_get_returns_a_group_with_its_description_and_position_url(self):
        group = _group_full()
        respx.get(f"{BASE}/todolists/7.json").mock(return_value=httpx.Response(200, json=group))

        result = await _async_todolists().get(id=7)

        assert result["description"] == "<div>Phase one hardware work</div>"
        assert result["description_attachments"] == []
        assert result["name"] == "Phase 1"
        assert result["type"] == "Todolist"
        assert result["group_position_url"] == group["group_position_url"]
        assert "groups_url" not in result


def _routes(todolist: dict | None = None):
    todolist = todolist if todolist is not None else _todolist_full()
    get_route = respx.get(f"{BASE}/todolists/2.json").mock(return_value=httpx.Response(200, json=todolist))
    put_route = respx.put(f"{BASE}/todolists/2.json").mock(
        return_value=httpx.Response(200, json={**todolist, "name": "written"})
    )
    return get_route, put_route


class TestSyncUpdate:
    """update is one PUT of exactly the fields the caller set (bc3#15113)."""

    @respx.mock
    def test_name_only_update_is_one_put_of_the_name(self):
        get_route, put_route = _routes()

        result = _sync_todolists().update(id=2, name="Renamed")

        assert not get_route.called
        assert put_route.call_count == 1
        assert _put_body(put_route) == {"name": "Renamed"}
        assert result["name"] == "written"

    @respx.mock
    def test_explicit_empty_description_is_sent_and_clears(self):
        _, put_route = _routes()

        _sync_todolists().update(id=2, description="")

        assert _put_body(put_route) == {"description": ""}

    @respx.mock
    def test_an_empty_name_goes_to_basecamp_to_refuse(self):
        _, put_route = _routes()

        _sync_todolists().update(id=2, name="")

        assert _put_body(put_route) == {"name": ""}

    @respx.mock
    def test_a_group_is_updated_the_same_way(self):
        get_route, put_route = _routes(_group_full(id=2))

        _sync_todolists().update(id=2, description="<p>Group notes</p>")

        assert not get_route.called
        assert _put_body(put_route) == {"description": "<p>Group notes</p>"}

    @respx.mock
    def test_hooks_observe_replace_alone(self):
        _routes()

        hooks = _RecordingHooks()
        _sync_todolists(hooks).update(id=2, name="observed")

        assert _operation_names(hooks) == ["todolists.replace"]
        assert hooks.operations[0].resource_id == 2


class TestSyncEdit:
    """edit GETs, then PUTs only the fields its block assigned."""

    @respx.mock
    def test_sends_only_the_assigned_fields(self):
        _, put_route = _routes()

        with _sync_todolists().edit(id=2) as tl:
            assert tl.name == "Hardware"
            assert tl.description == "<p>Ship the hardware</p>"
            assert tl.track_todolist is None
            tl.description = ""

        assert _put_body(put_route) == {"description": ""}
        assert tl.result["name"] == "written"

    @respx.mock
    def test_assigning_the_value_already_there_still_sends_it(self):
        _, put_route = _routes()

        with _sync_todolists().edit(id=2) as tl:
            tl.name = tl.name

        assert _put_body(put_route) == {"name": "Hardware"}

    @respx.mock
    def test_a_block_that_assigns_nothing_sends_no_put_and_returns_the_read(self):
        _, put_route = _routes()

        with _sync_todolists().edit(id=2) as tl:
            _ = tl.name

        assert not put_route.called
        assert tl.result["name"] == "Hardware"

    @respx.mock
    def test_exception_aborts_without_put(self):
        _, put_route = _routes()

        with pytest.raises(RuntimeError, match="abort"), _sync_todolists().edit(id=2) as tl:
            tl.name = "never written"
            raise RuntimeError("abort")

        assert not put_route.called

    @respx.mock
    def test_result_raises_before_completion(self):
        _routes()

        edit = _sync_todolists().edit(id=2)
        with pytest.raises(RuntimeError, match="edit has not completed"):
            _ = edit.result

    @respx.mock
    def test_hooks_observe_get_then_replace(self):
        _routes()

        hooks = _RecordingHooks()
        with _sync_todolists(hooks).edit(id=2) as tl:
            tl.name = "observed"

        assert _operation_names(hooks) == ["todolists.get", "todolists.replace"]


class TestSyncReplace:
    @respx.mock
    def test_sparse_replace_issues_no_get_and_sends_the_description_cleared(self):
        get_route = respx.get(f"{BASE}/todolists/2.json").mock(return_value=httpx.Response(200, json=_todolist_full()))
        put_route = respx.put(f"{BASE}/todolists/2.json").mock(
            return_value=httpx.Response(200, json=_todolist_full(name="The whole new list", description=""))
        )

        result = _sync_todolists().replace(id=2, name="The whole new list")

        assert result["name"] == "The whole new list"
        assert not get_route.called
        assert put_route.call_count == 1
        # Destructive by name: an unset description goes out as its clear, never
        # left to omission (a presence-aware server keeps what a body omits).
        assert _put_body(put_route) == {"name": "The whole new list", "description": ""}


class TestAsyncUpdate:
    @pytest.mark.asyncio
    @respx.mock
    async def test_name_only_update_is_one_put_of_the_name(self):
        get_route, put_route = _routes()

        result = await _async_todolists().update(id=2, name="Renamed")

        assert not get_route.called
        assert _put_body(put_route) == {"name": "Renamed"}
        assert result["name"] == "written"


class TestAsyncEdit:
    @pytest.mark.asyncio
    @respx.mock
    async def test_sends_only_the_assigned_fields(self):
        _, put_route = _routes()

        async with _async_todolists().edit(id=2) as tl:
            tl.description = ""

        assert _put_body(put_route) == {"description": ""}

    @pytest.mark.asyncio
    @respx.mock
    async def test_a_block_that_assigns_nothing_sends_no_put(self):
        _, put_route = _routes()

        async with _async_todolists().edit(id=2) as tl:
            pass

        assert not put_route.called
        assert tl.result["name"] == "Hardware"

    @pytest.mark.asyncio
    @respx.mock
    async def test_exception_aborts_without_put(self):
        _, put_route = _routes()

        with pytest.raises(RuntimeError, match="abort"):
            async with _async_todolists().edit(id=2) as tl:
                tl.name = "never written"
                raise RuntimeError("abort")

        assert not put_route.called


class TestAsyncReplace:
    @pytest.mark.asyncio
    @respx.mock
    async def test_sparse_replace_issues_no_get_and_sends_the_description_cleared(self):
        get_route = respx.get(f"{BASE}/todolists/2.json").mock(return_value=httpx.Response(200, json=_todolist_full()))
        put_route = respx.put(f"{BASE}/todolists/2.json").mock(
            return_value=httpx.Response(200, json=_todolist_full(name="The whole new list", description=""))
        )

        result = await _async_todolists().replace(id=2, name="The whole new list")

        assert result["name"] == "The whole new list"
        assert not get_route.called
        assert put_route.call_count == 1
        assert _put_body(put_route) == {"name": "The whole new list", "description": ""}


# Write-only: no response says whether a list is tracked, so an unset one must stay
# off the wire, and an explicit False must not.
TRACK_CASES = [(True, {"track_todolist": True}), (False, {"track_todolist": False})]


class TestTrackTodolist:
    @pytest.mark.parametrize(("track", "sent"), TRACK_CASES)
    @respx.mock
    def test_is_sent_only_when_set(self, track, sent):
        _, put = _routes()
        post = respx.post(f"{BASE}/todosets/3/todolists.json").mock(
            return_value=httpx.Response(201, json=_todolist_full())
        )
        todolists = _sync_todolists()

        todolists.update(id=2, name="Hardware", track_todolist=track)
        assert _put_body(put) == {"name": "Hardware", **sent}

        todolists.update(id=2, name="Hardware")
        assert _put_body(put) == {"name": "Hardware"}

        edit = todolists.edit(id=2)
        with edit as todolist:
            assert todolist.track_todolist is None
            todolist.track_todolist = track
        # Set alone, it still toggles tracking: Basecamp refuses a track-only
        # body, so the read's name goes beside it, the one unassigned field an
        # edit ever sends.
        assert _put_body(put) == {"name": "Hardware", **sent}

        with edit as todolist:
            todolist.description = ""
            todolist.track_todolist = track
        assert _put_body(put) == {"description": "", **sent}, "beside a stored field, no name is added"

        with edit:
            edit.description = ""
        assert _put_body(put) == {"description": ""}, "entering again must not replay it"

        # The description is filled with its clear; track_todolist never is.
        todolists.replace(id=2, name="Hardware", track_todolist=track)
        assert _put_body(put) == {"name": "Hardware", "description": "", **sent}

        todolists.replace(id=2, name="Hardware", description="<p>kept</p>", track_todolist=track)
        assert _put_body(put) == {"name": "Hardware", "description": "<p>kept</p>", **sent}

        todolists.create(todoset_id=3, name="Hardware", track_todolist=track)
        assert _put_body(post) == {"name": "Hardware", **sent}

    @pytest.mark.parametrize(("track", "sent"), TRACK_CASES)
    @pytest.mark.asyncio
    @respx.mock
    async def test_async_is_sent_only_when_set(self, track, sent):
        _, put = _routes()
        todolists = _async_todolists()

        await todolists.update(id=2, track_todolist=track)
        assert _put_body(put) == sent

        async with todolists.edit(id=2) as todolist:
            assert todolist.track_todolist is None
            todolist.track_todolist = track
        assert _put_body(put) == {"name": "Hardware", **sent}


class TestRepositionOptions:
    @respx.mock
    def test_sends_show_completed_and_parent_id(self):
        route = respx.put(f"{BASE}/todosets/todolists/42/position.json").mock(return_value=httpx.Response(204))

        _sync_todolists().reposition(todolist_id=42, position=3, show_completed=True, parent_id=7)

        assert json.loads(route.calls.last.request.content) == {"position": 3, "show_completed": True, "parent_id": 7}
