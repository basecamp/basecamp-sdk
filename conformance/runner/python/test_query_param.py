"""requestQueryParam's failing branches, which no committed fixture can reach."""
from __future__ import annotations

import pytest

from runner import check_query_param

QUERY = "q=hello&ids%5B%5D=1&ids%5B%5D=2&blank="


@pytest.mark.parametrize(
    ("name", "expected", "passes"),
    [
        ("q", "hello", True),
        ("q", "bye", False),
        ("ids[]", ["1", "2"], True),
        ("ids[]", ["2", "1"], False),
        ("ids[]", ["1"], False),
        ("ids[]", "1", True),
        ("blank", "", True),
        ("absent", "", False),
        ("absent", [], False),
    ],
)
def test_check_query_param(name, expected, passes):
    assert (check_query_param(QUERY, name, expected) is None) is passes
