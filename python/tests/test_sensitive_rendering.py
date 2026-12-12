"""SPEC.md section 9 "Bearer Members Render Redacted".

Python's generated types are TypedDicts, so an operation answers a plain dict,
whose repr shows every value: a dict cannot redact one key without becoming
another type, which would break every caller that indexes, compares or
serializes the result. What the SDK itself renders is held here: no hook
argument and no console hook line carries a bearer value (a push token, a
stream ticket or its URL), on success or on failure.
"""

from __future__ import annotations

import httpx
import pytest
import respx

from basecamp import Client
from basecamp.errors import ValidationError
from basecamp.hooks import BasecampHooks, chain_hooks, console_hooks

BASE = "https://3.basecampapi.com/12345"
TOKEN = "apns-7f3a-secret-push-token"
TICKET = "tkt-7f3a-secret"
DEVICE = {
    "id": 1,
    "user_id": 2,
    "name": "phone",
    "token": TOKEN,
    "platform": "ios",
    "uuid": "u-1",
    "created_at": "2026-12-11T00:00:00Z",
    "updated_at": "2026-12-11T00:00:00Z",
}


class _Recorder(BasecampHooks):
    """Keeps the repr of every argument every hook receives."""

    def __init__(self):
        self.seen: list[str] = []

    def __getattribute__(self, name):
        if name.startswith("on_"):
            return lambda *args: self.seen.extend(f"{a!r} {a}" for a in args)
        return super().__getattribute__(name)


@respx.mock
def test_no_hook_renders_a_bearer_value(capsys):
    recorder = _Recorder()
    account = Client(access_token="test-token", hooks=chain_hooks(recorder, console_hooks())).for_account("12345")
    respx.post(f"{BASE}/internal/devices.json").mock(return_value=httpx.Response(200, json=DEVICE))
    respx.put(f"{BASE}/internal/devices/1.json").mock(
        return_value=httpx.Response(422, json={"error": "Validation failed", "device": {"token": TOKEN}})
    )
    respx.post(f"{BASE}/events/stream_ticket.json").mock(
        return_value=httpx.Response(
            200, json={"ticket": TICKET, "expires_in": 120, "url": f"wss://example.com/cable?ticket={TICKET}"}
        )
    )

    # Success: the token goes out in the request body and comes back in the response.
    account.internal.create_device(name="phone", token=TOKEN, platform="ios", uuid="u-1")
    # Failure: a 422 whose body carries the token.
    with pytest.raises(ValidationError):
        account.internal.update_device(device_id=1, token=TOKEN)
    # A stream ticket mint: the ticket and its URL come back in the response.
    account.event_feed.create_stream_ticket()

    assert recorder.seen, "the recorder saw no hook call"
    assert not [s for s in recorder.seen if TOKEN in s or TICKET in s]
    err = capsys.readouterr().err
    assert "[basecamp]" in err
    assert TOKEN not in err
    assert TICKET not in err


@respx.mock
def test_an_operation_answers_a_plain_dict():
    """The documented limit: the answer is the caller's dict, rendered as dicts render.

    If this ever answers a model class instead, give that class a redacting
    __repr__ as the other SDKs' models have, and drop this test.
    """
    respx.get(f"{BASE}/internal/devices/1.json").mock(return_value=httpx.Response(200, json=DEVICE))

    device = Client(access_token="test-token").for_account("12345").internal.get_device(device_id=1)

    assert type(device) is dict
    assert device["token"] == TOKEN
