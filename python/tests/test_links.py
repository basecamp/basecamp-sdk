"""SPEC section 24: link values and the shared link validator."""

from __future__ import annotations

import json
import textwrap
from pathlib import Path

import pytest

import basecamp
from basecamp._links import app_origin, path_matches_suffix, validate_link
from basecamp.errors import UsageError

API = "https://3.basecampapi.com"
BOOKMARK = "my/bookmarks/*"


def _valid(link: object, *, suffix: str = BOOKMARK, base: str = API, account: str = "999") -> str:
    return validate_link(link, kind="Bookmark", path_suffix=suffix, base_url=base, account_id=account)


def _refused(link: object, **kw) -> UsageError:
    with pytest.raises(UsageError) as info:
        _valid(link, **kw)
    assert info.value.code == "usage"
    return info.value


class TestValidateLink:
    def test_a_link_on_the_api_origin_is_returned_as_given(self):
        link = f"{API}/999/my/bookmarks/BAh7--abc.json"
        assert _valid(link) == link

    @pytest.mark.parametrize(
        "link",
        [
            "/999/my/bookmarks/x.json",
            "999/my/bookmarks/x",
            "//3.basecampapi.com/999/my/bookmarks/x",
            "https:///999/my/bookmarks/x",
        ],
    )
    def test_a_relative_or_hostless_link_is_refused(self, link):
        _refused(link)

    @pytest.mark.parametrize("link", [None, "", 42, b"https://3.basecampapi.com/999/my/bookmarks/x"])
    def test_a_non_string_or_empty_link_is_refused(self, link):
        _refused(link)

    def test_an_unparseable_link_is_refused(self):
        _refused("https://[::1/999/my/bookmarks/x")

    @pytest.mark.parametrize(
        "link",
        [
            "https://evil.example.com/999/my/bookmarks/x.json",
            "https://3.basecampapi.com.evil.com/999/my/bookmarks/x.json",
            "https://3.basecampapi.com:8443/999/my/bookmarks/x.json",
            "https://4.basecampapi.com/999/my/bookmarks/x.json",
        ],
    )
    def test_another_origin_is_refused(self, link):
        _refused(link)

    def test_an_http_downgrade_of_the_api_origin_is_refused(self):
        _refused("http://3.basecampapi.com/999/my/bookmarks/x.json")

    def test_a_link_for_another_account_is_refused(self):
        _refused(f"{API}/1234/my/bookmarks/x.json")
        # The account is a whole segment, not a prefix.
        _refused(f"{API}/9999/my/bookmarks/x.json")
        _refused(f"{API}/99/my/bookmarks/x.json")

    def test_the_account_is_the_client_account_whatever_its_spelling(self):
        assert _valid(f"{API}/12345/my/bookmarks/x", account="12345")

    @pytest.mark.parametrize(
        "path",
        [
            "/999/../1234/my/bookmarks/x.json",
            "/1234/../999/my/bookmarks/x.json",
            "/999/my/bookmarks/../../../1234/my/bookmarks/x.json",
            "/999/./my/bookmarks/x.json",
            "/999/%2e%2e/1234/my/bookmarks/x.json",
            "/999/.%2E/1234/my/bookmarks/x.json",
            "/999/%2E./1234/my/bookmarks/x.json",
            "/999/my/bookmarks/%2e/x.json",
            "/999/my/bookmarks/a\\b",
            "/999/my/bookmarks/AB%5Ccd",
            "/999/my/bookmarks/AB%5ccd",
            "/999/%2E%2E/1234/my/bookmarks/x.json",
            "/999/my/bookmarks/x/",
            "/999//my/bookmarks/x",
            "//999/my/bookmarks/x",
            "/999/my/bookmarks//x",
        ],
    )
    def test_a_segment_a_server_may_normalise_is_refused(self, path):
        # Checked as written: httpx resolves literal dot segments at parse time.
        _refused(f"{API}{path}")

    @pytest.mark.parametrize(
        ("path", "suffix"),
        [
            ("/999/my/unreads/AB%2Fcd%2Bef--12.json", "my/unreads/*"),
            ("/999/my/bookmarks/AB%2fcd--12", "my/bookmarks/*"),
            ("/999/my/bookmarks/AB%2Fcd--1.json", "my/bookmarks/*"),
        ],
    )
    def test_an_encoded_slash_stays_inside_its_segment_byte_for_byte(self, path, suffix):
        # A Base64 sgid's "/" is written %2F by Rails: one segment, not two.
        link = f"{API}{path}"
        assert _valid(link, suffix=suffix) == link

    @pytest.mark.parametrize(
        ("path", "suffix"),
        [
            ("/999/buckets/5%2F6/recordings/42/subscription", "subscription"),
            ("/999%2F1/my/bookmarks/x", "my/bookmarks/*"),
            ("/999/my%2Fbookmarks/x", "my/bookmarks/*"),
            ("/999/my/bookmarks%2f/x", "my/bookmarks/*"),
            ("/999/todos/1/completion%2F.json", "todos/*/completion"),
            ("/999/a%2Fb/todos/1/completion.json", "todos/*/completion"),
            # A mid-suffix `*` is an id, never an sgid: no encoded slash there.
            ("/999/todos/1%2F2/completion.json", "todos/*/completion"),
            ("/999/todos/1%2f2/completion", "todos/*/completion"),
        ],
    )
    def test_an_encoded_slash_outside_the_wildcard_segment_is_refused(self, path, suffix):
        _refused(f"{API}{path}", suffix=suffix)

    def test_a_dot_inside_a_segment_is_fine(self):
        assert _valid(f"{API}/999/my/bookmarks/a..b.json")
        assert _valid(f"{API}/999/my/bookmarks/...")

    def test_a_link_of_another_kind_is_refused(self):
        _refused(f"{API}/999/my/unreads/x.json")
        _refused(f"{API}/999/buckets/5/recordings/42/subscription.json")
        # Suffix checked, not containment.
        _refused(f"{API}/999/my/bookmarks/x/extra.json")

    def test_star_matches_exactly_one_non_empty_segment(self):
        suffix = "todos/*/completion"
        assert _valid(f"{API}/999/todos/456/completion.json", suffix=suffix)
        _refused(f"{API}/999/todos/completion.json", suffix=suffix)
        _refused(f"{API}/999/todos//completion.json", suffix=suffix)
        _refused(f"{API}/999/todos/1/2/completion.json", suffix=suffix)
        _refused(f"{API}/999/my/bookmarks/", suffix=BOOKMARK)
        # Never a segment that is only the extension, at any position.
        _refused(f"{API}/999/todos/.json/completion.json", suffix=suffix)

    def test_json_is_optional_on_the_last_segment_only(self):
        assert _valid(f"{API}/999/buckets/5/recordings/42/subscription", suffix="subscription")
        assert _valid(f"{API}/999/buckets/5/recordings/42/subscription.json", suffix="subscription")
        assert _valid(f"{API}/999/my/bookmarks/sgid", suffix=BOOKMARK)
        assert _valid(f"{API}/999/my/bookmarks/sgid.json", suffix=BOOKMARK)
        _refused(f"{API}/999/todos.json/456/completion.json", suffix="todos/*/completion")
        _refused(f"{API}/999/buckets/5/recordings/42/subscription.xml", suffix="subscription")
        _refused(f"{API}/999/buckets/5/recordings/42/subscriptionjson", suffix="subscription")
        # .json alone is not a segment's worth for *.
        _refused(f"{API}/999/my/bookmarks/.json", suffix=BOOKMARK)
        _refused(f"{API}/999/buckets/5/recordings/42/.json", suffix="subscription")

    def test_segments_compare_case_sensitively(self):
        _refused(f"{API}/999/My/Bookmarks/x.json")

    @pytest.mark.parametrize("tail", ["?foo=bar", "?", "?a#b", "#frag", "#"])
    def test_a_query_or_fragment_is_refused(self, tail):
        _refused(f"{API}/999/my/bookmarks/x.json{tail}")

    @pytest.mark.parametrize("userinfo", ["u:p@", "u@", ":p@", "@"])
    def test_userinfo_is_refused(self, userinfo):
        _refused(f"https://{userinfo}3.basecampapi.com/999/my/bookmarks/x.json")

    def test_nothing_is_appended(self):
        link = f"{API}/999/buckets/5/recordings/42/subscription"
        assert _valid(link, suffix="subscription") == link

    def test_the_account_segment_never_takes_part_in_the_suffix(self):
        # A suffix as long as the whole path would need the account segment to match.
        _refused(f"{API}/999/stars", suffix="*/stars")
        assert _valid(f"{API}/999/x/stars", suffix="*/stars")
        _refused(f"{API}/999", suffix="*")
        _refused(f"{API}/999.json", suffix="*", account="999.json")

    def test_scheme_and_host_case_do_not_matter(self):
        assert _valid("HTTPS://3.BasecampAPI.com/999/my/bookmarks/x") == f"{API}/999/my/bookmarks/x"

    def test_an_explicit_default_port_is_the_same_origin(self):
        assert _valid("https://3.basecampapi.com:443/999/my/bookmarks/x") == f"{API}/999/my/bookmarks/x"

    def test_the_request_goes_to_the_configured_origin_with_the_path_as_written(self):
        base = "http://localhost:3000"
        sent = _valid("HTTP://LocalHost:3000/999/my/bookmarks/AB%2Fcd", base=base)
        assert sent == "http://localhost:3000/999/my/bookmarks/AB%2Fcd"


class TestRawString:
    """Step 1 judges the string as written, before httpx repairs it."""

    @pytest.mark.parametrize(
        "link",
        [
            f" {API}/999/my/bookmarks/x.json",
            f"{API}/999/my/bookmarks/x.json ",
            f"{API}/999/my/bookmarks/x.json\n",
            f"\t{API}/999/my/bookmarks/x.json",
            f"{API}/999/my/bookmarks/a b.json",
            f"{API}/999/my/book\tmarks/x.json",
            f"{API}/999/my/bookmarks/x\r.json",
            f"{API}/999/my/bookmarks/x\x00.json",
            f"{API}/999/my/bookmarks/x\x7f.json",
            f"{API}/999/my/bookmarks/caf\u00e9.json",
            f"{API}/999/my/bookmarks/\u2215x.json",
            "https://3.basecampapi.c\u043em/999/my/bookmarks/x.json",
        ],
    )
    def test_whitespace_controls_and_non_ascii_are_refused_never_trimmed(self, link):
        _refused(link)

    @pytest.mark.parametrize("escape", ["%zz", "%2", "%", "%g0", "%0g", "%%41"])
    def test_a_percent_not_followed_by_two_hex_digits_is_refused(self, escape):
        _refused(f"{API}/999/my/bookmarks/a{escape}.json")

    @pytest.mark.parametrize(
        "link",
        [
            "https://3.basecampapi.com\\1234/999/my/bookmarks/x.json",
            "https://3.basecampapi.com\\/999/my/bookmarks/x.json",
            "https://3.basecampapi.com:443\\x/999/my/bookmarks/x.json",
            "https:\\\\3.basecampapi.com/999/my/bookmarks/x.json",
        ],
    )
    def test_a_backslash_before_the_path_is_refused(self, link):
        _refused(link)

    @pytest.mark.parametrize("port", [":+443", ":", ":-443", ":0", ":44 3", ":0x1bb"])
    def test_a_port_that_is_not_plain_digits_or_not_the_base_port_is_refused(self, port):
        _refused(f"https://3.basecampapi.com{port}/999/my/bookmarks/x.json")

    def test_a_plain_default_port_still_passes(self):
        assert _valid("https://3.basecampapi.com:443/999/my/bookmarks/x") == f"{API}/999/my/bookmarks/x"


class TestEncodedSlashParts:
    """Step 6: inside a final `*` an encoded slash may not open a way out."""

    @pytest.mark.parametrize(
        "sgid",
        [
            "..%2F..%2F1234%2Fx",
            "..%2F..%2F1234%2Fx.json",
            "AB%2F%2Fcd",
            "%2FAB",
            "AB%2F",
            "AB%2F.json",
            "AB%2F%2e%2E%2Fcd",
            "AB%2f.%2Fcd",
            "AB%2F.%2e%2Fcd",
        ],
    )
    def test_empty_or_dot_parts_between_encoded_slashes_are_refused(self, sgid):
        _refused(f"{API}/999/my/bookmarks/{sgid}")

    def test_the_extension_doubled_as_the_whole_sgid_is_refused(self):
        _refused(f"{API}/999/my/bookmarks/.json.json")
        _refused(f"{API}/999/my/bookmarks/.json")
        assert _valid(f"{API}/999/my/bookmarks/x.json.json")


SECRET = "s3cr3t"


class TestRefusalMessages:
    """SPEC section 24 / section 9: a refusal never shows userinfo, query or fragment."""

    @pytest.mark.parametrize(
        "link",
        [
            f"https://user:{SECRET}@3.basecampapi.com/999/my/bookmarks/x.json",
            f"https://{SECRET}@3.basecampapi.com/999/my/bookmarks/x.json",
            f"{API}/999/my/bookmarks/x.json?token={SECRET}",
            f"{API}/999/my/bookmarks/x.json#{SECRET}",
            f"https://evil.example.com/999/my/bookmarks/x.json?token={SECRET}",
            f"https://[::1/999/my/bookmarks/x.json?token={SECRET}",
            f"https://user:{SECRET}@[::1/999/x",
            f"https://3.basecampapi.com:+443/999/my/bookmarks/x.json?token={SECRET}",
            f" {API}/999/my/bookmarks/x.json?token={SECRET}",
            f"{API}/999/x?token={SECRET}%zz",
        ],
    )
    def test_the_secret_appears_nowhere_in_the_error_or_its_chain(self, link):
        error = _refused(link)
        seen: list[BaseException] = []
        node: BaseException | None = error
        while node is not None and node not in seen:
            seen.append(node)
            node = node.__cause__ or node.__context__
        for exc in seen:
            assert SECRET not in str(exc)
            assert SECRET not in repr(exc.args)
            assert all(SECRET not in str(v) for v in vars(exc).values())


class TestAppHostRewrite:
    def test_a_link_on_the_app_host_moves_onto_the_api_origin(self):
        link = "https://3.basecamp.com/999/buckets/5/recordings/42/subscription"
        assert _valid(link, suffix="subscription") == f"{API}/999/buckets/5/recordings/42/subscription"

    def test_the_rewritten_link_is_still_held_to_account_and_suffix(self):
        _refused("https://3.basecamp.com/1234/my/bookmarks/x")
        _refused("https://3.basecamp.com/999/my/unreads/x")

    @pytest.mark.parametrize(
        "link",
        [
            "https://evil.basecamp.com/999/my/bookmarks/x",
            "http://3.basecamp.com/999/my/bookmarks/x",
            "https://4.basecamp.com/999/my/bookmarks/x",
            "https://basecamp.com/999/my/bookmarks/x",
            "https://3.basecamp.com:8443/999/my/bookmarks/x",
        ],
    )
    def test_any_other_basecamp_host_is_refused(self, link):
        _refused(link)

    def test_app_origin(self):
        assert app_origin(API) == "https://3.basecamp.com"
        assert app_origin("https://7.BASECAMPAPI.com/") == "https://7.basecamp.com"
        assert app_origin("http://localhost:3000") is None
        assert app_origin("https://a.b.basecampapi.com") is None
        assert app_origin("https://basecampapi.com") is None
        assert app_origin("https://3.basecampapi.com.evil.com") is None

    def test_a_localhost_base_has_no_app_origin(self):
        base = "http://localhost:3000"
        assert (
            _valid("http://localhost:3000/999/my/bookmarks/x", base=base) == "http://localhost:3000/999/my/bookmarks/x"
        )
        _refused("https://3.basecamp.com/999/my/bookmarks/x", base=base)
        # Another localhost port is another origin: the transport's localhost carve-out does not apply here.
        _refused("http://localhost:4000/999/my/bookmarks/x", base=base)

    def test_a_localhost_link_is_refused_under_the_api_base(self):
        _refused("http://localhost/999/my/bookmarks/x")


class TestPathMatchesSuffix:
    def test_short_paths_do_not_match(self):
        assert not path_matches_suffix(["completion"], "todos/*/completion")
        assert not path_matches_suffix([], "stars")

    def test_a_single_literal(self):
        assert path_matches_suffix(["999", "buckets", "5", "stars.json"], "stars")
        assert not path_matches_suffix(["999", "buckets", "5", "star.json"], "stars")


class TestLinkValues:
    def _spec_kinds(self) -> set[str]:
        spec = json.loads((Path(__file__).parents[2] / "openapi.json").read_text(encoding="utf-8"))
        kinds = set()
        for schema in spec["components"]["schemas"].values():
            for prop in (schema.get("properties") or {}).values():
                if "x-basecamp-link" in prop:
                    kinds.add(prop["x-basecamp-link"]["kind"])
        for item in spec["paths"].values():
            for op in item.values():
                if isinstance(op, dict) and "x-basecamp-link-action" in op:
                    kinds.add(op["x-basecamp-link-action"]["kind"])
        return kinds

    def test_one_exported_type_per_kind_in_the_spec(self):
        kinds = self._spec_kinds()
        assert set(basecamp.LINK_TYPES) == kinds
        exported = {name for name in basecamp.__all__ if name.endswith("Link")}
        assert exported == {f"{kind}Link" for kind in kinds}
        for kind, link_type in basecamp.LINK_TYPES.items():
            assert getattr(basecamp, f"{kind}Link") is link_type
            assert link_type.__name__ == f"{kind}Link"

    def test_constructed_from_a_persisted_string_and_reads_as_it(self):
        url = "https://3.basecampapi.com/999/my/bookmarks/x.json"
        link = basecamp.BookmarkLink(url)
        assert link == url
        assert isinstance(link, str)

    def test_every_annotated_member_carries_its_kind(self):
        from typing import get_type_hints

        from basecamp.generated import types

        spec = json.loads((Path(__file__).parents[2] / "openapi.json").read_text(encoding="utf-8"))
        checked = 0
        for name, schema in spec["components"]["schemas"].items():
            for prop, prop_schema in (schema.get("properties") or {}).items():
                if "x-basecamp-link" not in prop_schema:
                    continue
                hints = get_type_hints(getattr(types, name))
                expected = types.LINK_TYPES[prop_schema["x-basecamp-link"]["kind"]]
                assert hints[prop] is expected, f"{name}.{prop}"
                checked += 1
        assert checked >= 79


# The account client's service properties are unannotated (they return Any), so a
# caller that wants the kind checked reaches the service type, as a typed app would.
MYPY_SNIPPET = """
from basecamp import BookmarkLink, UnreadLink
from basecamp.generated.services.bookmarks import BookmarksService
from basecamp.generated.services.my_notifications import AsyncMyNotificationsService, MyNotificationsService

async def use(
    bookmarks: BookmarksService,
    notes: MyNotificationsService,
    anotes: AsyncMyNotificationsService,
    bookmark: BookmarkLink,
    unread: UnreadLink,
    plain: str,
) -> None:
    bookmarks.delete_bookmark_by_link(bookmark)
    notes.mark_readable_read_by_link(unread)
    bookmarks.delete_bookmark_by_link(BookmarkLink(plain))
    await anotes.mark_readable_read_by_link(unread)
    notes.mark_readable_read_by_link(bookmark)  # WRONG-KIND
    bookmarks.delete_bookmark_by_link(plain)  # PLAIN-STRING
"""


def test_a_link_of_the_wrong_kind_does_not_type_check(tmp_path):
    """The static proof: mypy refuses another kind's link, and a bare string, where a kind is expected.

    The first four calls are the positive control: if the snippet failed to
    import or resolve, they would error too and the counts below would not hold.
    """
    from mypy import api

    source = tmp_path / "links_snippet.py"
    source.write_text(textwrap.dedent(MYPY_SNIPPET), encoding="utf-8")
    stdout, stderr, status = api.run(
        [str(source), "--no-incremental", "--cache-dir", str(tmp_path / ".mypy_cache"), "--show-error-codes"]
    )
    errors = [line for line in stdout.splitlines() if ": error:" in line]
    lines = textwrap.dedent(MYPY_SNIPPET).splitlines()
    wrong = next(i for i, line in enumerate(lines, 1) if "WRONG-KIND" in line)
    plain = next(i for i, line in enumerate(lines, 1) if "PLAIN-STRING" in line)
    assert status == 1, stdout + stderr
    assert len(errors) == 2, stdout
    assert f":{wrong}: error:" in errors[0] and '"BookmarkLink"' in errors[0] and '"UnreadLink"' in errors[0]
    assert "[arg-type]" in errors[0]
    assert f":{plain}: error:" in errors[1] and '"str"' in errors[1] and '"BookmarkLink"' in errors[1]
