"""Tests for the PingsService.

A Ping is a private conversation held in its own bucket (bucket type and wire
path "Circle") with one Campfire. A Ping's id is its bucket's id, so the
``bucket.id`` a ping's chat lines carry is the id ``get`` takes.
"""

from __future__ import annotations

import json
from pathlib import Path

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client
from basecamp.errors import ForbiddenError, NotFoundError, ValidationError

BASE = "https://3.basecampapi.com/12345"
FIXTURES = Path(__file__).resolve().parents[3] / "spec" / "fixtures" / "pings"

DISABLED = {"error": "Pings have been disabled"}


def _fixture(name: str):
    return json.loads((FIXTURES / name).read_text())


def _pings():
    return Client(access_token="test-token").for_account("12345").pings


def _async_pings():
    return AsyncClient(access_token="test-token").for_account("12345").pings


class TestList:
    @respx.mock
    def test_lists_the_callers_pings(self):
        respx.get(f"{BASE}/circles.json").mock(return_value=httpx.Response(200, json=_fixture("list.json")))

        result = _pings().list()

        assert len(result) == 2
        assert result[0]["id"] == 2085958600
        assert result[0]["named"] is True
        assert result[0]["room_url"].endswith("/buckets/2085958600/chats/1069479600.json")
        assert result[0]["links"]["lines"].endswith("/chats/1069479600/lines.json")
        assert [p["name"] for p in result[0]["people"]] == ["Annie Bryan", "Cheryl Walters"]
        assert result.meta.total_count == 2

    @respx.mock
    def test_an_empty_array_is_an_empty_list(self):
        respx.get(f"{BASE}/circles.json").mock(return_value=httpx.Response(200, json=[]))

        assert list(_pings().list()) == []

    @respx.mock
    def test_403_when_the_caller_cannot_ping(self):
        respx.get(f"{BASE}/circles.json").mock(return_value=httpx.Response(403, json=DISABLED))

        with pytest.raises(ForbiddenError):
            _pings().list()


class TestGet:
    @respx.mock
    def test_returns_the_ping(self):
        route = respx.get(f"{BASE}/circles/2085958600.json").mock(
            return_value=httpx.Response(200, json=_fixture("get.json"))
        )

        ping = _pings().get(ping_id=2085958600)

        assert route.called
        assert ping["id"] == 2085958600
        assert ping["title"] == "Launch crew"
        assert ping["room_url"] == "https://3.basecampapi.com/195539477/buckets/2085958600/chats/1069479600.json"

    @respx.mock
    def test_404_for_a_bucket_that_is_not_a_ping(self):
        respx.get(f"{BASE}/circles/999.json").mock(return_value=httpx.Response(404, json={"error": "Record not found"}))

        with pytest.raises(NotFoundError):
            _pings().get(ping_id=999)

    @respx.mock
    def test_403_when_the_caller_cannot_ping(self):
        respx.get(f"{BASE}/circles/2085958600.json").mock(return_value=httpx.Response(403, json=DISABLED))

        with pytest.raises(ForbiddenError) as raised:
            _pings().get(ping_id=2085958600)

        assert raised.value.http_status == 403


class TestCreate:
    @respx.mock
    def test_sends_the_people_alone_by_default(self):
        route = respx.post(f"{BASE}/circles.json").mock(return_value=httpx.Response(201, json=_fixture("get.json")))

        ping = _pings().create(user_ids=[1049715915, 1049715916])

        assert ping["id"] == 2085958600
        assert json.loads(route.calls.last.request.content) == {"user_ids": [1049715915, 1049715916]}

    @respx.mock
    def test_sends_new_group_when_set(self):
        route = respx.post(f"{BASE}/circles.json").mock(return_value=httpx.Response(201, json=_fixture("get.json")))

        _pings().create(user_ids=[1049715915, 1049715916], new_group=True)

        assert json.loads(route.calls.last.request.content) == {
            "user_ids": [1049715915, 1049715916],
            "new_group": True,
        }

    @respx.mock
    def test_403_when_the_caller_cannot_ping(self):
        respx.post(f"{BASE}/circles.json").mock(return_value=httpx.Response(403, json=DISABLED))

        with pytest.raises(ForbiddenError):
            _pings().create(user_ids=[1049715915])

    @respx.mock
    def test_422_when_nobody_in_the_ping_can_ping(self):
        respx.post(f"{BASE}/circles.json").mock(return_value=httpx.Response(422))

        with pytest.raises(ValidationError):
            _pings().create(user_ids=[1049715915])


@pytest.mark.asyncio
class TestAsync:
    @respx.mock
    async def test_list(self):
        respx.get(f"{BASE}/circles.json").mock(return_value=httpx.Response(200, json=_fixture("list.json")))

        result = await _async_pings().list()

        assert [c["id"] for c in result] == [2085958600, 2085958601]

    @respx.mock
    async def test_get_404_surfaces_as_not_found(self):
        respx.get(f"{BASE}/circles/999.json").mock(return_value=httpx.Response(404, json={"error": "Record not found"}))

        with pytest.raises(NotFoundError):
            await _async_pings().get(ping_id=999)

    @respx.mock
    async def test_create_sends_new_group_only_when_set(self):
        route = respx.post(f"{BASE}/circles.json").mock(return_value=httpx.Response(201, json=_fixture("get.json")))
        pings = _async_pings()

        await pings.create(user_ids=[1])
        await pings.create(user_ids=[1, 2], new_group=True)

        sent = [json.loads(call.request.content) for call in route.calls]
        assert sent == [{"user_ids": [1]}, {"user_ids": [1, 2], "new_group": True}]


# The Pings people-picker. `value` is what the picker sends back, and its JSON
# type follows `type`: an integer person id, a "1,2,3" id list for a group,
# "circle:<id>" for an existing Ping.
AUTOCOMPLETABLES = [
    {
        "type": "person",
        "value": 1049715915,
        "name": "Annie Bryan",
        "avatar_url": "https://3.basecamp-static.com/195539477/people/1049715915/avatar",
        "rank": 1,
        "client": False,
        "agent": False,
        "employee": True,
        "company_id": 1033447817,
        "company_name": "Honcho Design",
        "mentionable": {
            "sgid": "BAh7CEkiCGdpZAY6BkVUSSIrZ2lkOi8vYmMzL1BlcnNvbi8xMDQ5NzE1OTE1--aabbccdd",
            "gid": "gid://bc3/Person/1049715915",
            "name": "Annie Bryan",
            "type": "person",
        },
        # Display strings localized for the viewer, not ISO dates.
        "out_of_office": {"start_date": "Dec 10", "end_date": "Dec 12", "back_on_date": "Dec 15"},
    },
    {
        "type": "group",
        "value": "1049715915,1049715916",
        "name": "Design (2)",
        "avatar_url": "https://3.basecamp-static.com/195539477/groups/avatar",
        "rank": 2,
    },
    {
        "type": "circle",
        "value": "circle:2085958600",
        "name": "Launch crew (3)",
        "avatar_url": "https://3.basecamp-static.com/195539477/circles/2085958600/avatar",
        "rank": 2,
        "description": "Annie Bryan, Cheryl Walters",
        "url": "/195539477/circles/2085958600",
    },
]


class TestListPingAutocompletables:
    @respx.mock
    def test_returns_each_entry_with_its_type_dependent_value(self):
        route = respx.get(f"{BASE}/autocompletables/circles/people.json").mock(
            return_value=httpx.Response(200, json=AUTOCOMPLETABLES)
        )

        result = _pings().list_ping_autocompletables(include_circle_entries=True, include_unnamed_circles=True)

        assert dict(route.calls.last.request.url.params) == {
            "include_circle_entries": "true",
            "include_unnamed_circles": "true",
        }
        person, group, circle = result
        assert person["value"] == 1049715915
        assert isinstance(person["value"], int)
        assert person["mentionable"]["gid"] == "gid://bc3/Person/1049715915"
        assert person["out_of_office"]["back_on_date"] == "Dec 15"
        assert person["rank"] == 1
        assert group["value"] == "1049715915,1049715916"
        assert circle["value"] == "circle:2085958600"

    @respx.mock
    def test_403_when_pings_are_disabled(self):
        respx.get(f"{BASE}/autocompletables/circles/people.json").mock(return_value=httpx.Response(403, json=DISABLED))

        with pytest.raises(ForbiddenError):
            _pings().list_ping_autocompletables(people_only=True)

    @respx.mock
    @pytest.mark.asyncio
    async def test_async_returns_each_entry(self):
        route = respx.get(f"{BASE}/autocompletables/circles/people.json").mock(
            return_value=httpx.Response(200, json=AUTOCOMPLETABLES)
        )

        result = await _async_pings().list_ping_autocompletables(people_only=True)

        assert dict(route.calls.last.request.url.params) == {"people_only": "true"}
        assert [e["type"] for e in result] == ["person", "group", "circle"]
        assert result[0]["value"] == 1049715915


class TestGetMatchingPingGroups:
    URL = f"{BASE}/my/sidebar/circles/group_matches.json"

    @respx.mock
    def test_sends_each_id_and_returns_the_groups(self):
        route = respx.get(self.URL).mock(return_value=httpx.Response(200, json=_fixture("matching_groups.json")))

        result = _pings().get_matching_ping_groups(person_ids=[1049715915, 1049715916])

        assert route.calls.last.request.url.params.multi_items() == [
            ("person_ids[]", "1049715915"),
            ("person_ids[]", "1049715916"),
        ]
        assert result["forkable"] is True
        named, unnamed = result["matches"]
        assert (named["id"], named["named"]) == (2085958600, True)
        assert [p["name"] for p in named["people"]] == ["Annie Bryan", "Cheryl Walters"]
        assert unnamed["named"] is False
        assert "image_url" not in unnamed

    @respx.mock
    def test_403_when_the_caller_cannot_ping(self):
        respx.get(self.URL).mock(return_value=httpx.Response(403))

        with pytest.raises(ForbiddenError):
            _pings().get_matching_ping_groups(person_ids=[1049715915])

    @pytest.mark.asyncio
    @respx.mock
    async def test_async(self):
        respx.get(self.URL).mock(return_value=httpx.Response(200, json={"forkable": False, "matches": []}))

        result = await _async_pings().get_matching_ping_groups(person_ids=[1049715915])

        assert result == {"forkable": False, "matches": []}
