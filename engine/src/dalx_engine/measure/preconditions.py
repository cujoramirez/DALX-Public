"""Check each measurement before computing it. A missing scale prevents reporting
widths in millimetres but still permits a ratio of two widths in the same pixel space.

Research use only. Not for clinical use.
"""

from __future__ import annotations

import json
from dataclasses import dataclass, field
from functools import lru_cache
from pathlib import Path
from typing import Any

from contracts.python.measurements import MEASUREMENTS, MeasurementSpec
from contracts.python.reason_codes import ReasonCode

# Resolve the catalog independently of the working directory.
_CATALOG = Path(__file__).resolve().parents[4] / "contracts" / "measurements.json"


@lru_cache(maxsize=1)
def _intermediates() -> dict[str, dict[str, Any]]:
    return dict(json.loads(_CATALOG.read_text())["intermediates"])


def source_of(intermediate: str) -> str:
    """Which model ultimately produces an intermediate: hybridgnet, cxas, or derived."""
    entry = _intermediates()[intermediate]
    if entry["source"] != "derived":
        return str(entry["source"])
    parents = entry["derives_from"]
    return source_of(parents[0]) if parents else "derived"


def _spec_by_name(name: str) -> MeasurementSpec:
    return next(m for m in MEASUREMENTS if m.name == name)


@lru_cache(maxsize=1)
def resolution_order() -> tuple[MeasurementSpec, ...]:
    """Topological order: a measurement is resolved only after its dependencies.

    Catalog order will not do — cardiothoracic_ratio is listed first but depends on
    cardiac_width and thoracic_width_inner_rib, which come later. The catalog's
    acyclicity is asserted in test_measurements_catalog.py, so this terminates.
    """
    ordered: list[MeasurementSpec] = []
    placed: set[str] = set()

    def visit(spec: MeasurementSpec) -> None:
        if spec.name in placed:
            return
        for dep in spec.depends_on:
            visit(_spec_by_name(dep))
        placed.add(spec.name)
        ordered.append(spec)

    for spec in MEASUREMENTS:
        visit(spec)
    return tuple(ordered)


def dependency_blocks(dep_record: dict[str, Any], dependent: MeasurementSpec) -> bool:
    """Does a failed dependency actually block its dependent?

    Usually yes. The exception is PRECON_SCALE_NOT_ABSOLUTE, which is a failure of
    *unit conversion*, not of geometry: the underlying pixel-space quantity is fine,
    only its expression in millimetres is unavailable. A scale-free dependent — a
    ratio or an angle — is therefore unaffected.
    """
    if dep_record["status"] == "ok":
        return False
    scale_only = (
        dep_record["reason_code"] == ReasonCode.PRECON_SCALE_NOT_ABSOLUTE.value
        and dependent.requires_scale == "any"
    )
    return not scale_only


@dataclass(frozen=True)
class GateContext:
    """Everything the gate needs to know about one run.

    The resolver fills in dependencies as it walks the catalog.
    """

    view: str
    scale_mode: str
    abstained: bool = False
    stage_error: ReasonCode | None = None
    stage_error_scope: frozenset[str] = frozenset()
    unavailable_sources: frozenset[str] = frozenset()
    missing_intermediates: frozenset[str] = frozenset()
    degenerate_intermediates: frozenset[str] = frozenset()
    qc_flags: frozenset[str] = frozenset()
    resolved: dict[str, dict[str, Any]] = field(default_factory=dict)


@dataclass(frozen=True)
class GateFailure:
    code: ReasonCode
    failed_inputs: tuple[str, ...] = ()


def evaluate(spec: MeasurementSpec, context: GateContext) -> GateFailure | None:  # noqa: PLR0911
    """Return the first failing precondition, or None if all pass.

    The return count is the point: each early return is exactly one rank of the
    precedence table in ``contracts/measurements.json``, in order. Collapsing them
    into a loop would hide the ordering that determines which reason code a
    measurement reports.

    Physiological range is NOT checked here — it needs the computed value, so the
    caller applies it after geometry. Everything upstream of a value is here.
    """
    if context.abstained:
        return GateFailure(ReasonCode.PRECON_RUN_ABSTAINED)

    if context.stage_error is not None and spec.name in context.stage_error_scope:
        return GateFailure(context.stage_error)

    degenerate = tuple(sorted(set(spec.requires_intermediates) & context.degenerate_intermediates))
    if degenerate:
        return GateFailure(ReasonCode.SEG_CONTOUR_DEGENERATE, degenerate)

    missing = tuple(sorted(set(spec.requires_intermediates) & context.missing_intermediates))
    if missing:
        return GateFailure(ReasonCode.SEG_STRUCTURE_NOT_FOUND, missing)

    from_dead_source = tuple(
        sorted(
            i for i in spec.requires_intermediates if source_of(i) in context.unavailable_sources
        )
    )
    if from_dead_source:
        return GateFailure(ReasonCode.PRECON_ANATOMY_MISSING, from_dead_source)

    if context.view not in spec.requires_view:
        # An undetermined view is not the same claim as a wrong one. Saying "the
        # projection is not PA" when the study simply does not record a projection
        # asserts more than the evidence supports.
        if context.view == "UNKNOWN":
            return GateFailure(ReasonCode.PRECON_VIEW_UNDETERMINED)
        return GateFailure(ReasonCode.PRECON_VIEW_NOT_PA)

    if spec.requires_scale == "absolute" and context.scale_mode != "absolute":
        return GateFailure(ReasonCode.PRECON_SCALE_NOT_ABSOLUTE)

    gates = {c.value for c in spec.requires_qc_clear}
    for gate, code in (
        ("QC_ROTATION_EXCESSIVE", ReasonCode.PRECON_ROTATION_EXCEEDS_LIMIT),
        ("QC_INSPIRATION_INADEQUATE", ReasonCode.PRECON_INSPIRATION_INADEQUATE),
    ):
        if gate in context.qc_flags and gate in gates:
            return GateFailure(code)

    broken = sorted(d for d in spec.depends_on if dependency_blocks(context.resolved[d], spec))
    if broken:
        # failed_inputs names intermediates, not measurements. See the spec, section 5.
        inputs = tuple(sorted({i for d in broken for i in _spec_by_name(d).requires_intermediates}))
        return GateFailure(ReasonCode.PRECON_INPUT_MEASUREMENT_INVALID, inputs)

    return None
