"""Tests for the todos update / edit / replace surface (sync + async)."""

from __future__ import annotations

import json
from pathlib import Path

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client, Config
from basecamp.errors import NotFoundError, ValidationError
from basecamp.hooks import BasecampHooks, OperationInfo

BASE = "https://3.basecampapi.com/12345"

_FIXTURES = Path(__file__).resolve().parents[3] / "spec" / "fixtures"


def load_fixture(rel: str) -> dict:
    return json.loads((_FIXTURES / rel).read_text(encoding="utf-8"))


def _todo(todo_id: int = 42, **overrides) -> dict:
    # Source the full validated fixture for shape (every required Todo field is
    # present), then keep the test-critical override values that the assertions
    # verify flow through to the PUT body.
    return {
        **load_fixture("todos/get.json"),
        "id": todo_id,
        "content": "Buy milk",
        "description": "<p>From the store</p>",
        "due_on": "2024-03-01",
        "starts_on": "2024-02-01",
        "assignees": [{"id": 100, "name": "Jane Doe"}],
        "completion_subscribers": [{"id": 555, "name": "Sub Scriber"}],
        "completed": False,
        **overrides,
    }


def _put_body(route) -> dict:
    return json.loads(route.calls[-1].request.content)


class _RecordingHooks(BasecampHooks):
    def __init__(self) -> None:
        self.operations: list[str] = []

    def on_operation_start(self, info: OperationInfo) -> None:
        self.operations.append(f"{info.service}.{info.operation}")


def _sync_todos(hooks: BasecampHooks | None = None):
    return Client(access_token="test-token", hooks=hooks).for_account("12345").todos


def _async_todos(hooks: BasecampHooks | None = None):
    return AsyncClient(access_token="test-token", hooks=hooks).for_account("12345").todos


class TestCreateTodosetTodo:
    """Loose to-dos: create directly under the project's to-do set (#12359)."""

    @respx.mock
    def test_creates_directly_under_the_todoset(self):
        route = respx.post(f"{BASE}/buckets/2/todosets/9/todos.json").mock(
            return_value=httpx.Response(201, json=_todo(1000, content="Loose task"))
        )

        todo = _sync_todos().create_todoset_todo(bucket_id=2, todoset_id=9, content="Loose task", assignee_ids=[1, 2])

        assert route.called
        body = json.loads(route.calls[-1].request.content)
        assert body["content"] == "Loose task"
        assert body["assignee_ids"] == [1, 2]
        assert todo["id"] == 1000

    @respx.mock
    def test_validation_error_surfaces(self):
        respx.post(f"{BASE}/buckets/2/todosets/9/todos.json").mock(
            return_value=httpx.Response(422, json={"error": "Content can't be blank"})
        )

        with pytest.raises(ValidationError):
            _sync_todos().create_todoset_todo(bucket_id=2, todoset_id=9, content="x")


class TestListTodosetTodos:
    """Loose to-dos: list the to-dos directly under the project's to-do set."""

    @respx.mock
    def test_lists_and_passes_status_and_completed(self):
        route = respx.get(f"{BASE}/buckets/2/todosets/9/todos.json").mock(
            return_value=httpx.Response(200, json=[_todo(1), _todo(2)])
        )

        todos = _sync_todos().list_todoset_todos(bucket_id=2, todoset_id=9, status="archived", completed=True)

        assert [t["id"] for t in todos] == [1, 2]
        params = route.calls[-1].request.url.params
        assert params["status"] == "archived"
        assert params["completed"] == "true"

    @respx.mock
    def test_not_found_surfaces(self):
        respx.get(f"{BASE}/buckets/2/todosets/9/todos.json").mock(
            return_value=httpx.Response(404, json={"error": "Not found"})
        )

        with pytest.raises(NotFoundError):
            _sync_todos().list_todoset_todos(bucket_id=2, todoset_id=9)

    @respx.mock
    @pytest.mark.asyncio
    async def test_async_lists(self):
        respx.get(f"{BASE}/buckets/2/todosets/9/todos.json").mock(return_value=httpx.Response(200, json=[_todo(3)]))

        todos = await _async_todos().list_todoset_todos(bucket_id=2, todoset_id=9)

        assert [t["id"] for t in todos] == [3]


_WEEKLY = {"schedule": {"frequency": "every_week"}, "repeats_until": "2024-06-30"}
_STOP = {"schedule": {"frequency": ""}}


def _mock_todo_routes(todo: dict):
    respx.get(f"{BASE}/todos/42.json").mock(return_value=httpx.Response(200, json=todo))
    return respx.put(f"{BASE}/todos/42.json").mock(return_value=httpx.Response(200, json=todo))


class TestRepetitionSchedule:
    """The schedule is sent only when set (SPEC.md §5 "Repetition schedule")."""

    def test_get_decodes_repetition_schedule(self):
        with respx.mock:
            respx.get(f"{BASE}/todos/42.json").mock(
                return_value=httpx.Response(200, json=load_fixture("todos/get.json"))
            )
            todo = _sync_todos().get(todo_id=42)

        schedule = todo["repetition_schedule"]
        assert schedule["frequency"] == "every_week"
        assert schedule["days"] == [4]
        assert schedule["end_date"] == "2023-06-30"

    @respx.mock
    def test_update_omits_schedule_when_unset(self):
        put_route = _mock_todo_routes(_todo(repetition_schedule=load_fixture("todos/get.json")["repetition_schedule"]))

        _sync_todos().update(todo_id=42, content="no schedule change")

        body = _put_body(put_route)
        assert "repetition_schedule_attributes" not in body
        assert "repetition_schedule" not in body

    @respx.mock
    def test_update_sends_set_schedule_verbatim(self):
        put_route = _mock_todo_routes(_todo())

        _sync_todos().update(todo_id=42, repetition_schedule_attributes=_WEEKLY)

        assert _put_body(put_route) == {"repetition_schedule_attributes": _WEEKLY}

    @respx.mock
    def test_update_blank_frequency_encodes_as_blank(self):
        put_route = _mock_todo_routes(_todo())

        _sync_todos().update(todo_id=42, repetition_schedule_attributes=_STOP)

        raw = json.loads(put_route.calls[-1].request.content)
        assert raw["repetition_schedule_attributes"] == {"schedule": {"frequency": ""}}

    @respx.mock
    def test_update_leaves_a_schedules_none_members_out(self):
        put_route = _mock_todo_routes(_todo())

        _sync_todos().update(
            todo_id=42,
            repetition_schedule_attributes={"schedule": {"frequency": "", "days": None}, "repeats_until": None},
        )

        raw = json.loads(put_route.calls[-1].request.content)
        assert raw["repetition_schedule_attributes"] == {"schedule": {"frequency": ""}}

    @respx.mock
    def test_edit_schedule_is_write_only(self):
        put_route = _mock_todo_routes(_todo(repetition_schedule=load_fixture("todos/get.json")["repetition_schedule"]))

        with _sync_todos().edit(todo_id=42) as t:
            assert t.repetition_schedule_attributes is None
            t.content = "untouched schedule"

        assert "repetition_schedule_attributes" not in _put_body(put_route)

    @respx.mock
    def test_edit_seeds_null_and_id_less_people_as_zero(self):
        put_route = _mock_todo_routes(
            _todo(assignees=[None, {"name": "No Id"}, {"id": 100, "name": "Jane Doe"}], completion_subscribers=[None])
        )

        with _sync_todos().edit(todo_id=42) as t:
            assert t.assignee_ids == [0, 0, 100]
            t.assignee_ids = [*t.assignee_ids, 7]
            t.completion_subscriber_ids = t.completion_subscriber_ids

        assert _put_body(put_route) == {"assignee_ids": [0, 0, 100, 7], "completion_subscriber_ids": [0]}

    @respx.mock
    def test_edit_a_failed_in_place_change_is_not_an_assignment(self):
        _mock_todo_routes(_todo())

        with _sync_todos().edit(todo_id=42) as t:
            with pytest.raises(ValueError):
                t.assignee_ids.remove(999)
            with pytest.raises(IndexError):
                t.completion_subscriber_ids.pop(5)

        assert [call.request.method for call in respx.calls] == ["GET"]

    @respx.mock
    def test_edit_an_iterable_that_raises_partway_changes_nothing(self):
        _mock_todo_routes(_todo())

        def ids_then_error():
            yield 7
            raise RuntimeError("source failed")

        with _sync_todos().edit(todo_id=42) as t:
            with pytest.raises(RuntimeError):
                t.assignee_ids.extend(ids_then_error())
            with pytest.raises(RuntimeError):
                t.assignee_ids += ids_then_error()
            assert t.assignee_ids == [100]

        assert [call.request.method for call in respx.calls] == ["GET"]

    @respx.mock
    def test_edit_sends_schedule_set_in_block(self):
        put_route = _mock_todo_routes(_todo())

        with _sync_todos().edit(todo_id=42) as t:
            t.repetition_schedule_attributes = _STOP

        assert _put_body(put_route) == {"repetition_schedule_attributes": {"schedule": {"frequency": ""}}}

    @respx.mock
    @pytest.mark.asyncio
    async def test_async_update_sends_schedule_only_when_set(self):
        put_route = _mock_todo_routes(_todo())

        await _async_todos().update(todo_id=42, content="plain")
        assert "repetition_schedule_attributes" not in _put_body(put_route)

        await _async_todos().update(todo_id=42, repetition_schedule_attributes=_WEEKLY)
        assert _put_body(put_route)["repetition_schedule_attributes"] == _WEEKLY


_ALL_TODO_FIELDS = (
    "content",
    "description",
    "assignee_ids",
    "completion_subscriber_ids",
    "notify",
    "due_on",
    "starts_on",
    "repetition_schedule_attributes",
)


def _routes(todo: dict | None = None):
    todo = todo if todo is not None else _todo()
    get_route = respx.get(f"{BASE}/todos/42.json").mock(return_value=httpx.Response(200, json=todo))
    put_route = respx.put(f"{BASE}/todos/42.json").mock(
        return_value=httpx.Response(200, json={**todo, "content": "written"})
    )
    return get_route, put_route


class TestSyncUpdate:
    """update is one PUT of exactly the fields the caller set (bc3#15113)."""

    @respx.mock
    def test_one_put_of_the_set_fields_and_no_get(self):
        get_route, put_route = _routes()

        result = _sync_todos().update(todo_id=42, content="Updated task")

        assert not get_route.called
        assert put_route.call_count == 1
        assert _put_body(put_route) == {"content": "Updated task"}
        assert result["content"] == "written"

    @respx.mock
    def test_empty_values_are_sent_and_clear(self):
        _, put_route = _routes()

        _sync_todos().update(todo_id=42, description="", assignee_ids=[], due_on="")

        assert _put_body(put_route) == {"description": "", "assignee_ids": [], "due_on": ""}

    @respx.mock
    def test_notify_only_when_true(self):
        _, put_route = _routes()

        _sync_todos().update(todo_id=42, content="x", notify=False)
        assert _put_body(put_route) == {"content": "x"}

        _sync_todos().update(todo_id=42, content="x", notify=True)
        assert _put_body(put_route) == {"content": "x", "notify": True}

    @respx.mock
    def test_dates_go_out_as_given_for_basecamp_to_settle(self):
        _, put_route = _routes()

        _sync_todos().update(todo_id=42, starts_on="2024-02-01")
        assert _put_body(put_route) == {"starts_on": "2024-02-01"}

        _sync_todos().update(todo_id=42, due_on="")
        assert _put_body(put_route) == {"due_on": ""}

    @respx.mock
    def test_a_call_that_sets_nothing_is_sent_as_it_is(self):
        get_route, put_route = _routes()

        _sync_todos().update(todo_id=42)

        assert not get_route.called
        assert put_route.call_count == 1
        assert put_route.calls[-1].request.content in (b"", b"{}")

    @respx.mock
    def test_every_field_at_once(self):
        _, put_route = _routes()

        _sync_todos().update(
            todo_id=42,
            content="c",
            description="d",
            assignee_ids=[1],
            completion_subscriber_ids=[2],
            notify=True,
            due_on="2024-03-01",
            starts_on="2024-02-01",
            repetition_schedule_attributes=_WEEKLY,
        )

        assert set(_put_body(put_route)) == set(_ALL_TODO_FIELDS)

    @respx.mock
    def test_hooks_observe_replace_alone(self):
        _routes()

        hooks = _RecordingHooks()
        _sync_todos(hooks).update(todo_id=42, content="observed")

        assert hooks.operations == ["todos.replace"]


class TestSyncEdit:
    """edit GETs, then PUTs only the fields its block assigned."""

    @respx.mock
    def test_sends_only_the_assigned_fields(self):
        _, put_route = _routes()

        with _sync_todos().edit(todo_id=42) as t:
            assert t.content == "Buy milk"
            assert t.description == "<p>From the store</p>"
            assert t.assignee_ids == [100]
            assert t.completion_subscriber_ids == [555]
            assert t.due_on == "2024-03-01"
            assert t.starts_on == "2024-02-01"
            assert t.notify is False
            assert t.repetition_schedule_attributes is None
            t.content = f"🚨 {t.content}"

        assert _put_body(put_route) == {"content": "🚨 Buy milk"}
        assert t.result["content"] == "written"

    @respx.mock
    def test_assigning_the_value_already_there_still_sends_it(self):
        _, put_route = _routes()

        with _sync_todos().edit(todo_id=42) as t:
            t.description = t.description
            t.assignee_ids = t.assignee_ids

        assert _put_body(put_route) == {"description": "<p>From the store</p>", "assignee_ids": [100]}

    @respx.mock
    def test_clearing_sends_the_empty_value(self):
        _, put_route = _routes()

        with _sync_todos().edit(todo_id=42) as t:
            t.description = ""
            t.assignee_ids = []
            t.due_on = ""

        assert _put_body(put_route) == {"description": "", "assignee_ids": [], "due_on": ""}

    @respx.mock
    def test_a_block_that_assigns_nothing_sends_no_put_and_returns_the_read(self):
        get_route, put_route = _routes()

        with _sync_todos().edit(todo_id=42) as t:
            _ = t.content

        assert get_route.call_count == 1
        assert not put_route.called
        assert t.result["content"] == "Buy milk"

    @respx.mock
    def test_changing_a_list_in_place_counts_as_assigning_it(self):
        _, put_route = _routes()

        with _sync_todos().edit(todo_id=42) as t:
            before = list(t.assignee_ids)
            t.assignee_ids.append(7)

        assert _put_body(put_route) == {"assignee_ids": [*before, 7]}

    @pytest.mark.parametrize(
        "change",
        [
            lambda ids: ids.extend([7]),
            lambda ids: ids.insert(0, 7),
            lambda ids: ids.clear(),
            lambda ids: ids.pop(),
            lambda ids: ids.reverse(),
            lambda ids: ids.sort(),
            lambda ids: ids.__setitem__(0, 7),
            lambda ids: ids.__delitem__(0),
            lambda ids: ids.__iadd__([7]),
            lambda ids: ids.__imul__(1),
        ],
    )
    @respx.mock
    def test_every_in_place_change_through_an_alias_counts(self, change):
        _, put_route = _routes()

        with _sync_todos().edit(todo_id=42) as t:
            ids = t.completion_subscriber_ids  # [555] from the read
            change(ids)

        assert set(_put_body(put_route)) == {"completion_subscriber_ids"}

    @respx.mock
    def test_reading_a_list_is_not_an_assignment(self):
        _, put_route = _routes()

        with _sync_todos().edit(todo_id=42) as t:
            _ = [*t.assignee_ids, 7]
            _ = len(t.assignee_ids)

        assert not put_route.called

    @respx.mock
    def test_notify_alone_sends_no_put(self):
        _, put_route = _routes()

        for notify in (True, False):
            with _sync_todos().edit(todo_id=42) as t:
                t.notify = notify
            assert not put_route.called
            assert t.result["content"] == "Buy milk"

    @respx.mock
    def test_assigning_none_or_a_false_notify_sends_nothing(self):
        _, put_route = _routes()

        with _sync_todos().edit(todo_id=42) as t:
            t.content = None  # type: ignore[assignment]
            t.notify = False

        assert not put_route.called

    @respx.mock
    def test_notify_assigned_true_is_sent(self):
        _, put_route = _routes()

        with _sync_todos().edit(todo_id=42) as t:
            t.assignee_ids = [100, 7]
            t.notify = True

        assert _put_body(put_route) == {"assignee_ids": [100, 7], "notify": True}

    @respx.mock
    def test_exception_aborts_without_put(self):
        _, put_route = _routes()

        with pytest.raises(RuntimeError, match="abort"), _sync_todos().edit(todo_id=42) as t:
            t.content = "never written"
            raise RuntimeError("abort")

        assert not put_route.called

    @respx.mock
    def test_result_raises_before_completion(self):
        _routes()

        edit = _sync_todos().edit(todo_id=42)
        with pytest.raises(RuntimeError, match="edit has not completed"):
            _ = edit.result

    @respx.mock
    def test_reentering_forgets_the_last_blocks_assignments(self):
        _, put_route = _routes()

        edit = _sync_todos().edit(todo_id=42)
        with edit as t:
            t.content = "first"
        with edit as t:
            t.description = "second"

        assert _put_body(put_route) == {"description": "second"}

    @respx.mock
    def test_the_read_revalidates(self):
        get_route, _ = _routes()

        with _sync_todos().edit(todo_id=42) as t:
            t.content = "x"

        assert get_route.calls[-1].request.headers["Cache-Control"] == "no-cache"

    @respx.mock
    def test_a_read_that_is_not_an_object_seeds_empty_fields(self):
        respx.get(f"{BASE}/todos/42.json").mock(return_value=httpx.Response(200, json=[]))
        put_route = respx.put(f"{BASE}/todos/42.json").mock(return_value=httpx.Response(200, json=_todo()))

        with _sync_todos().edit(todo_id=42) as t:
            assert t.content == ""
            assert t.assignee_ids == []
            t.content = "set"

        assert _put_body(put_route) == {"content": "set"}

    @respx.mock
    def test_hooks_observe_get_then_replace(self):
        _routes()

        hooks = _RecordingHooks()
        with _sync_todos(hooks).edit(todo_id=42) as t:
            t.content = "observed"

        assert hooks.operations == ["todos.get", "todos.replace"]


class TestSyncReplace:
    @respx.mock
    def test_sparse_replace_issues_no_get_and_sends_unset_clearables_cleared(self):
        get_route = respx.get(f"{BASE}/todos/42.json").mock(return_value=httpx.Response(200, json=_todo()))
        put_route = respx.put(f"{BASE}/todos/42.json").mock(return_value=httpx.Response(200, json=_todo()))

        result = _sync_todos().replace(todo_id=42, content="the whole new todo")

        assert result["id"] == 42
        assert not get_route.called
        # Every explicitClears member goes out as its clear; notify and the
        # repetition schedule are not cleared, so unset they stay off the wire. Exact, so a fill of
        # either, or a null, fails here.
        assert _put_body(put_route) == {
            "content": "the whole new todo",
            "description": "",
            "assignee_ids": [],
            "completion_subscriber_ids": [],
            "due_on": "",
            "starts_on": "",
        }

    @respx.mock
    def test_replace_start_date_alone_is_sent_with_the_same_due_date(self):
        put_route = respx.put(f"{BASE}/todos/42.json").mock(return_value=httpx.Response(200, json=_todo()))

        _sync_todos().replace(todo_id=42, content="dated", starts_on="2024-02-01")

        body = _put_body(put_route)
        assert body["starts_on"] == "2024-02-01"
        assert body["due_on"] == "2024-02-01"

    @respx.mock
    def test_replace_caller_values_win_over_the_fill(self):
        put_route = respx.put(f"{BASE}/todos/42.json").mock(return_value=httpx.Response(200, json=_todo()))

        _sync_todos().replace(
            todo_id=42,
            content="set",
            description="<p>kept</p>",
            assignee_ids=[100],
            completion_subscriber_ids=[555],
            due_on="2024-03-01",
            starts_on="2024-02-01",
            notify=True,
        )

        assert _put_body(put_route) == {
            "content": "set",
            "description": "<p>kept</p>",
            "assignee_ids": [100],
            "completion_subscriber_ids": [555],
            "due_on": "2024-03-01",
            "starts_on": "2024-02-01",
            "notify": True,
        }

    @respx.mock
    def test_replace_explicit_empty_due_date_is_not_replaced_by_the_start_date(self):
        # The default-from rule fills only an UNSET due date; a caller's "" stands.
        put_route = respx.put(f"{BASE}/todos/42.json").mock(return_value=httpx.Response(200, json=_todo()))

        _sync_todos().replace(todo_id=42, content="x", due_on="", starts_on="2024-02-01")

        body = _put_body(put_route)
        assert body["due_on"] == ""
        assert body["starts_on"] == "2024-02-01"


class TestAsyncUpdate:
    @respx.mock
    @pytest.mark.asyncio
    async def test_one_put_of_the_set_fields_and_no_get(self):
        get_route, put_route = _routes()

        result = await _async_todos().update(todo_id=42, content="Updated task", notify=False)

        assert not get_route.called
        assert _put_body(put_route) == {"content": "Updated task"}
        assert result["content"] == "written"

    @respx.mock
    @pytest.mark.asyncio
    async def test_hooks_observe_replace_alone(self):
        _routes()

        hooks = _RecordingHooks()
        await _async_todos(hooks).update(todo_id=42, content="observed")

        assert hooks.operations == ["todos.replace"]


class TestAsyncEdit:
    @respx.mock
    @pytest.mark.asyncio
    async def test_sends_only_the_assigned_fields(self):
        _, put_route = _routes()

        async with _async_todos().edit(todo_id=42) as t:
            t.content = f"🚨 {t.content}"

        assert t.result["content"] == "written"
        assert _put_body(put_route) == {"content": "🚨 Buy milk"}

    @respx.mock
    @pytest.mark.asyncio
    async def test_a_block_that_assigns_nothing_sends_no_put(self):
        _, put_route = _routes()

        async with _async_todos().edit(todo_id=42) as t:
            pass

        assert not put_route.called
        assert t.result["content"] == "Buy milk"

    @respx.mock
    @pytest.mark.asyncio
    async def test_exception_aborts_without_put(self):
        _, put_route = _routes()

        with pytest.raises(RuntimeError, match="abort"):
            async with _async_todos().edit(todo_id=42) as t:
                t.content = "never written"
                raise RuntimeError("abort")

        assert not put_route.called

    @respx.mock
    @pytest.mark.asyncio
    async def test_result_raises_before_completion(self):
        _routes()

        edit = _async_todos().edit(todo_id=42)
        with pytest.raises(RuntimeError, match="edit has not completed"):
            _ = edit.result


class TestAsyncReplace:
    @respx.mock
    @pytest.mark.asyncio
    async def test_sparse_replace_issues_no_get(self):
        get_route = respx.get(f"{BASE}/todos/42.json").mock(return_value=httpx.Response(200, json=_todo()))
        put_route = respx.put(f"{BASE}/todos/42.json").mock(return_value=httpx.Response(200, json=_todo()))

        await _async_todos().replace(todo_id=42, content="verbatim", starts_on="2024-02-01", notify=False)

        assert not get_route.called
        assert _put_body(put_route) == {
            "content": "verbatim",
            "description": "",
            "assignee_ids": [],
            "completion_subscriber_ids": [],
            "due_on": "2024-02-01",
            "starts_on": "2024-02-01",
            "notify": False,
        }


class TestDescriptionAttachments:
    @respx.mock
    def test_get_preserves_dimension_float_and_none(self):
        """A Todo's rich-text description is paired with a description_attachments
        array. Pixel dimensions arrive float-spelled (1024.0) for images and null
        for non-image blobs. The service returns the parsed response dict, so
        httpx/json preserves both the float and None verbatim — Python performs
        no int coercion. The generated TypedDict types these honestly as
        ``NotRequired[Optional[int | float]]`` (the schema is nullable and the
        FlexInt dimension may arrive as a float), so both the float value and
        None below are within the declared type. See SPEC.md §10 Type Fidelity.
        """
        todo = _todo(
            77,
            description_attachments=[
                {
                    "id": 1069480000,
                    "sgid": "BAh-img",
                    "filename": "leto-schematic.png",
                    "content_type": "image/png",
                    "byte_size": 284111,
                    "download_url": f"{BASE}/buckets/1/blobs/img/download/leto-schematic.png",
                    "width": 1024.0,
                    "height": 768,
                    "previewable": True,
                    "preview_url": f"{BASE}/buckets/1/blobs/img/previews/leto-schematic.png",
                    "thumbnail_url": f"{BASE}/buckets/1/blobs/img/thumbnails/leto-schematic.png",
                },
                {
                    "id": 1069480001,
                    "sgid": "BAh-pdf",
                    "filename": "leto-spec.pdf",
                    "content_type": "application/pdf",
                    "byte_size": 1048576,
                    "download_url": f"{BASE}/buckets/1/blobs/pdf/download/leto-spec.pdf",
                    "width": None,
                    "height": None,
                    "previewable": False,
                    "preview_url": f"{BASE}/buckets/1/blobs/pdf/previews/leto-spec.pdf",
                    "thumbnail_url": f"{BASE}/buckets/1/blobs/pdf/thumbnails/leto-spec.pdf",
                },
            ],
        )
        respx.get(f"{BASE}/todos/77.json").mock(return_value=httpx.Response(200, json=todo))

        result = _sync_todos().get(todo_id=77)
        attachments = result["description_attachments"]
        assert len(attachments) == 2

        # Float-spelled 1024.0 is preserved verbatim, as a Python float — the
        # runtime performs no integer coercion (unlike Go's FlexInt).
        assert attachments[0]["width"] == 1024
        assert isinstance(attachments[0]["width"], float)
        assert attachments[0]["height"] == 768
        # None is preserved verbatim despite the TypedDict's non-optional width.
        assert attachments[1]["width"] is None
        assert attachments[1]["height"] is None


# Instant retries: CompleteTodo's retry config would otherwise back off ~1s.
_FAST = Config(base_delay=0.0, max_jitter=0.0)


class TestCompleteRetriesIdempotentPost:
    """CompleteTodo is a POST flagged idempotent in metadata, so it must be
    retried on a transient 503. Driving the generated ``todos.complete`` service
    (not the raw HTTP client) exercises the metadata idempotency gate
    (``_is_retryable_operation``), so these fail if CompleteTodo's ``idempotent``
    flag is flipped off. Sync and async use separate retry loops (_http.py vs
    _async_http.py), so both are pinned. Regression guard for #439 / #417.
    """

    @respx.mock
    def test_sync_retries_on_503_then_succeeds(self):
        route = respx.post(f"{BASE}/todos/42/completion.json")
        route.side_effect = [httpx.Response(503), httpx.Response(204)]

        client = Client(access_token="test-token", config=_FAST)
        client.for_account("12345").todos.complete(todo_id=42)

        assert route.call_count == 2  # initial 503 + 1 retry that succeeds

    @respx.mock
    @pytest.mark.asyncio
    async def test_async_retries_on_503_then_succeeds(self):
        route = respx.post(f"{BASE}/todos/42/completion.json")
        route.side_effect = [httpx.Response(503), httpx.Response(204)]

        client = AsyncClient(access_token="test-token", config=_FAST)
        await client.for_account("12345").todos.complete(todo_id=42)

        assert route.call_count == 2  # initial 503 + 1 retry that succeeds
