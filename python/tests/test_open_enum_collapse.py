"""The generators' open-enum collapse meets the shared contract (SPEC.md §10, Open Enums)."""

from __future__ import annotations

import importlib.util
import json
from pathlib import Path

import pytest

ROOT = Path(__file__).parent.parent
_spec = importlib.util.spec_from_file_location("gen_common", ROOT / "scripts" / "gen_common.py")
assert _spec and _spec.loader
gen_common = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(gen_common)

CONTRACT = json.loads((ROOT.parent / "openapi-consumers" / "open-enum-collapse.json").read_text(encoding="utf-8"))


def test_reads_the_anyof_wrapper_back_as_one_enum_key_order_included():
    assert json.dumps(gen_common.collapse_open_enums(CONTRACT["wrapped"])) == json.dumps(CONTRACT["collapsed"])


def test_leaves_the_collapsed_form_as_it_is():
    assert json.dumps(gen_common.collapse_open_enums(CONTRACT["collapsed"])) == json.dumps(CONTRACT["collapsed"])


@pytest.mark.parametrize("entry", CONTRACT["refused"], ids=lambda e: e["why"])
def test_refuses_a_malformed_wrapper(entry):
    with pytest.raises(ValueError, match="Bad"):
        gen_common.collapse_open_enum("Bad", entry["schema"])
