"""Tests for the to-do set read: the list previews, hill chart URL and the
app_todoslists_url key BC3 actually sends."""

from __future__ import annotations

import json
from pathlib import Path

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client
from basecamp.errors import NotFoundError

BASE = "https://3.basecampapi.com/12345"

_FIXTURES = Path(__file__).resolve().parents[3] / "spec" / "fixtures"


def _todoset() -> dict:
    return json.loads((_FIXTURES / "todosets" / "get.json").read_text(encoding="utf-8"))


@respx.mock
def test_get_reads_previews_hill_chart_and_app_todoslists_url():
    respx.get(f"{BASE}/todosets/1069479338.json").mock(return_value=httpx.Response(200, json=_todoset()))

    result = Client(access_token="test-token").for_account("12345").todosets.get(todoset_id=1069479338)

    assert [preview["id"] for preview in result["todolists"]] == [1069479519, 1069479530]
    assert result["todolists"][0]["description"] == "<div>Parts and wiring for the locator.</div>"
    assert result["todolists"][1]["description"] is None
    assert result["hill_chart_url"].endswith("/todosets/1069479338/hill.json")
    assert result["app_todoslists_url"].endswith("/todosets/1069479338/todolists")
    assert "app_todolists_url" not in result


@respx.mock
def test_get_not_found():
    respx.get(f"{BASE}/todosets/999.json").mock(return_value=httpx.Response(404, json={"error": "Not found"}))

    with pytest.raises(NotFoundError):
        Client(access_token="test-token").for_account("12345").todosets.get(todoset_id=999)


@pytest.mark.asyncio
@respx.mock
async def test_async_get_reads_previews():
    respx.get(f"{BASE}/todosets/1069479338.json").mock(return_value=httpx.Response(200, json=_todoset()))

    result = await AsyncClient(access_token="test-token").for_account("12345").todosets.get(todoset_id=1069479338)

    assert result["todolists"][0]["completed_ratio"] == "0/3"
