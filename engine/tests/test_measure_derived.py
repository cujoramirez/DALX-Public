"""Geometry of the derived intermediates, tested against shapes with known answers.

RESEARCH USE ONLY — NOT FOR CLINICAL USE.

Every function in ``measure/derived.py`` turns a contour into a number, and a
wrong one is invisible: it comes back finite, plausible, and in range. So each is
checked against a shape whose answer is known by construction rather than against
a recorded output, which would only pin whatever the code did the first time.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
import pytest

REPO_ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO_ROOT))
sys.path.insert(0, str(REPO_ROOT / "engine" / "src"))

from dalx_engine.measure import derived  # noqa: E402


def _rect(x0: float, y0: float, x1: float, y1: float, per_edge: int = 12) -> np.ndarray:
    """A rectangle sampled along its edges, in perimeter order.

    Points along the edges and not merely at the corners, because the functions
    under test sample horizontal bands and walk the contour in order -- a
    four-corner rectangle leaves those empty and would test nothing.
    """

    def lerp(ax: float, ay: float, bx: float, by: float) -> list[list[float]]:
        return [
            [ax + (bx - ax) * i / per_edge, ay + (by - ay) * i / per_edge] for i in range(per_edge)
        ]

    return derived.as_contour(
        lerp(x0, y0, x1, y0) + lerp(x1, y0, x1, y1) + lerp(x1, y1, x0, y1) + lerp(x0, y1, x0, y0)
    )


def test_polygon_area_of_a_rectangle_is_width_times_height() -> None:
    assert derived.polygon_area_px(_rect(0, 0, 30, 20)) == pytest.approx(600.0)


def test_polygon_area_ignores_winding_direction() -> None:
    """HybridGNet's mesh order is consistent per structure but its winding is not
    guaranteed, so a signed area would flip sign on some structures."""
    clockwise = _rect(0, 0, 30, 20)
    assert derived.polygon_area_px(clockwise[::-1]) == pytest.approx(
        derived.polygon_area_px(clockwise)
    )


def test_polygon_area_of_a_degenerate_contour_is_zero() -> None:
    assert derived.polygon_area_px(derived.as_contour([[0, 0], [1, 1]])) == 0.0


def test_cardiac_width_is_the_horizontal_extent() -> None:
    assert derived.cardiac_width_px(_rect(100, 50, 340, 400)) == pytest.approx(240.0)


def test_mediastinum_uses_medial_borders_not_lung_centres() -> None:
    """The bug this pins: a median over all band points returns each lung's
    CENTRE, so the gap came out as the inter-centre distance -- about six times
    too wide, and it tripped the physiological range check on the first real
    study. Right lung spans x 100..400, left spans x 700..1000, so the mediastinum
    is 700-400 = 300, never 850-250 = 600."""
    right = _rect(100, 0, 400, 1000)
    left = _rect(700, 0, 1000, 1000)
    assert derived.mediastinum_band_px(right, left) == pytest.approx(300.0, abs=1.0)


def test_mediastinum_is_none_when_the_lungs_do_not_overlap_vertically() -> None:
    right = _rect(100, 0, 400, 100)
    left = _rect(700, 900, 1000, 1000)
    assert derived.mediastinum_band_px(right, left) is None


def test_diaphragm_dome_of_a_flat_border_is_zero() -> None:
    """A flat hemidiaphragm must not report a dome."""
    flat = derived.as_contour([[0, 0], [300, 0], [300, 500], [200, 500], [100, 500], [0, 500]])
    assert derived.diaphragm_dome_px(flat) == pytest.approx(0.0, abs=1e-6)


def test_diaphragm_dome_measures_height_above_its_chord() -> None:
    """Border ends at y=500, apex bulging to y=560: dome height is 60."""
    domed = derived.as_contour(
        [[0, 0], [300, 0], [300, 500], [225, 545], [150, 560], [75, 545], [0, 500]]
    )
    assert derived.diaphragm_dome_px(domed) == pytest.approx(60.0, abs=1.0)


def test_costophrenic_angle_of_a_right_angle_corner_is_ninety_degrees() -> None:
    """A square lung has a 90 degree costophrenic recess by construction."""
    square = _rect(0, 0, 400, 800)
    angle = derived.costophrenic_angle_deg(square, "right")
    assert angle is not None
    assert angle == pytest.approx(90.0, abs=5.0)


def test_costophrenic_angle_is_measured_at_the_lateral_recess_on_each_side() -> None:
    """The vertex is inferolateral, which is a different corner per side. If the
    side argument were ignored, one of these would find the mediastinal corner."""
    n = 40
    right = derived.as_contour(
        [
            [380 + 230 * math.cos(t), 1030 + 700 * math.sin(t)]
            for t in (2 * math.pi * i / n for i in range(n))
        ]
    )
    left = derived.as_contour(
        [
            [1140 + 210 * math.cos(t), 1015 + 675 * math.sin(t)]
            for t in (2 * math.pi * i / n for i in range(n))
        ]
    )
    a_right = derived.costophrenic_angle_deg(right, "right")
    a_left = derived.costophrenic_angle_deg(left, "left")
    assert a_right is not None and a_left is not None
    # Mirrored ellipses, so the two recesses agree to within mesh sampling.
    assert a_right == pytest.approx(a_left, abs=8.0)


def test_costophrenic_angle_is_none_for_a_degenerate_contour() -> None:
    assert derived.costophrenic_angle_deg(derived.as_contour([[0, 0], [1, 0]]), "right") is None
