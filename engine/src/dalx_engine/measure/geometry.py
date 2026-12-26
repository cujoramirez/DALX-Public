"""Resolve twelve measurements in dependency order and return them in catalog order.

A rejected measurement carries a null value and a reason code. The denominator
for cardiothoracic ratio is the inner rib width. Lung width cannot substitute for it.

Research use only. Not for clinical use.
"""

from __future__ import annotations

from typing import Any

import numpy as np

from contracts.python.measurements import MEASUREMENTS, MeasurementSpec
from contracts.python.reason_codes import REASON_CODE_METADATA, ReasonCode

from . import derived
from .preconditions import GateContext, evaluate, resolution_order

#: Intermediates HybridGNet produces directly, keyed to the contour that carries them.
_CONTOUR_FOR = {
    "heart_contour": "heart",
    "lung_contour_left": "lung_left",
    "lung_contour_right": "lung_right",
}


def _record(  # noqa: PLR0913 — one keyword per contract field; a dict would lose the names
    spec: MeasurementSpec,
    *,
    value: float | None = None,
    status: str = "ok",
    reason_code: str = ReasonCode.OK.value,
    failed_inputs: tuple[str, ...] = (),
    annotation: dict[str, Any] | None = None,
) -> dict[str, Any]:
    return {
        "name": spec.name,
        "value": value,
        "unit": spec.unit,
        "status": status,
        "reason_code": reason_code,
        "reason_detail": {"failed_inputs": sorted(failed_inputs)} if failed_inputs else None,
        "annotation": annotation,
    }


def _fail(spec: MeasurementSpec, code: ReasonCode, failed: tuple[str, ...] = ()) -> dict[str, Any]:
    status = REASON_CODE_METADATA[code].implies_status
    if status is None:
        # implies_status is None only for run-scoped codes, which describe the
        # study rather than a measurement and must never reach here. Raising
        # rather than defaulting: a silent fallback would put a wrong status on a
        # record the app trusts, and the orchestrator's stage guard turns this
        # into a defined degraded payload anyway.
        raise ValueError(f"{code.value} is run-scoped and cannot describe {spec.name}")
    return _record(
        spec,
        value=None,
        status=status,
        reason_code=code.value,
        failed_inputs=failed,
    )


def build_intermediates(  # noqa: PLR0912 — one branch per intermediate, by design
    contours: dict[str, list[list[float]]],
    cxas: dict[str, float] | None = None,
) -> tuple[dict[str, float], set[str]]:
    """Compute every intermediate HybridGNet can support.

    Returns ``(values, missing)``. ``missing`` names intermediates whose geometry
    could not be constructed from contours that were themselves well-formed — a
    non-overlapping mediastinum, a diaphragmatic border of fewer than three
    points. Those become SEG_STRUCTURE_NOT_FOUND rather than a fabricated number.
    """
    values: dict[str, float] = {}
    missing: set[str] = set()

    present = {k: derived.as_contour(v) for k, v in contours.items() if v}
    for name, key in _CONTOUR_FOR.items():
        if key not in present:
            missing.add(name)

    heart = present.get("heart")
    right = present.get("lung_right")
    left = present.get("lung_left")

    if heart is not None:
        values["cardiac_width_px"] = derived.cardiac_width_px(heart)
    else:
        missing.add("cardiac_width_px")

    if right is not None and left is not None:
        band = derived.mediastinum_band_px(right, left)
        if band is None:
            missing.add("mediastinum_band")
        else:
            values["mediastinum_band"] = band
    else:
        missing.add("mediastinum_band")

    for side, contour in (("right", right), ("left", left)):
        key = f"diaphragm_dome_{side}"
        if contour is None:
            missing.add(key)
            continue
        dome = derived.diaphragm_dome_px(contour)
        if dome is None:
            missing.add(key)
        else:
            values[key] = dome

    # CXAS intermediates arrive already reduced to scalars in source pixels.
    # thoracic_width_inner_rib_px is the same quantity as
    # inner_rib_margin -- the contract names both because one is the raw structure
    # and the other the measurement's input.
    if cxas:
        values.update(cxas)
        if "inner_rib_margin" in cxas:
            values["thoracic_width_inner_rib_px"] = cxas["inner_rib_margin"]

    return values, missing


def _compute(  # noqa: PLR0911, PLR0912 — one branch per measurement, by design
    spec: MeasurementSpec,
    inter: dict[str, float],
    contours: dict[str, np.ndarray],
    spacing: list[float] | None,
) -> float | None:
    """The geometry for one measurement, in the unit its spec declares.

    ``spacing`` is millimetres per pixel as ``[row, column]`` — pydicom's
    ``PixelSpacing`` order, which is (y, x) and NOT (x, y). Getting that backwards
    on a non-square pixel produces a wrong width with no symptom, so the two axes
    are named at every use below.
    """
    mm_y = spacing[0] if spacing else None
    mm_x = spacing[1] if spacing else None

    match spec.name:
        case "cardiac_width":
            return None if mm_x is None else inter["cardiac_width_px"] * mm_x
        case "mediastinal_width":
            return None if mm_x is None else inter["mediastinum_band"] * mm_x
        case "cp_angle_right":
            return derived.costophrenic_angle_deg(contours["lung_right"], "right")
        case "cp_angle_left":
            return derived.costophrenic_angle_deg(contours["lung_left"], "left")
        case "lung_area_ratio_lr":
            right_area = derived.polygon_area_px(contours["lung_right"])
            left_area = derived.polygon_area_px(contours["lung_left"])
            return None if right_area <= 0 else left_area / right_area
        case "diaphragm_dome_height_right":
            return None if mm_y is None else inter["diaphragm_dome_right"] * mm_y
        case "diaphragm_dome_height_left":
            return None if mm_y is None else inter["diaphragm_dome_left"] * mm_y
        case "hemithorax_area_right":
            if mm_x is None or mm_y is None:
                return None
            return derived.polygon_area_px(contours["lung_right"]) * mm_x * mm_y
        case "hemithorax_area_left":
            if mm_x is None or mm_y is None:
                return None
            return derived.polygon_area_px(contours["lung_left"]) * mm_x * mm_y
        case "cardiothoracic_ratio":
            denominator = inter.get("thoracic_width_inner_rib_px")
            if not denominator:
                return None
            return inter["cardiac_width_px"] / denominator
        case "thoracic_width_inner_rib":
            width = inter.get("thoracic_width_inner_rib_px")
            if width is None or mm_x is None:
                return None
            return width * mm_x
        case "tracheal_deviation":
            trachea = inter.get("trachea_axis")
            spine = inter.get("spine_midline")
            if trachea is None or spine is None or mm_x is None:
                return None
            # Magnitude, not signed: the contract's physiological range is
            # non-negative and "which way" is not a geometric claim this can make
            # without knowing the projection is not mirrored.
            return abs(trachea - spine) * mm_x
        case _:
            return None


def _annotation(spec: MeasurementSpec, contours: dict[str, np.ndarray]) -> dict[str, Any] | None:
    """Geometry for the app to draw, in source-image pixels.

    Only successful measurements can include annotations.
    """
    if spec.annotation_kind is None:
        return None
    match spec.name:
        case "cardiac_width":
            heart = contours.get("heart")
            if heart is None:
                return None
            y = float(np.median(heart[:, 1]))
            return {
                "kind": "hline",
                "points": [[float(heart[:, 0].min()), y], [float(heart[:, 0].max()), y]],
            }
        case "hemithorax_area_right" | "hemithorax_area_left":
            key = "lung_right" if spec.name.endswith("right") else "lung_left"
            contour = contours.get(key)
            return None if contour is None else {"kind": "polygon", "points": contour.tolist()}
        case _:
            return None


def resolve(  # noqa: PLR0913 — every argument is an independent gate input
    contours: dict[str, list[list[float]]],
    *,
    cxas: dict[str, float] | None = None,
    cxas_missing: frozenset[str] = frozenset(),
    view: str,
    scale_mode: str,
    pixel_spacing_mm: list[float] | None,
    qc_flags: frozenset[str] = frozenset(),
    unavailable_sources: frozenset[str] = frozenset(),
    abstained: bool = False,
    degenerate: frozenset[str] = frozenset(),
) -> list[dict[str, Any]]:
    """Resolve all twelve. Dependency order internally, catalog order on the way out.

    ``cxas_missing`` names the CXAS intermediates this study could not produce.
    Missing inputs are tracked separately from unavailable sources.

    ``unavailable_sources`` remains for the case where CXAS cannot run at all.
    """
    inter, missing = ({}, set()) if abstained else build_intermediates(contours, cxas)
    missing |= set(cxas_missing)
    parsed = {k: derived.as_contour(v) for k, v in contours.items() if v}

    # A degenerate contour poisons every intermediate derived from it, and the
    # gate reports on intermediates, not contours -- so propagate the name.
    degenerate_inter = set()
    for name, key in _CONTOUR_FOR.items():
        if key in degenerate:
            degenerate_inter.add(name)
            degenerate_inter |= {
                i
                for i, spec_i in (
                    ("cardiac_width_px", "heart"),
                    ("mediastinum_band", "lung_left"),
                    ("mediastinum_band", "lung_right"),
                    ("diaphragm_dome_left", "lung_left"),
                    ("diaphragm_dome_right", "lung_right"),
                )
                if spec_i == key
            }

    resolved: dict[str, dict[str, Any]] = {}
    for spec in resolution_order():
        context = GateContext(
            view=view,
            scale_mode=scale_mode,
            abstained=abstained,
            unavailable_sources=unavailable_sources,
            missing_intermediates=frozenset(missing),
            degenerate_intermediates=frozenset(degenerate_inter),
            qc_flags=qc_flags,
            resolved=resolved,
        )
        failure = evaluate(spec, context)
        if failure is not None:
            resolved[spec.name] = _fail(spec, failure.code, failure.failed_inputs)
            continue

        value = _compute(spec, inter, parsed, pixel_spacing_mm)
        if value is None or not np.isfinite(value):
            resolved[spec.name] = _fail(spec, ReasonCode.MEASURE_DEGENERATE_GEOMETRY)
            continue
        if not (spec.physio_min <= value <= spec.physio_max):
            # Out of physiological range means the geometry ran but the answer is
            # not one a chest can produce. Reporting it would be reporting a bug.
            resolved[spec.name] = _fail(spec, ReasonCode.MEASURE_OUT_OF_PHYSIO_RANGE)
            continue

        resolved[spec.name] = _record(
            spec,
            value=round(float(value), 4),
            reason_code=ReasonCode.OK.value,
            annotation=_annotation(spec, parsed),
        )

    return [resolved[spec.name] for spec in MEASUREMENTS]
