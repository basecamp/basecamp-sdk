"""Tests for card table decode, including the wormholes[] array (sync + async)."""

from __future__ import annotations

import json
from pathlib import Path

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client
from basecamp.generated.types import CardColumn

CARD_TABLE_URL = "https://3.basecampapi.com/12345/card_tables/1069479345.json"


def _card_table() -> dict:
    return {
        "id": 1069479345,
        "status": "active",
        "title": "Development Board",
        "type": "Kanban::Board",
        "lists": [{"id": 100, "title": "To Do"}],
        "wormholes": [
            {
                "id": 1069479400,
                "title": "Design → Marketing backlog",
                "linked": True,
                "color": "#f5d76e",
                "destination_url": "https://3.basecampapi.com/12345/buckets/2085958500/card_tables/columns/1069479500.json",
            },
            {
                "id": 1069479401,
                "title": "Broken teleport",
                "linked": False,
                "color": None,
                "destination_url": None,
            },
        ],
    }


class TestSyncCardTables:
    @respx.mock
    def test_get_decodes_linked_and_unlinked_wormholes(self):
        respx.get(CARD_TABLE_URL).mock(return_value=httpx.Response(200, json=_card_table()))

        c = Client(access_token="test-token")
        table = c.for_account("12345").card_tables.get(card_table_id=1069479345)
        c.close()

        assert len(table["wormholes"]) == 2
        assert table["wormholes"][0]["linked"] is True
        assert table["wormholes"][0]["destination_url"] is not None
        assert table["wormholes"][1]["linked"] is False
        assert table["wormholes"][1]["destination_url"] is None


class TestAsyncCardTables:
    @pytest.mark.asyncio
    @respx.mock
    async def test_get_decodes_linked_and_unlinked_wormholes(self):
        respx.get(CARD_TABLE_URL).mock(return_value=httpx.Response(200, json=_card_table()))

        c = AsyncClient(access_token="test-token")
        table = await c.for_account("12345").card_tables.get(card_table_id=1069479345)
        await c.close()

        assert len(table["wormholes"]) == 2
        assert table["wormholes"][0]["linked"] is True
        assert table["wormholes"][0]["destination_url"] is not None
        assert table["wormholes"][1]["linked"] is False
        assert table["wormholes"][1]["destination_url"] is None


@respx.mock
def test_a_column_carries_comment_count():
    fixture = Path(__file__).resolve().parents[3] / "spec" / "fixtures" / "cards" / "column.json"
    respx.get("https://3.basecampapi.com/12345/card_tables/columns/42.json").mock(
        return_value=httpx.Response(200, json=json.loads(fixture.read_text(encoding="utf-8")))
    )

    column = Client(access_token="test-token").for_account("12345").card_columns.get(column_id=42)

    assert column["comment_count"] == 3
    assert "comment_count" in CardColumn.__annotations__
