"""Tests for the MyAssignmentsService: Up Next writes and the by-project and assigned-to-others lists."""

from __future__ import annotations

import json
from pathlib import Path

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client
from basecamp.errors import BasecampError, ForbiddenError, NotFoundError, ValidationError

BASE = "https://3.basecampapi.com/12345"


def _my_assignments():
    return Client(access_token="test-token").for_account("12345").my_assignments


class TestGetMyAssignments:
    @respx.mock
    def test_decodes_assignees_with_full_person_minimal_projection(self):
        # bc3's people/_person_minimal partial renders id, name and avatar_url
        # unconditionally, so an assignee always carries all three keys (#659).
        respx.get(f"{BASE}/my/assignments.json").mock(
            return_value=httpx.Response(
                200,
                json={
                    "priorities": [
                        {
                            "id": 1,
                            "app_url": "https://3.basecamp.com/12345/buckets/2/todos/1",
                            "content": "Priority task",
                            "starts_on": None,
                            "due_on": None,
                            "bucket": {
                                "id": 2,
                                "name": "The Leto Laptop",
                                "app_url": "https://3.basecamp.com/12345/projects/2",
                            },
                            "completed": False,
                            "type": "todo",
                            "comments_count": 0,
                            "has_description": False,
                            "parent": {
                                "id": 3,
                                "title": "Launch",
                                "app_url": "https://3.basecamp.com/12345/buckets/2/todolists/3",
                            },
                            "children": [],
                            "assignees": [
                                {
                                    "id": 1049715914,
                                    "name": "Victor Cooper",
                                    "avatar_url": "https://example.com/avatar",
                                }
                            ],
                        }
                    ],
                    "non_priorities": [],
                },
            )
        )

        result = _my_assignments().get_my_assignments()

        assignee = result["priorities"][0]["assignees"][0]
        assert assignee["id"] == 1049715914
        assert assignee["name"] == "Victor Cooper"
        assert assignee["avatar_url"] == "https://example.com/avatar"


class TestPrioritizeAssignment:
    @respx.mock
    def test_posts_the_recording_id(self):
        route = respx.post(f"{BASE}/my/priorities.json").mock(return_value=httpx.Response(204))

        assert _my_assignments().prioritize_assignment(id=1069479801) is None
        assert json.loads(route.calls[-1].request.content) == {"id": 1069479801}

    @respx.mock
    def test_404_surfaces_as_not_found(self):
        respx.post(f"{BASE}/my/priorities.json").mock(return_value=httpx.Response(404, json={"error": "Not found"}))

        with pytest.raises(NotFoundError):
            _my_assignments().prioritize_assignment(id=999)


class TestDeprioritizeAssignment:
    @respx.mock
    def test_deletes_the_exact_recording(self):
        route = respx.delete(f"{BASE}/my/priorities/1069479801.json").mock(return_value=httpx.Response(204))

        assert _my_assignments().deprioritize_assignment(recording_id=1069479801) is None
        assert route.called

    @respx.mock
    def test_403_surfaces_as_forbidden(self):
        respx.delete(f"{BASE}/my/priorities/1069479801.json").mock(
            return_value=httpx.Response(403, json={"error": "Forbidden"})
        )

        with pytest.raises(ForbiddenError):
            _my_assignments().deprioritize_assignment(recording_id=1069479801)


class TestReorderUpNext:
    @respx.mock
    def test_posts_source_and_position(self):
        route = respx.post(f"{BASE}/my/priority_moves.json").mock(return_value=httpx.Response(204))

        assert _my_assignments().reorder_up_next(source_id=1069479801, position=1) is None
        assert json.loads(route.calls[-1].request.content) == {"source_id": 1069479801, "position": 1}

    @respx.mock
    def test_typed_400_surfaces(self):
        respx.post(f"{BASE}/my/priority_moves.json").mock(
            return_value=httpx.Response(400, json={"error": "Position must be an integer."})
        )

        with pytest.raises(BasecampError):
            _my_assignments().reorder_up_next(source_id=1069479801, position=2)

    @respx.mock
    def test_typed_422_surfaces_as_validation_error(self):
        respx.post(f"{BASE}/my/priority_moves.json").mock(
            return_value=httpx.Response(422, json={"error": "Position must be between 1 and 3."})
        )

        with pytest.raises(ValidationError):
            _my_assignments().reorder_up_next(source_id=1069479801, position=99)

    @respx.mock
    def test_bare_bodyless_404_surfaces_as_not_found(self):
        respx.post(f"{BASE}/my/priority_moves.json").mock(return_value=httpx.Response(404))

        with pytest.raises(NotFoundError):
            _my_assignments().reorder_up_next(source_id=999, position=1)


FIXTURES = Path(__file__).resolve().parents[3] / "spec" / "fixtures" / "my_assignments"

# A cursor with the escaped characters a decode and a rebuild would change.
CURSOR = "eyJwYWdlIjoyfQ%2B%2F%3D%3D"


def _fixture(name: str):
    return json.loads((FIXTURES / name).read_text(encoding="utf-8"))


def _two_pages(path: str, page: str, first, second) -> list[str]:
    """Answer path's first request with first and a next link, and that link with second.

    Returns the queries sent, in order.
    """
    queries: list[str] = []

    def answer(request: httpx.Request) -> httpx.Response:
        query = request.url.query.decode()
        queries.append(query)
        if query == f"page={page}":
            return httpx.Response(200, json=second)
        return httpx.Response(200, json=first, headers={"Link": f'<{BASE}{path}?page={page}>; rel="next"'})

    respx.get(url__startswith=f"{BASE}{path}").mock(side_effect=answer)
    return queries


class TestMyTasksByProject:
    @pytest.mark.parametrize(
        ("method", "path"),
        [
            ("list_my_assignments_by_project", "/my/assignments/buckets.json"),
            ("list_my_assignings_by_project", "/my/assignings/buckets.json"),
        ],
    )
    @respx.mock
    def test_follows_the_cursor_and_keeps_a_project_that_repeats(self, method, path):
        queries = _two_pages(path, CURSOR, _fixture("by_project.json"), _fixture("by_project_next_page.json"))

        projects = getattr(_my_assignments(), method)()

        assert queries == ["", f"page={CURSOR}"]
        assert [project["id"] for project in projects] == [2085958504, 2085958503, 2085958503]
        assert projects[0]["starred"] is True
        assert projects[0]["lists"][0]["type"] == "Todolist"
        assert projects[0]["lists"][0]["title"] == "Marketing Campaign: TV Ad"
        assert projects[2]["lists"][0]["assignments"][0]["content"] == "Lisa Larue"

    @respx.mock
    def test_page_reads_one_page_and_follows_its_continuation(self):
        queries = _two_pages(
            "/my/assignments/buckets.json", CURSOR, _fixture("by_project.json"), _fixture("by_project_next_page.json")
        )

        first = _my_assignments().list_my_assignments_by_project_page()
        last = _my_assignments().list_my_assignments_by_project_page(continuation=first.next)

        assert len(first.items) == 2
        assert [project["id"] for project in last.items] == [2085958503]
        assert last.next is None
        assert queries == ["", f"page={CURSOR}"]

    @pytest.mark.asyncio
    @respx.mock
    async def test_async_walk_follows_the_cursor(self):
        queries = _two_pages(
            "/my/assignments/buckets.json", CURSOR, _fixture("by_project.json"), _fixture("by_project_next_page.json")
        )

        async with AsyncClient(access_token="test-token") as client:
            projects = await client.for_account("12345").my_assignments.list_my_assignments_by_project()

        assert len(projects) == 3
        assert queries == ["", f"page={CURSOR}"]

    # The by-project and assigned-to-others routes answer 404 where Basecamp doesn't serve them yet.
    @pytest.mark.parametrize(
        ("method", "path"),
        [
            ("list_my_assignments_by_project", "assignments/buckets.json"),
            ("list_my_assignings_by_project", "assignings/buckets.json"),
            ("list_my_overdue_assignings", "assignings/overdue.json"),
            ("list_my_completed_assignings", "assignings/completed.json"),
            ("list_my_completed_assignments", "assignments/completed.json"),
        ],
    )
    @respx.mock
    def test_404_surfaces_as_not_found(self, method, path):
        respx.get(url__startswith=f"{BASE}/my/{path}").mock(return_value=httpx.Response(404))

        with pytest.raises(NotFoundError):
            getattr(_my_assignments(), method)()


class TestAssignedToOthersAndCompleted:
    @respx.mock
    def test_overdue_assignings_follow_the_cursor(self):
        queries = _two_pages("/my/assignings/overdue.json", CURSOR, _fixture("overdue_assignings.json"), [{"id": 2}])

        overdue = _my_assignments().list_my_overdue_assignings()

        assert [assignment["id"] for assignment in overdue] == [1069479801, 2]
        assert overdue[0]["due_on"] == "2026-05-25"
        assert queries == ["", f"page={CURSOR}"]

    @respx.mock
    def test_completed_assignings_send_no_page_unless_asked(self):
        queries = _two_pages("/my/assignings/completed.json", "2", [{"id": 1}], [{"id": 2}])

        assert len(_my_assignments().list_my_completed_assignings()) == 2
        assert [a["id"] for a in _my_assignments().list_my_completed_assignings(page=2)] == [2]
        assert queries == ["", "page=2", "page=2"]

    @respx.mock
    def test_completed_assignments_ask_for_page_one(self):
        # Without a page Basecamp answers the whole list; page=1 is what makes it page.
        queries = _two_pages("/my/assignments/completed.json", "2", [{"id": 1}], [{"id": 2}])

        _my_assignments().get_my_completed_assignments()
        assert len(_my_assignments().list_my_completed_assignments()) == 2
        first = _my_assignments().list_my_completed_assignments_page()
        _my_assignments().list_my_completed_assignments_page(continuation=first.next)

        assert queries == ["", "page=1", "page=2", "page=1", "page=2"]
