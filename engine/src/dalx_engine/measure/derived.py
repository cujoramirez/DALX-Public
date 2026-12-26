"""Derived anatomy — the intermediates ``contracts/measurements.json`` names.

RESEARCH USE ONLY — NOT FOR CLINICAL USE.
DALX produces geometric measurements for research purposes.
It does not diagnose and must not inform patient care.

Everything here is a pure function of contours, in **source-image pixels**. No
model runs, no millimetre appears — unit conversion happens in ``geometry.py``
where the scale gate has already been applied.

## Geometric definitions, stated because they are choices

Each quantity below is a deterministic construction from a contour, NOT a
transcription of a clinical measurement protocol. A radiologist measuring a
mediastinum picks a level by anatomy; this code picks one by arithmetic. That is
a real difference and it is why these are reported as geometric measurements
under a research-use disclaimer rather than as clinical findings. Where a choice
was available, it is documented at the point it is made.
"""

from __future__ import annotations

import numpy as np
import numpy.typing as npt

Contour = npt.NDArray[np.float64]

#: Fewest points that can bound an area. Below this every formula here returns a
#: finite, plausible, wrong number, so each guards on it explicitly.
MIN_POLYGON_POINTS = 3

#: Fraction of the lung's vertical span, measured from the top, over which the
#: mediastinal gap is sampled. The upper third avoids the cardiac silhouette
#: below it and the apices above, where the two lungs converge on the trachea and
#: the "gap" stops meaning mediastinum.
MEDIASTINUM_BAND_TOP = 0.15
MEDIASTINUM_BAND_BOTTOM = 0.45

#: Points below this fraction of the lung's vertical span belong to the
#: diaphragmatic border rather than the costal one.
DIAPHRAGM_BORDER_FRACTION = 0.72


def as_contour(points: list[list[float]]) -> Contour:
    return np.asarray(points, dtype=np.float64).reshape(-1, 2)


def polygon_area_px(points: Contour) -> float:
    """Shoelace area, sign-free.

    HybridGNet emits its nodes in mesh order, which is consistent per structure
    but whose winding is not guaranteed, so the absolute value is taken rather
    than trusting the sign.
    """
    if points.shape[0] < MIN_POLYGON_POINTS:
        return 0.0
    x, y = points[:, 0], points[:, 1]
    return 0.5 * abs(float(np.dot(x, np.roll(y, -1)) - np.dot(np.roll(x, -1), y)))


def horizontal_extent_px(points: Contour) -> float:
    """Widest horizontal span of a contour."""
    if points.shape[0] == 0:
        return 0.0
    return float(points[:, 0].max() - points[:, 0].min())


def cardiac_width_px(heart: Contour) -> float:
    """Transverse cardiac diameter.

    Taken as the full horizontal extent of the heart contour. The clinical
    convention sums the maximum excursion either side of the spinal midline;
    with no midline available from HybridGNet alone those two definitions
    coincide whenever the heart contour is convex in x, which it is here.
    """
    return horizontal_extent_px(heart)


def mediastinum_band_px(lung_right: Contour, lung_left: Contour) -> float | None:
    """Width of the gap between the medial borders of the two lungs.

    Sampled across a horizontal band of the upper lung fields (see the module
    constants) and reduced with a median, so a single stray landmark on either
    medial border cannot set the result.

    ``None`` when the two lungs share no vertical overlap in that band — which
    means the contours are not describing a frontal chest, and inventing a width
    from a non-overlap would be exactly the plausible-wrong-number failure.
    """
    top = min(lung_right[:, 1].min(), lung_left[:, 1].min())
    bottom = max(lung_right[:, 1].max(), lung_left[:, 1].max())
    span = bottom - top
    if span <= 0:
        return None
    y_lo = top + span * MEDIASTINUM_BAND_TOP
    y_hi = top + span * MEDIASTINUM_BAND_BOTTOM

    # `lung_right` is the patient's right, which appears on the LEFT of the image,
    # so its medial border is its maximum x and the left lung's is its minimum x.
    right_band = lung_right[(lung_right[:, 1] >= y_lo) & (lung_right[:, 1] <= y_hi)]
    left_band = lung_left[(lung_left[:, 1] >= y_lo) & (lung_left[:, 1] <= y_hi)]
    if right_band.shape[0] == 0 or left_band.shape[0] == 0:
        return None

    # The MEDIAL border of each lung, not its centre. A median over all band
    # points returns the middle of the lung, so the "gap" came out as the distance
    # between the two lung centres -- roughly 6x too wide, and it tripped
    # MEASURE_OUT_OF_PHYSIO_RANGE on the first real study rather than reporting.
    # High/low percentiles rather than max/min so one stray landmark on either
    # medial edge cannot set the width.
    right_edge = float(np.percentile(right_band[:, 0], 90))
    left_edge = float(np.percentile(left_band[:, 0], 10))
    gap = left_edge - right_edge
    return gap if gap > 0 else None


def _diaphragm_border(lung: Contour) -> Contour:
    """The inferior arc of a lung contour — its diaphragmatic border."""
    top, bottom = lung[:, 1].min(), lung[:, 1].max()
    span = bottom - top
    if span <= 0:
        return np.empty((0, 2), dtype=np.float64)
    cut = top + span * DIAPHRAGM_BORDER_FRACTION
    border = lung[lung[:, 1] >= cut]
    return border[np.argsort(border[:, 0])]


def diaphragm_dome_px(lung: Contour) -> float | None:
    """Height of the diaphragmatic dome above its own chord.

    The chord joins the two ends of the inferior border — in anatomical terms the
    costophrenic and cardiophrenic corners. Dome height is the greatest
    perpendicular distance from the border to that chord, which makes it
    invariant to how tilted the chord is and therefore to modest patient
    rotation. A flattened hemidiaphragm gives a small number, a domed one a large
    one, with no dependence on where the lung sits in the frame.

    ``None`` when the border has fewer than three points or its ends coincide.
    """
    border = _diaphragm_border(lung)
    if border.shape[0] < MIN_POLYGON_POINTS:
        return None
    start, end = border[0], border[-1]
    chord = end - start
    length = float(np.hypot(*chord))
    if length <= 0:
        return None
    rel = border - start
    # 2-D cross product magnitude over chord length = perpendicular distance.
    distances = np.abs(rel[:, 0] * chord[1] - rel[:, 1] * chord[0]) / length
    return float(distances.max())


def costophrenic_angle_deg(lung: Contour, side: str) -> float | None:
    """Angle at the lateral costophrenic recess, in degrees.

    The vertex is the contour point furthest into the inferolateral corner —
    maximising ``y - x`` for the patient's right lung (image left) and ``y + x``
    for the left. From there the contour is walked a fixed number of nodes in each
    direction, and the angle between those two rays is the recess angle.

    Walking the contour rather than searching by distance is what makes this
    correct. An earlier version took the furthest point within each arc, which on
    a broad lung selects the opposite superior corner instead of a point up the
    chest wall: it measured 63 degrees on a square whose recess is 90 by
    construction. HybridGNet emits nodes in perimeter order, so the two
    neighbourhoods around the vertex simply *are* the costal and diaphragmatic
    borders.

    The step is a fraction of the contour rather than one node, because adjacent
    landmarks are a few pixels apart and a neighbour-based angle would be
    dominated by mesh noise rather than by anatomy.

    ``None`` when either ray degenerates to zero length.
    """
    n_points = lung.shape[0]
    if n_points < MIN_POLYGON_POINTS:
        return None
    score = lung[:, 1] - lung[:, 0] if side == "right" else lung[:, 1] + lung[:, 0]
    apex_index = int(np.argmax(score))
    vertex = lung[apex_index]

    # Walk the contour in both directions from the vertex rather than searching
    # for far-away points by distance. HybridGNet emits nodes in order around the
    # perimeter, so the two neighbourhoods ARE the costal and diaphragmatic
    # borders. A distance-based search picks whichever point happens to be
    # furthest, which on a broad lung is the opposite superior corner -- that
    # measured 63 degrees on a square whose recess is 90 by construction.
    step = max(2, n_points // 8)
    before = lung[(apex_index - step) % n_points]
    after = lung[(apex_index + step) % n_points]

    ray_a, ray_b = before - vertex, after - vertex
    n1, n2 = float(np.hypot(*ray_a)), float(np.hypot(*ray_b))
    if n1 <= 0 or n2 <= 0:
        return None

    cosine = float(np.dot(ray_a, ray_b) / (n1 * n2))
    return float(np.degrees(np.arccos(np.clip(cosine, -1.0, 1.0))))
