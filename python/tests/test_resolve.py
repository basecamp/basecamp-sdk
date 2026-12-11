"""URL resolution (SPEC.md section 25): the shared conformance vectors and the Python surface."""

from __future__ import annotations

import ast
import dataclasses
import json
from pathlib import Path

import pytest

import basecamp
from basecamp import (
    AsyncClient,
    Client,
    Config,
    ResolvedForeign,
    ResolvedInvalid,
    ResolvedOtherAccount,
    ResolvedResource,
    ResolvedUnrecognized,
    ResourceKind,
    ResourceRef,
    UsageError,
)
from basecamp.generated.resource_routes import RESOURCE_ROUTES

ROOT = Path(__file__).resolve().parents[2]
VECTORS = json.loads((ROOT / "conformance" / "vectors" / "url-resolution.json").read_text())
TABLE = json.loads((ROOT / "spec" / "resource-routes.json").read_text())
SERVICES = Path(basecamp.__file__).parent / "generated" / "services"


def _account(cls=Client, **config):
    client = cls(config=Config(base_url=VECTORS["config"]["base_url"], **config), access_token="test")
    return client.for_account(VECTORS["config"]["account_id"])


def _check(got, expect):
    if "error" in expect:
        pytest.fail(f"want a usage error, got {got!r}")
    assert got.outcome == expect["outcome"], repr(got)
    if expect["outcome"] in ("foreign", "invalid"):
        assert not dataclasses.fields(got)
        assert got.account_id is None
        return
    assert got.account_id == expect.get("account_id"), repr(got)
    if expect["outcome"] != "resource":
        assert not isinstance(got, ResolvedResource)
        return
    assert isinstance(got, ResolvedResource)
    ref = got.resource
    assert isinstance(ref, ResourceRef)
    assert ref.kind == ResourceKind(expect["kind"])
    assert ref.kind.value == expect["kind"]
    assert ref.operation == expect["operation"]
    assert ref.bucket_id == expect.get("bucket_id")
    assert ref.anchor == expect.get("anchor")
    assert ref.has_unapplied_query is expect.get("has_unapplied_query", False)
    want = [(p["name"], p["value"]) for p in expect["params"]]
    assert list(ref.params.items()) == want
    for _, value in ref.params.items():
        assert type(value) in (int, str)


BASE_URL_VECTORS = json.loads((ROOT / "conformance" / "vectors" / "url-resolution-base-urls.json").read_text())


def test_base_url_vectors_are_here():
    assert BASE_URL_VECTORS["cases"]


@pytest.mark.parametrize("case", BASE_URL_VECTORS["cases"], ids=[c["name"] for c in BASE_URL_VECTORS["cases"]])
def test_base_url_conformance(case):
    # A client that refuses the base URL passes a case expecting foreign (such
    # a base URL contributes no origin, SPEC.md section 25) or marked
    # client_may_refuse.
    try:
        account = Client(config=Config(base_url=case["base_url"]), access_token="test").for_account("1234567")
    except (basecamp.BasecampError, ValueError):
        assert case.get("client_may_refuse") or case["expect"]["outcome"] == "foreign"
        return
    assert account.resolve_url(case["url"]).outcome == case["expect"]["outcome"]


@pytest.mark.parametrize("case", VECTORS["cases"], ids=[c["name"] for c in VECTORS["cases"]])
def test_conformance(case):
    account = _account()
    expect = case["expect"]
    if "error" in expect:
        with pytest.raises(UsageError) as info:
            account.resolve_url(case["url"], origins=case.get("origins"))
        assert info.value.code == expect["error"]
        return
    _check(account.resolve_url(case["url"], origins=case.get("origins")), expect)


@pytest.mark.parametrize("case", VECTORS["cases"], ids=[c["name"] for c in VECTORS["cases"]])
def test_conformance_async_client(case):
    account = _account(AsyncClient)
    expect = case["expect"]
    if "error" in expect:
        with pytest.raises(UsageError):
            account.resolve_url(case["url"], origins=case.get("origins"))
        return
    _check(account.resolve_url(case["url"], origins=case.get("origins")), expect)


def test_vectors_are_all_here():
    assert len(VECTORS["cases"]) == 460


def test_emitted_table_matches_the_spec_table():
    emitted = [
        {
            "kind": kind.value,
            "operation": operation,
            "labels": [{"name": n, "type": "date" if d else "integer"} for n, _, d in labels],
            "paths": list(paths),
            "query_filters": query_filters,
        }
        for kind, operation, labels, paths, query_filters in RESOURCE_ROUTES
    ]
    assert emitted == TABLE["kinds"]
    assert [k.value for k in ResourceKind] == [k["kind"] for k in TABLE["kinds"]]


def _generated_methods():
    """Each generated sync method's required keyword parameters, by the operation id it sends."""
    methods = {}
    for path in SERVICES.glob("*.py"):
        if path.name.startswith("_"):
            continue
        tree = ast.parse(path.read_text())
        for cls in tree.body:
            if not isinstance(cls, ast.ClassDef) or cls.name.startswith("Async"):
                continue
            for fn in cls.body:
                # A link sibling (SPEC section 24) sends the same operation from a
                # link, not from ids.
                if not isinstance(fn, ast.FunctionDef) or fn.name.endswith("_by_link"):
                    continue
                for node in ast.walk(fn):
                    if (
                        isinstance(node, ast.keyword)
                        and node.arg == "operation"
                        and isinstance(node.value, ast.Constant)
                    ):
                        methods[node.value.value] = [
                            a.arg
                            for a, default in zip(fn.args.kwonlyargs, fn.args.kw_defaults, strict=True)
                            if default is None
                        ]
    return methods


def test_kwargs_name_the_generated_methods_parameters():
    methods = _generated_methods()
    for kind, operation, labels, _, _ in RESOURCE_ROUTES:
        assert operation in methods, f"{kind}: no generated method sends {operation}"
        assert [keyword for _, keyword, _ in labels] == methods[operation], kind


def test_kwargs_call_the_generated_read():
    got = _account().resolve_url("https://3.basecamp.com/1234567/buckets/2000001/todos/2000002")
    assert isinstance(got, ResolvedResource)
    assert got.resource.kwargs == {"todo_id": 2000002}
    occurrence = _account().resolve_url(
        "https://3.basecamp.com/1234567/buckets/1/schedule_entries/2/occurrences/20241231"
    )
    assert isinstance(occurrence, ResolvedResource)
    assert occurrence.resource.kwargs == {"entry_id": 2, "date": "2024-12-31"}


def test_results_are_frozen_and_hashable():
    got = _account().resolve_url("https://3.basecamp.com/1234567/buckets/2000001/chats/3@4#__recording_5")
    assert isinstance(got, ResolvedResource)
    assert got.resource.kind is ResourceKind.CAMPFIRE_LINE
    assert got.resource.anchor == 5
    with pytest.raises(dataclasses.FrozenInstanceError):
        got.resource.operation = "GetTodo"  # type: ignore[misc]
    with pytest.raises(dataclasses.FrozenInstanceError):
        got.account_id = "7654321"  # type: ignore[misc]
    with pytest.raises(TypeError):
        got.resource.params["lineId"] = 1  # type: ignore[index]
    assert hash(got) == hash(
        _account().resolve_url("https://3.basecamp.com/1234567/buckets/2000001/chats/3@4#__recording_5")
    )
    assert {ResolvedForeign(), ResolvedForeign()} == {ResolvedForeign()}


def test_outcomes_match():
    account = _account()
    assert isinstance(account.resolve_url("https://3.basecamp.com/7654321/todos/1"), ResolvedOtherAccount)
    assert isinstance(account.resolve_url("https://3.basecamp.com/1234567/my/settings"), ResolvedUnrecognized)
    assert isinstance(account.resolve_url("https://example.com/1234567/todos/1"), ResolvedForeign)
    assert isinstance(account.resolve_url("not a url"), ResolvedInvalid)
    assert isinstance(account.resolve_url(None), ResolvedInvalid)  # type: ignore[arg-type]


def test_development_host_origin():
    client = Client(
        config=Config(base_url="http://bc3.example.test:3001", development_http_hosts=["bc3.example.test"]),
        access_token="test",
    )
    account = client.for_account("1234567")
    got = account.resolve_url(
        "http://bc3.example.test:3000/1234567/buckets/2000001/todos/2000002", origins=["http://bc3.example.test:3000"]
    )
    assert isinstance(got, ResolvedResource)
    assert got.resource.params == {"todoId": 2000002}
    with pytest.raises(UsageError):
        account.resolve_url("x", origins=["http://other.example.test"])


@pytest.mark.parametrize(
    "origins",
    [
        "https://app.bc4-staging.com",  # a bare string, not a collection
        ["https://app.bc4-staging.com/path"],
        ["https://user@app.bc4-staging.com"],
        ["ftp://app.bc4-staging.com"],
        [42],
    ],
)
def test_malformed_origins_raise(origins):
    with pytest.raises(UsageError):
        _account().resolve_url("https://3.basecamp.com/1234567/todos/1", origins=origins)


def test_caller_origin_is_accepted():
    got = _account().resolve_url(
        "https://app.bc4-staging.com/1234567/todos/1", origins=["https://APP.bc4-staging.com/"]
    )
    assert isinstance(got, ResolvedResource)


def test_non_decimal_configured_account_equals_no_slug():
    from basecamp.resolve import resolve_url

    got = resolve_url("https://3.basecamp.com/1234567/todos/1", base_url="https://3.basecampapi.com", account_id="abc")
    assert got == ResolvedOtherAccount(account_id="1234567")


def test_refs_differing_only_by_id_hash_apart():
    account = _account()
    a = account.resolve_url("https://3.basecamp.com/1234567/buckets/1/todos/2")
    b = account.resolve_url("https://3.basecamp.com/1234567/buckets/1/todos/3")
    assert hash(a.resource) != hash(b.resource)
    assert hash(a) == hash(account.resolve_url("https://3.basecamp.com/1234567/buckets/1/todos/2"))
    assert len({a, b, account.resolve_url("https://3.basecamp.com/1234567/buckets/1/todos/2")}) == 2


def test_non_iterable_origins_are_a_usage_error():
    with pytest.raises(UsageError):
        _account().resolve_url("https://3.basecamp.com/1234567/todos/1", origins=42)
