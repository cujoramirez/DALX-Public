"""measurements.json is well-formed and its references resolve."""

from __future__ import annotations

import json
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
CATALOG = json.loads((REPO / "contracts/measurements.json").read_text(encoding="utf-8"))
CODES = json.loads((REPO / "contracts/reason_codes.json").read_text(encoding="utf-8"))["codes"]

MEASUREMENTS = CATALOG["measurements"]
INTERMEDIATES = CATALOG["intermediates"]
BY_NAME = {m["name"]: m for m in MEASUREMENTS}

VALID_UNITS = {"ratio", "mm", "mm2", "deg"}
VALID_SCALES = {"any", "absolute"}
VALID_SOURCES = {"hybridgnet", "cxas", "derived"}


def test_exactly_twelve_measurements() -> None:
    assert len(MEASUREMENTS) == 12
    assert len(BY_NAME) == 12, "measurement names must be unique"


@pytest.mark.parametrize("m", MEASUREMENTS, ids=lambda m: m["name"])
def test_measurement_well_formed(m: dict) -> None:
    assert set(m) == {
        "name",
        "unit",
        "requires_scale",
        "requires_view",
        "requires_intermediates",
        "requires_qc_clear",
        "depends_on",
        "physio_range",
        "annotation_kind",
    }
    assert m["unit"] in VALID_UNITS
    assert m["requires_scale"] in VALID_SCALES
    assert m["physio_range"]["min"] < m["physio_range"]["max"]


@pytest.mark.parametrize("m", MEASUREMENTS, ids=lambda m: m["name"])
def test_intermediate_references_resolve(m: dict) -> None:
    for name in m["requires_intermediates"]:
        assert name in INTERMEDIATES, f"{m['name']} needs unknown intermediate {name}"


@pytest.mark.parametrize("m", MEASUREMENTS, ids=lambda m: m["name"])
def test_dependency_references_resolve(m: dict) -> None:
    for dep in m["depends_on"]:
        assert dep in BY_NAME, f"{m['name']} depends on unknown measurement {dep}"
        assert dep != m["name"], "a measurement cannot depend on itself"


@pytest.mark.parametrize("m", MEASUREMENTS, ids=lambda m: m["name"])
def test_qc_gate_references_resolve(m: dict) -> None:
    for code in m["requires_qc_clear"]:
        assert code in CODES, f"{m['name']} gates on unknown code {code}"
        assert CODES[code]["scope"] == "qc_flag"


@pytest.mark.parametrize("name", sorted(INTERMEDIATES))
def test_intermediate_well_formed(name: str) -> None:
    entry = INTERMEDIATES[name]
    assert set(entry) == {"source", "derives_from"}
    assert entry["source"] in VALID_SOURCES
    for parent in entry["derives_from"]:
        assert parent in INTERMEDIATES, f"{name} derives from unknown {parent}"


def test_dependency_graph_is_acyclic() -> None:
    """A cycle would make the precondition gate non-terminating."""
    visiting: set[str] = set()
    done: set[str] = set()

    def visit(name: str) -> None:
        if name in done:
            return
        assert name not in visiting, f"cycle through {name}"
        visiting.add(name)
        for dep in BY_NAME[name]["depends_on"]:
            visit(dep)
        visiting.discard(name)
        done.add(name)

    for name in BY_NAME:
        visit(name)


def test_scale_free_measurements_are_ratios_or_angles() -> None:
    """The spec's D5: only ratios and angles may declare requires_scale 'any'."""
    for m in MEASUREMENTS:
        if m["requires_scale"] == "any":
            assert m["unit"] in {"ratio", "deg"}, (
                f"{m['name']} claims scale-free but is {m['unit']}"
            )
        else:
            assert m["unit"] in {"mm", "mm2"}


def test_ctr_is_scale_free_and_pa_only() -> None:
    """The single most load-bearing consequence of D5."""
    ctr = BY_NAME["cardiothoracic_ratio"]
    assert ctr["requires_scale"] == "any"
    assert ctr["requires_view"] == ["PA"]
    assert set(ctr["depends_on"]) == {"cardiac_width", "thoracic_width_inner_rib"}


def test_precedence_covers_every_measurement_scoped_failure_code() -> None:
    """Every code that can land on a measurement record must have a precedence rank,
    or the gate has an unreachable branch."""
    ranked = set(CATALOG["precondition_precedence"])
    measurement_codes = {c for c, e in CODES.items() if e["scope"] == "measurement" and c != "OK"}
    assert ranked == measurement_codes


def test_precedence_has_no_duplicates() -> None:
    order = CATALOG["precondition_precedence"]
    assert len(order) == len(set(order))


def test_anatomy_checks_precede_dependency_checks() -> None:
    """S18 depends on this ordering: CTR must report the missing rib margin, not
    'an input is invalid'. See Task 7 Step 7."""
    order = CATALOG["precondition_precedence"]
    assert order.index("PRECON_ANATOMY_MISSING") < order.index("PRECON_INPUT_MEASUREMENT_INVALID")
    assert order.index("SEG_STRUCTURE_NOT_FOUND") < order.index("PRECON_INPUT_MEASUREMENT_INVALID")
