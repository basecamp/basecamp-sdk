#!/usr/bin/env python3
"""Wire-replay runner for the Python SDK.

Reads wire snapshots written by the TS canonical canary runner, decodes each
page through the Python SDK's parse + normalize pipeline, walks the raw JSON
for required-field and extras detection, and persists per-test decode-result
snapshots at ``<WIRE_REPLAY_DIR>/<BACKEND>/decode/python/<safe>.json``.

Mode-gate: this script is invoked only when ``WIRE_REPLAY_DIR`` is set
(see Makefile target ``conformance-python-replay``). The existing mock
runner (``runner.py``) handles the unset case.

Decode boundary
---------------
The Python SDK does not use typed dataclasses for response bodies — every
generated service method returns ``dict[str, Any]`` or a ``ListResult`` of
dicts. The only post-parse transformation the SDK applies is
``_normalize_person_ids`` (see ``basecamp.generated.services._base``),
which coerces system-actor Person ids ("basecamp", "campfire") to numeric
form. Calling that function directly on a parsed body is therefore the
faithful Python "decode" — it exercises the same code path the SDK runs
on every live response, so a regression in normalize (e.g. a new
personable shape) surfaces here as a decode_error rather than silently
passing.
"""

from __future__ import annotations

import json
import os
import re
import sys
from pathlib import Path
from typing import Any, Callable

# Driver import; the only SDK piece we exercise is the post-parse normalize
# function — see module docstring for why this is the right boundary.
from basecamp.generated.services._base import _normalize_person_ids

from schema_walker import SchemaWalker

SCHEMA_VERSION = 1


def _decode(body_text: str) -> None:
    """Parse a single page body and run the SDK's normalize pass.

    Raises on JSON parse failure; raises if normalize raises (it currently
    only mutates dict/list, but a future regression could throw).
    """
    parsed = json.loads(body_text)
    _normalize_person_ids(parsed)


# Map operation_id -> decoder. Same boundary for every op (see module
# docstring) — the SDK has no per-op typed deserializer to invoke. Keeping
# the dict explicit (rather than a default fallback) makes the
# coverage_gate diagnostic accurate: a typo or missing op surfaces
# loudly instead of being absorbed by a default decoder.
#
# Must cover every live operation in conformance/tests/live-my-surface.json.
# coverage_gate() enforces that at replay time, but replay only runs during a
# live canary — which skips whenever the canary secrets are unset, so this map
# silently lost twenty operations for the length of #553. The static guard
# scripts/check-replay-decoder-parity now compares it against the fixture on
# every `make check` and CI run.
DECODERS: dict[str, Callable[[str], None]] = {
    "ListProjects": _decode,
    "ListRecentProjects": _decode,
    "GetProject": _decode,
    "GetMyAssignments": _decode,
    "GetMyCompletedAssignments": _decode,
    "GetMyDueAssignments": _decode,
    "GetMyNotifications": _decode,
    "GetMyProfile": _decode,
    "GetTodoset": _decode,
    "ListTodolists": _decode,
    "ListTodos": _decode,
    "GetCalendar": _decode,
    "GetProgressReport": _decode,
    "GetBubbleUps": _decode,
    "ListRecordings": _decode,
    "Search": _decode,
    # The sixteen Everything aggregates.
    "GetEverythingMessages": _decode,
    "GetEverythingComments": _decode,
    "GetEverythingCheckins": _decode,
    "GetEverythingFiles": _decode,
    "GetEverythingForwards": _decode,
    "GetEverythingOpenTodos": _decode,
    "GetEverythingCompletedTodos": _decode,
    "GetEverythingOverdueTodos": _decode,
    "GetEverythingUnassignedTodos": _decode,
    "GetEverythingNoDueDateTodos": _decode,
    "GetEverythingOpenCards": _decode,
    "GetEverythingCompletedCards": _decode,
    "GetEverythingOverdueCards": _decode,
    "GetEverythingUnassignedCards": _decode,
    "GetEverythingNoDueDateCards": _decode,
    "GetEverythingNotNowCards": _decode,
}


def _safe_name(name: str) -> str:
    return re.sub(r"[^a-z0-9_-]+", "_", name, flags=re.IGNORECASE)


def _resolve_body_text(page: dict) -> str:
    """Return the bytes the decoder should see for a wire-snapshot page.

    Empty-but-present ``bodyText`` (HTTP 204 or an actually-empty 200 body)
    must flow through as ``""`` so the decoder errors — not be silently
    replaced with a re-serialized ``body`` field, which would mask a real
    decode failure.
    """
    raw = page.get("bodyText")
    return raw if raw is not None else json.dumps(page["body"])


def _envelope_problem(snap: dict, filename: str) -> str | None:
    """Why a snapshot can't be decoded as captured, or None.

    Skip markers (written by the TS runner when a live test skips before wire
    capture) legitimately carry zero pages, but ONLY zero pages, as an actual
    (or absent) array; a wrong-typed `pages` means contract drift. Anything
    else needs a non-empty `pages` array and a matching `pages_count`,
    mirroring the Go runner's read-time checks, so _decode_snapshot never
    meets a missing `pages` key.
    """
    pages = snap.get("pages")
    if snap.get("skipped") is True:
        pages_ok = pages is None or (isinstance(pages, list) and not pages)
        if not pages_ok or snap.get("pages_count") != 0:
            return f"Snapshot {filename} is marked skipped but carries pages; a skip marker must be empty."
        return None
    if not isinstance(pages, list) or not pages:
        return f"Snapshot {filename} has no pages; expected at least one wire response."
    if snap.get("pages_count") != len(pages):
        return (
            f"Snapshot {filename} pages_count ({snap.get('pages_count')!r}) "
            f"does not match len(pages) ({len(pages)})."
        )
    return None


class ReplayRunner:
    def __init__(self, replay_dir: Path, backend: str, fixture_path: Path, openapi_path: Path) -> None:
        self._replay_dir = replay_dir
        self._backend = backend
        self._walker = SchemaWalker(openapi_path)
        # Fixture and snapshot reads are pinned to UTF-8 regardless of process
        # locale (LC_ALL=C would otherwise read as US-ASCII whenever UTF-8 mode
        # is off).
        self._fixture: list[dict] = [
            t for t in json.loads(fixture_path.read_text(encoding="utf-8"))
            if t.get("mode") == "live"
        ]

    def coverage_gate(self) -> list[str]:
        msgs: list[str] = []
        fixture_ops = sorted({t["operation"] for t in self._fixture})

        # 1. Decoder coverage — every fixture operation must dispatch.
        missing = [op for op in fixture_ops if op not in DECODERS]
        if missing:
            msgs.append(
                f"Python replay runner missing decoders for: {', '.join(missing)}. "
                "Add to DECODERS in replay_runner.py."
            )

        # 2. Snapshot completeness is not a gate: a missing snapshot fails its
        #    own test in run(), and the rest still replay (_missing_snapshot).
        wire_dir = self._replay_dir / self._backend / "wire"

        # 3. Snapshot recognition — every captured snapshot's operation
        #    must be in the shared fixture (catches TS-side dispatch drift).
        if wire_dir.exists():
            for f in sorted(wire_dir.glob("*.json")):
                try:
                    snap = json.loads(f.read_text(encoding="utf-8"))
                except OSError as e:
                    msgs.append(f"Snapshot {f.name} could not be read: {type(e).__name__}: {e}.")
                    continue
                except UnicodeDecodeError as e:
                    # Path.read_text() follows the process locale unless an
                    # encoding is given, which is why the call above pins one;
                    # bytes that are not UTF-8 then raise UnicodeDecodeError (a
                    # ValueError, NOT an OSError), so it must be caught
                    # separately.
                    msgs.append(f"Snapshot {f.name} is not valid UTF-8: {e}.")
                    continue
                except json.JSONDecodeError as e:
                    msgs.append(f"Snapshot {f.name} is not valid JSON: {e}.")
                    continue
                op = snap.get("operation")
                if op is None:
                    msgs.append(
                        f"Snapshot {f.name} is missing the top-level 'operation' field. "
                        "Re-run the TS live canary; pre-PR3 snapshots are no longer supported."
                    )
                    continue
                if op not in fixture_ops:
                    msgs.append(
                        f"Unknown operation {op!r} in snapshot {f.name}; "
                        "TS dispatch table appears to have drifted from live-my-surface.json."
                    )
                # A snapshot's envelope (pages, pages_count, the skip marker's
                # shape) is checked per test in run(), by _envelope_problem: a
                # capture that failed before any response persists pages: [],
                # and that fails its own test rather than refusing every other
                # snapshot's replay.
        return msgs

    def run(self) -> int:
        msgs = self.coverage_gate()
        if msgs:
            for m in msgs:
                print(m, file=sys.stderr)
            return 1

        out_dir = self._replay_dir / self._backend / "decode" / "python"
        out_dir.mkdir(parents=True, exist_ok=True)

        failures = 0
        for t in self._fixture:
            # A capture that never wrote this test's snapshot (a live test
            # that timed out, say) fails this test only. Refusing the whole
            # replay over it would hide every other snapshot's decode result.
            missing = self._missing_snapshot(t)
            if missing:
                print(missing, file=sys.stderr)
                failures += 1
                continue
            snapshot = self._read_snapshot(t["name"])
            problem = _envelope_problem(snapshot, f"{_safe_name(t['name'])}.json")
            if problem:
                print(problem, file=sys.stderr)
                failures += 1
                continue
            if snapshot.get("skipped") is True:
                # Nothing to decode; record the skip explicitly so downstream
                # consumers see a marker rather than a missing decode result.
                result = {
                    "schema_version": SCHEMA_VERSION,
                    "operation": snapshot["operation"],
                    "pages": [],
                    "skipped": True,
                    "skip_reason": snapshot.get("skip_reason", ""),
                }
                print(f"skip {snapshot['operation']}: {result['skip_reason']}")
            else:
                result = self._decode_snapshot(snapshot)
            # Same ensure_ascii=True dependency as the execution manifest in
            # runner.py — see the comment there before changing this call.
            (out_dir / f"{_safe_name(t['name'])}.json").write_text(
                json.dumps(result, indent=2)
            )
            if any(not p["decoded"] or p["missing_required"] for p in result["pages"]):
                failures += 1

        return 0 if failures == 0 else 1

    def _missing_snapshot(self, t: dict) -> str | None:
        """Name a live test whose wire snapshot the capture never wrote.

        A deliberately skipped test still leaves a skip marker, so a missing
        file always means the capture didn't finish that test.
        """
        f = self._replay_dir / self._backend / "wire" / f"{_safe_name(t['name'])}.json"
        if f.exists():
            return None
        return (
            f"Snapshot missing for operation {t['operation']} "
            f"(test {t['name']!r}); expected at {f}. "
            "Re-run TS live capture or check skip status."
        )

    def _read_snapshot(self, test_name: str) -> dict:
        path = self._replay_dir / self._backend / "wire" / f"{_safe_name(test_name)}.json"
        return json.loads(path.read_text(encoding="utf-8"))

    def _decode_snapshot(self, snapshot: dict) -> dict:
        operation = snapshot["operation"]
        decoder = DECODERS[operation]
        schema = self._walker.find_response_schema(operation)

        pages = []
        for page in snapshot["pages"]:
            body_text: str = _resolve_body_text(page)
            decoded = False
            decode_error: str | None = None
            missing_required: list[str] = []
            extras_seen: list[str] = []

            try:
                decoder(body_text)
                decoded = True
            except Exception as e:
                decode_error = f"{type(e).__name__}: {e}"

            if schema is not None:
                # Re-parse for the walker if body came across as a string
                # (non-JSON page body). On parse failure, leave body None
                # and skip the walker — the decode_error above already
                # records the failure.
                body: Any = page.get("body")
                if isinstance(body, str):
                    try:
                        body = json.loads(body_text)
                    except Exception:
                        body = None
                if body is not None:
                    missing_required = self._walker.missing_required(body, schema)
                    extras_seen = self._walker.extras_seen(body, schema)

            pages.append({
                "decoded": decoded,
                "decode_error": decode_error,
                "missing_required": missing_required,
                "extras_seen": extras_seen,
            })

        return {
            "schema_version": SCHEMA_VERSION,
            "operation": operation,
            "pages": pages,
        }


if __name__ == "__main__":
    replay_dir = os.environ.get("WIRE_REPLAY_DIR")
    backend = os.environ.get("BASECAMP_BACKEND")
    if not replay_dir:
        sys.exit("WIRE_REPLAY_DIR is required")
    if not backend:
        sys.exit("BASECAMP_BACKEND is required")

    fixture_path = Path(__file__).parent.parent.parent / "tests" / "live-my-surface.json"
    openapi_path = Path(__file__).parent.parent.parent.parent / "openapi.json"
    runner = ReplayRunner(Path(replay_dir), backend, fixture_path, openapi_path)
    sys.exit(runner.run())
