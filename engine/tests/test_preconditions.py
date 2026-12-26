"""Check the null-on-failure invariant across combinations of input states.

Research use only. Not for clinical use.
"""

from __future__ import annotations

import itertools
import sys
from pathlib import Path
from typing import Any

import pytest

REPO_ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO_ROOT))
sys.path.insert(0, str(REPO_ROOT / "engine" / "src"))

from dalx_engine.measure.geometry import resolve  # noqa: E402
from dalx_engine.measure.preconditions import (  # noqa: E402
    resolution_order,
    source_of,
)

from contracts.python.measurements import MEASUREMENTS  # noqa: E402
from contracts.python.reason_codes import ReasonCode  # noqa: E402

VIEWS = ("PA", "AP", "LATERAL", "UNKNOWN")
SCALES = ("absolute", "ratio_only")


def _ellipse(cx: float, cy: float, rx: float, ry: float, n: int) -> list[list[float]]:
    """A closed contour with the node density HybridGNet actually emits.

    Density matters, and a six-point toy hid that: the costophrenic-angle
    construction traces rays through points selected by position within the
    contour, and a sparse polygon leaves those filters empty, so the geometry
    reported MEASURE_DEGENERATE_GEOMETRY on a shape that is not degenerate. Real
    output carries 44 right-lung, 50 left-lung and 26 heart nodes, so the fixtures
    do too.
    """
    import math

    return [
        [cx + rx * math.cos(t), cy + ry * math.sin(t)]
        for t in (2.0 * math.pi * i / n for i in range(n))
    ]


#: A plausible frontal chest, in source pixels. Deliberately asymmetric: a mirrored
#: toy would hide a left/right mix-up, and the left lung really is the smaller of
#: the two because the heart occupies part of that hemithorax.
NOMINAL_CONTOURS: dict[str, list[list[float]]] = {
    "lung_right": _ellipse(380, 1030, 230, 700, 44),
    "lung_left": _ellipse(1140, 1015, 210, 675, 50),
    "heart": _ellipse(790, 1290, 175, 340, 26),
}

DEGENERATE_CONTOURS: dict[str, list[list[float]]] = {
    "lung_right": [[150, 350], [560, 350], [150, 350]],
    "lung_left": NOMINAL_CONTOURS["lung_left"],
    "heart": NOMINAL_CONTOURS["heart"],
}


def _all_states() -> list[dict[str, Any]]:
    states: list[dict[str, Any]] = []
    for view, scale, cxas, contours, abstained in itertools.product(
        VIEWS,
        SCALES,
        (frozenset({"cxas"}), frozenset()),
        ("nominal", "degenerate", "empty"),
        (False, True),
    ):
        payload = {
            "nominal": NOMINAL_CONTOURS,
            "degenerate": DEGENERATE_CONTOURS,
            "empty": {},
        }[contours]
        states.append(
            {
                "contours": payload,
                "view": view,
                "scale_mode": scale,
                "pixel_spacing_mm": [0.143, 0.143] if scale == "absolute" else None,
                "unavailable_sources": cxas,
                "abstained": abstained,
                "degenerate": (
                    frozenset({"lung_right"}) if contours == "degenerate" else frozenset()
                ),
            }
        )
    return states


ALL_STATES = _all_states()


@pytest.mark.parametrize("state", ALL_STATES, ids=range(len(ALL_STATES)))
def test_never_a_number_when_a_precondition_fails(state: dict[str, Any]) -> None:
    """Successful measurements require both a numeric value and the OK code."""
    for record in resolve(**state):
        if record["status"] == "ok":
            assert record["value"] is not None, record
            assert record["reason_code"] == "OK", record
        else:
            assert record["value"] is None, record
            assert record["reason_code"] is not None, record
            assert record["reason_code"] != "OK", record


@pytest.mark.parametrize("state", ALL_STATES, ids=range(len(ALL_STATES)))
def test_always_twelve_in_catalog_order(state: dict[str, Any]) -> None:
    """Including on abstain. The app indexes this list positionally."""
    records = resolve(**state)
    assert [r["name"] for r in records] == [s.name for s in MEASUREMENTS]
    assert all(r["unit"] == s.unit for r, s in zip(records, MEASUREMENTS, strict=True))


@pytest.mark.parametrize("state", ALL_STATES, ids=range(len(ALL_STATES)))
def test_value_stays_inside_the_physiological_range(state: dict[str, Any]) -> None:
    """An ok record outside its declared range would be a reported bug."""
    by_name = {s.name: s for s in MEASUREMENTS}
    for record in resolve(**state):
        if record["status"] == "ok":
            spec = by_name[record["name"]]
            assert spec.physio_min <= record["value"] <= spec.physio_max, record


def test_abstain_marks_every_measurement_abstained() -> None:
    records = resolve(
        NOMINAL_CONTOURS,
        view="PA",
        scale_mode="absolute",
        pixel_spacing_mm=[0.143, 0.143],
        abstained=True,
    )
    assert len(records) == len(MEASUREMENTS)
    assert all(r["reason_code"] == ReasonCode.PRECON_RUN_ABSTAINED.value for r in records)


def test_ratio_survives_ratio_only_while_its_components_do_not() -> None:
    """Spec D5 / state S03: a unit failure is not a geometry failure.

    cardiac_width is invalid under RATIO_ONLY because millimetres are unavailable,
    but a scale-free dependent consuming the same pixel-space quantity is not
    blocked by that. Here lung_area_ratio_lr and the CP angles must stay ok.
    """
    records = {
        r["name"]: r
        for r in resolve(
            NOMINAL_CONTOURS,
            view="PA",
            scale_mode="ratio_only",
            pixel_spacing_mm=None,
        )
    }
    assert records["cardiac_width"]["reason_code"] == ReasonCode.PRECON_SCALE_NOT_ABSOLUTE.value
    assert records["lung_area_ratio_lr"]["status"] == "ok"
    assert records["cp_angle_right"]["status"] == "ok"
    assert records["cp_angle_left"]["status"] == "ok"


def test_unknown_view_is_undetermined_not_wrong() -> None:
    """Saying 'not PA' about a study that records no projection overclaims."""
    spacing = [0.143, 0.143]
    unknown = {
        r["name"]: r
        for r in resolve(
            NOMINAL_CONTOURS, view="UNKNOWN", scale_mode="absolute", pixel_spacing_mm=spacing
        )
    }
    lateral = {
        r["name"]: r
        for r in resolve(
            NOMINAL_CONTOURS, view="LATERAL", scale_mode="absolute", pixel_spacing_mm=spacing
        )
    }
    assert unknown["cp_angle_right"]["reason_code"] == ReasonCode.PRECON_VIEW_UNDETERMINED.value
    assert lateral["cp_angle_right"]["reason_code"] == ReasonCode.PRECON_VIEW_NOT_PA.value


def test_cxas_gated_measurements_name_their_missing_inputs() -> None:
    """A null must say what it wanted, so the app can explain the gap."""
    records = {
        r["name"]: r
        for r in resolve(
            NOMINAL_CONTOURS,
            view="PA",
            scale_mode="absolute",
            pixel_spacing_mm=[0.143, 0.143],
            unavailable_sources=frozenset({"cxas"}),
        )
    }
    for name in ("thoracic_width_inner_rib", "tracheal_deviation"):
        record = records[name]
        assert record["reason_code"] == ReasonCode.PRECON_ANATOMY_MISSING.value
        assert record["reason_detail"]["failed_inputs"], record


def test_ctr_is_never_computed_from_lung_width() -> None:
    """The denominator is the inner rib margin, not lung mask.

    With CXAS unavailable, CTR must be null. A future refactor that quietly
    substitutes lung width would produce a plausible, consistently-wrong number,
    which is precisely the failure rule 1 exists to prevent.
    """
    ctr = next(
        r
        for r in resolve(
            NOMINAL_CONTOURS,
            view="PA",
            scale_mode="absolute",
            pixel_spacing_mm=[0.143, 0.143],
            unavailable_sources=frozenset({"cxas"}),
        )
        if r["name"] == "cardiothoracic_ratio"
    )
    assert ctr["value"] is None
    assert ctr["status"] != "ok"


def test_resolution_order_is_topological() -> None:
    seen: set[str] = set()
    for spec in resolution_order():
        assert all(dep in seen for dep in spec.depends_on), spec.name
        seen.add(spec.name)


def test_source_of_resolves_derived_intermediates_to_a_model() -> None:
    assert source_of("cardiac_width_px") == "hybridgnet"
    assert source_of("thoracic_width_inner_rib_px") == "cxas"
    assert source_of("heart_contour") == "hybridgnet"
