"""Typed values in the generated types and services (SPEC.md §10, Date/Time
Fields and Open Enums).

Every expectation is derived from openapi.json, never from the generated
classes themselves, so a generator that dropped a value, spelled two values as
one member, or typed a date by its member name fails here. Values stay the str a
read returns: the enums are StrEnums for naming and completion, and a value BC3
adds later is still the string it sent.
"""

from __future__ import annotations

import importlib.util
import json
import re
import typing
from enum import StrEnum
from pathlib import Path

import httpx
import pytest
import respx

from basecamp.client import Client
from basecamp.generated import types

ROOT = Path(__file__).parent.parent
_spec = importlib.util.spec_from_file_location("generate_types", ROOT / "scripts" / "generate_types.py")
assert _spec and _spec.loader
generate_types = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(generate_types)

# Through the generators' collapse: openapi.json writes each open enum as
# anyOf [known values, string].
OPENAPI = generate_types.collapse_open_enums(json.loads((ROOT.parent / "openapi.json").read_text(encoding="utf-8")))
SCHEMAS = OPENAPI["components"]["schemas"]
ENUMS = {name: s for name, s in SCHEMAS.items() if isinstance(s.get("enum"), list)}

BASE = "https://3.basecampapi.com/12345"


def make_account():
    client = Client(access_token="test-token")
    return client, client.for_account("12345")


def test_the_spec_declares_the_fourteen_open_enums():
    assert sorted(ENUMS) == [
        "AdmissionsPolicy",
        "DevicePlatform",
        "EmbedStatus",
        "FilingStatus",
        "FirstWeekDay",
        "GoogleDocumentType",
        "NotificationSettingsState",
        "ProjectConstructionStatus",
        "ProjectPurpose",
        "ProjectStatus",
        "RecordingStatus",
        "RecordingType",
        "RecurrenceFrequency",
        "TemplateAnchorKind",
    ]
    assert len(ENUMS["RecordingType"]["enum"]) == 65


@pytest.mark.parametrize("name", sorted(ENUMS))
def test_every_enum_value_has_one_distinct_member(name):
    cls = getattr(types, name)
    values = ENUMS[name]["enum"]
    assert issubclass(cls, StrEnum)
    # A duplicate value would make the second name an alias, which iteration
    # skips: equal lengths mean one distinct member per value.
    assert [m.value for m in cls] == values
    assert len(cls.__members__) == len(values)
    for value in values:
        member = cls(value)
        assert member == value
        assert isinstance(member, str)
        assert getattr(cls, member.name) is member
        assert json.dumps(member) == json.dumps(value)


def test_awkward_values_spell_readable_members():
    assert types.RecordingType.KANBAN_CARD == "Kanban::Card"
    assert types.RecordingType.CHAT_LINES_TEXT == "Chat::Lines::Text"
    assert types.RecordingType.CHAT_LINES_RICH_TEXT == "Chat::Lines::RichText"
    assert types.RecordingType.CLIENT_APPROVAL_RESPONSE == "Client::Approval::Response"
    assert types.ProjectPurpose.COMPANY_HQ == "company_hq"
    assert types.EmbedStatus.NOT_FOUND == "not_found"
    assert types.FirstWeekDay.SUNDAY == "Sunday"


def _names(annotation: str, alias: str) -> bool:
    return re.search(rf"\b{alias}\b", annotation) is not None


def test_every_member_is_annotated_by_its_format_or_enum():
    """Each property's annotation follows its OpenAPI format or enum $ref."""
    seen = {"date-time": 0, "date": 0, "either": 0, "enum": 0}
    for schema in SCHEMAS.values():
        for prop in (schema.get("properties") or {}).values():
            annotation = generate_types.schema_to_type(prop, SCHEMAS)
            ref = prop.get("$ref", "").rsplit("/", 1)[-1]
            if ref in ENUMS:
                assert annotation == f"{ref} | str"
                seen["enum"] += 1
            elif prop.get("x-basecamp-date-or-date-time"):
                assert _names(annotation, "DateOrDateTimeString"), prop
                seen["either"] += 1
            elif prop.get("format") == "date-time":
                assert _names(annotation, "DateTimeString"), prop
                seen["date-time"] += 1
            elif prop.get("format") == "date":
                assert _names(annotation, "DateString"), prop
                seen["date"] += 1
            else:
                assert "Date" not in annotation, prop
    assert seen["date-time"] >= 100
    assert seen["date"] >= 30
    assert seen["either"] == 12
    assert seen["enum"] >= 50


def test_functional_typeddicts_resolve_enum_members():
    # Recording uses the functional syntax (it has a `from` key), which
    # evaluates annotations eagerly: an enum name must not be quoted there.
    hints = types.Recording.__annotations__
    assert hints["status"] == types.RecordingStatus | str
    assert hints["type"] == types.RecordingType | str
    assert "status" in types.Recording.__required_keys__
    assert "parent" in types.Recording.__optional_keys__


def test_campfire_line_original_status_and_type_are_open_enums():
    # The line a campfire reply quotes carries the recording's own status and
    # type (bc3 app/views/api/chats/lines/_original.json.jbuilder).
    hints = typing.get_type_hints(types.CampfireLineOriginal)
    assert hints["status"] == types.RecordingStatus | str
    assert hints["type"] == types.RecordingType | str


def test_generator_refuses_closed_or_colliding_enums():
    with pytest.raises(SystemExit, match="not marked x-basecamp-open-enum"):
        generate_types.open_enums({"E": {"type": "string", "enum": ["a"]}})
    with pytest.raises(SystemExit, match="same member: MESSAGE_BOARD"):
        generate_types.open_enums(
            {"E": {"type": "string", "enum": ["Message::Board", "MessageBoard"], "x-basecamp-open-enum": True}}
        )


def test_enum_request_params_are_str_not_dict():
    services = ROOT / "src" / "basecamp" / "generated" / "services"
    google = (services / "google_documents.py").read_text(encoding="utf-8")
    projects = (services / "projects.py").read_text(encoding="utf-8")
    people = (services / "people.py").read_text(encoding="utf-8")
    assert "document_type: str," in google and "document_type: dict" not in google
    assert "purpose: str | None" in projects and "purpose: dict" not in projects
    assert "admissions: str | None" in projects and "admissions: dict" not in projects
    assert "first_week_day: str | None" in people and "first_week_day: dict" not in people


PROJECT = {
    "id": 42,
    "name": "Typed",
    "status": "incinerated",
    "purpose": "guide",
    "start_date": "2024-02-29",
    "end_date": "2024-12-31",
    "created_at": "2022-10-28T08:23:58.169+05:30",
    "updated_at": "2022-11-22T17:56:27Z",
    "url": f"{BASE}/projects/42.json",
    "app_url": "https://3.basecamp.com/12345/projects/42",
}


class TestReads:
    @respx.mock
    def test_unknown_and_known_values_and_dates_read_as_sent(self):
        respx.get(f"{BASE}/projects/42.json").mock(return_value=httpx.Response(200, json=PROJECT))
        client, account = make_account()
        project = account.projects.get(project_id=42)
        client.close()

        assert project["status"] == "incinerated"
        assert type(project["status"]) is str
        assert project["purpose"] == types.ProjectPurpose.GUIDE
        # Re-encoding gives back exactly what the server sent, dates included.
        assert json.loads(json.dumps(project)) == PROJECT

    @respx.mock
    def test_unknown_recording_type_reads_as_sent(self):
        body = {
            "id": 7,
            "type": "Kanban::Future",
            "status": "copying",
            "parent": {"id": 8, "type": "Chat::Lines::Text"},
            "created_at": "2022-10-28T08:23:58.169Z",
        }
        respx.get(f"{BASE}/recordings/7.json").mock(return_value=httpx.Response(200, json=body))
        client, account = make_account()
        recording = account.recordings.get(recording_id=7)
        client.close()

        assert recording["type"] == "Kanban::Future"
        assert recording["status"] == types.RecordingStatus.COPYING
        assert recording["parent"]["type"] == types.RecordingType.CHAT_LINES_TEXT
        assert recording["created_at"] == "2022-10-28T08:23:58.169Z"

    @respx.mock
    def test_unknown_recurrence_frequency_reads_as_sent(self):
        body = {
            "id": 4101,
            "recurrence_schedule": {
                "frequency": "every_fortnight",
                "days": None,
                "hour": 9,
                "minute": 30,
                "week_instance": None,
                "week_interval": None,
                "month_interval": None,
                "start_date": "2026-01-05",
                "end_date": None,
                "duration": None,
            },
        }
        respx.get(f"{BASE}/schedule_entries/4101/occurrences/2026-01-05.json").mock(
            return_value=httpx.Response(200, json=body)
        )
        client, account = make_account()
        entry = account.schedules.get_entry_occurrence(entry_id=4101, date="2026-01-05")
        client.close()

        frequency = entry["recurrence_schedule"]["frequency"]
        assert frequency == "every_fortnight"
        assert frequency not in {value.value for value in types.RecurrenceFrequency}


class TestWrites:
    @respx.mock
    @pytest.mark.parametrize(
        ("purpose", "wire"),
        [(types.ProjectPurpose.COMPANY_HQ, "company_hq"), ("future_purpose", "future_purpose")],
    )
    def test_member_or_unknown_string_is_sent_as_the_raw_value(self, purpose, wire):
        route = respx.post(f"{BASE}/projects.json").mock(return_value=httpx.Response(201, json=PROJECT))
        client, account = make_account()
        account.projects.create(name="Typed", purpose=purpose, admissions=types.AdmissionsPolicy.TEAM)
        client.close()

        sent = json.loads(route.calls.last.request.content)
        assert sent["purpose"] == wire
        assert sent["admissions"] == "team"
