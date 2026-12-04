"""urlOrigin "rejected" on a page read (SPEC section 8, Single-Page Reads, step 5).

One request is all the old check asked, and a page sibling that hands the
cross-origin next link back as its continuation makes exactly one, so it passed.
A page read must raise; a walk only must not follow the link.
"""
from __future__ import annotations

from runner import check_url_origin

PAGE_READ = ["pagination", "page-read", "cross-origin"]
WALK = ["security", "ssrf", "cross-origin", "pagination"]


def test_page_read_without_an_error_fails():
    assert check_url_origin(PAGE_READ, "rejected", 1, False) is not None


def test_page_read_with_an_error_passes():
    assert check_url_origin(PAGE_READ, "rejected", 1, True) is None


def test_walk_without_an_error_still_passes():
    assert check_url_origin(WALK, "rejected", 1, False) is None


def test_following_the_link_fails_either_way():
    assert check_url_origin(WALK, "rejected", 2, True) is not None
    assert check_url_origin(PAGE_READ, "rejected", 2, True) is not None
