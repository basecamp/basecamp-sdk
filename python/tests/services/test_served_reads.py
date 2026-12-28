"""Fields BC3 serves on chat lines, comments and Docs & Files items.

Reads return the decoded JSON, so each test also checks that the generated
TypedDict declares the members.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import NotRequired, get_origin, get_type_hints

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client
from basecamp.generated import types

BASE = "https://3.basecampapi.com/12345"
_FIXTURES = Path(__file__).resolve().parents[3] / "spec" / "fixtures"


def load_fixture(name: str):
    return json.loads((_FIXTURES / name).read_text(encoding="utf-8"))


def serve(path: str, body) -> None:
    respx.get(f"{BASE}{path}").mock(return_value=httpx.Response(200, json=body))


@pytest.fixture
def account():
    return Client(access_token="test-token").for_account("12345")


def check_boosts_and_replies(comments, title="Re: We won Leto!", kind="Comment") -> None:
    boosted, reply, orphan = comments
    assert len(boosted["boosts"]) == 2
    assert boosted["boosts"][0]["booster"]["name"] == "Victor Cooper"
    assert not {"original_id", "excerpt", "original"} & boosted.keys()

    assert reply["boosts"] == []
    assert (reply["original_id"], reply["excerpt"]) == (boosted["id"], "Super excited to get going!")
    original = reply["original"]
    assert original["status"] == "active"
    for key in ("id", "created_at", "url", "app_url", "content"):
        assert original[key] == boosted[key]
    assert original["creator"]["name"] == boosted["creator"]["name"]
    assert (original.get("title"), original.get("type")) == (title, kind)
    assert len(original["content_attachments"]) == 1

    assert (orphan["original_id"], orphan["excerpt"]) == (1069479370, "Great job")
    assert "original" not in orphan


@respx.mock
def test_comments_list_carries_boosts_and_replies(account):
    serve("/recordings/1/comments.json", load_fixture("comments/replies_list.json"))
    check_boosts_and_replies(account.comments.list(recording_id=1))


@respx.mock
def test_an_original_without_title_and_type(account):
    # Both are optional, and BC3 sent neither before #15104.
    body = load_fixture("comments/replies_list.json")
    del body[1]["original"]["title"], body[1]["original"]["type"]
    serve("/recordings/1/comments.json", body)
    check_boosts_and_replies(account.comments.list(recording_id=1), title=None, kind=None)


@pytest.mark.asyncio
@respx.mock
async def test_comments_list_carries_boosts_and_replies_async():
    serve("/recordings/1/comments.json", load_fixture("comments/replies_list.json"))
    account = AsyncClient(access_token="test-token").for_account("12345")
    check_boosts_and_replies(await account.comments.list(recording_id=1))


@respx.mock
def test_a_comment_without_boosts_or_an_original(account):
    serve("/comments/1.json", load_fixture("comments/get.json"))
    assert not {"boosts", "original_id", "excerpt", "original"} & account.comments.get(comment_id=1).keys()


@respx.mock
def test_chat_lines_carry_uuid_and_file_fields(account):
    serve("/chats/1/lines.json", load_fixture("campfires/gallery_lines.json"))
    gallery, text, reply = account.campfires.list_lines(campfire_id=1)

    assert [gallery["uuid"], text["uuid"], reply["uuid"]] == ["gallery-4f1c", None, "reply-9b2e"]
    assert gallery["title"] == "Leto hinges"
    keys = ("byte_size", "width", "height", "key", "previewable", "processing_preview")
    assert [tuple(file.get(key) for key in keys) for file in gallery["attachments"]] == [
        (204800, 1024, 768, "sample-key-hinge", True, None),
        (5242880, None, None, "sample-key-demo", True, True),
        (512, None, None, "sample-key-parts", False, None),
    ]
    assert gallery["attachments"][0]["preview_url"].endswith("/sample-key-hinge/previews/full")
    assert gallery["attachments"][0]["thumbnail_url"].endswith("/sample-key-hinge/previews/card")
    assert reply["original"]["attachments"][0]["key"] == "sample-key-hinge"


@respx.mock
def test_a_chat_line_without_uuid_or_file_fields(account):
    serve("/chats/1/lines/2.json", load_fixture("campfires/upload_line_get.json"))
    line = account.campfires.get_line(campfire_id=1, line_id=2)
    assert "uuid" not in line
    assert not {"width", "height", "key", "previewable", "preview_url"} & line["attachments"][0].keys()


@pytest.mark.parametrize(
    ("service", "method", "id_name", "color"),
    [
        ("vaults", "get", "vault_id", "blue"),
        ("documents", "get", "document_id", "green"),
        ("uploads", "get", "upload_id", "orange"),
        ("cloud_files", "get_cloud_file", "cloud_file_id", "aqua"),
        ("google_documents", "get_google_document", "google_document_id", "purple"),
    ],
)
@respx.mock
def test_docs_and_files_items_carry_color(account, service, method, id_name, color):
    fixture = load_fixture(f"{service}/get.json")
    without = {key: value for key, value in fixture.items() if key != "color"}
    for body, expected in ((fixture, color), ({**fixture, "color": None}, None), (without, None)):
        serve(f"/{service}/1.json", body)
        assert getattr(getattr(account, service), method)(**{id_name: 1}).get("color") == expected


@respx.mock
def test_everything_files_carry_color(account):
    serve("/files.json", load_fixture("everything/files.json"))
    files = account.everything.get_everything_files()
    assert [file.get("color") for file in files] == ["orange", None, None]


@respx.mock
def test_an_attached_file_carries_its_previews(account):
    serve("/files.json", load_fixture("everything/files.json"))
    upload, _document, attached = account.everything.get_everything_files()
    assert not {"previewable", "preview_url", "thumbnail_url"} & upload.keys()
    assert attached["previewable"] is True
    assert attached["preview_url"] == "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/full"
    assert attached["thumbnail_url"] == "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/card"


@respx.mock
def test_a_file_in_a_todos_notes_carries_its_caption(account):
    serve("/todos/1.json", load_fixture("todos/get.json"))
    files = account.todos.get(todo_id=1)["description_attachments"]
    assert [file["caption"] for file in files] == ["The locator board, front side", None]


@respx.mock
def test_chat_lines_carry_sound_picture_and_language(account):
    serve("/chats/1/lines.json", load_fixture("campfires/play_and_code_lines.json"))
    play, code = account.campfires.list_lines(campfire_id=1)
    assert play["sound_url"] == "https://3.basecamp.com/sounds/nyan.mp3"
    assert play["image_url"] == "https://3.basecamp.com/images/nyan.gif"
    assert not {"content", "language"} & play.keys()
    assert (play["original"]["language"], code["language"]) == ("ruby", "ruby")
    assert code["original"]["sound_url"] == "https://3.basecamp.com/sounds/trombone.mp3"
    assert code["original"]["image_url"] == "https://3.basecamp.com/images/trombone.gif"


@respx.mock
def test_a_personal_agent_carries_its_boss(account):
    serve("/people/1.json", load_fixture("people/get-personal-agent.json"))
    assert account.people.get(person_id=1)["boss"] == {"id": 1049715915, "name": "Victor Cooper"}


@respx.mock
def test_a_message_found_by_search_carries_its_category(account):
    serve("/search.json", load_fixture("search/results.json"))
    message, todo = list(account.search.search(q="leto"))[:2]
    assert (message["category"]["name"], message["category"]["icon"]) == ("Announcement", "📢")
    assert "category" not in todo


@respx.mock
def test_a_card_table_carries_its_stream_name(account):
    fixture = load_fixture("cards/card_table.json")
    serve("/card_tables/1.json", fixture)
    assert account.card_tables.get(card_table_id=1)["signed_stream_name"] == fixture["signed_stream_name"]


def optional_keys(shape) -> set[str]:
    hints = get_type_hints(shape, include_extras=True)
    return {key for key, hint in hints.items() if get_origin(hint) is NotRequired}


def test_generated_types_declare_the_fields():
    comment = get_type_hints(types.Comment)
    assert comment["boosts"] == list[types.Boost]
    assert comment["original"] is types.CommentOriginal
    assert (comment["original_id"], comment["excerpt"]) == (int, str)
    assert {"boosts", "original_id", "excerpt", "original"} <= optional_keys(types.Comment)

    assert optional_keys(types.CommentOriginal) == {"title", "type"}
    assert (
        get_type_hints(types.CommentOriginal).keys() == load_fixture("comments/replies_list.json")[1]["original"].keys()
    )
    assert get_type_hints(types.CommentOriginal)["status"] == types.RecordingStatus | str

    assert get_type_hints(types.CampfireLine)["uuid"] == str | None
    assert {
        "width",
        "height",
        "key",
        "previewable",
        "preview_url",
        "thumbnail_url",
        "processing_preview",
    } <= optional_keys(types.CampfireLineAttachment)

    for shape in (
        types.Vault,
        types.Document,
        types.Upload,
        types.CloudFile,
        types.GoogleDocument,
        types.EverythingFile,
    ):
        assert get_type_hints(shape)["color"] == str | None
        assert "color" in optional_keys(shape)

    for shape in (types.CampfireLine, types.CampfireLineOriginal):
        assert {"language", "sound_url", "image_url"} <= optional_keys(shape)
    assert get_type_hints(types.Person)["boss"] is types.PersonBoss
    assert get_type_hints(types.SearchResult)["category"] is types.RecordingCategory
    assert "signed_stream_name" in optional_keys(types.CardTable)
