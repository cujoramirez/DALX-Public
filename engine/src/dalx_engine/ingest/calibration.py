"""Prefer ImagerPixelSpacing, falling back to PixelSpacing. These tags can refer to
different planes. Scale here is a software convention, not a verified anatomical scale.

Research use only. Not for clinical use.
"""

from __future__ import annotations

from contracts.python.reason_codes import ReasonCode

from .types import QCFlagRecord, ScaleMode, TagFacts

# Row and column spacing differing by more than this is worth surfacing, but does
# not invalidate the study: the measurement engine can still use both axes.
ANISOTROPY_TOLERANCE = 0.01


def calibrate(
    facts: TagFacts,
) -> tuple[ScaleMode, list[float] | None, tuple[QCFlagRecord, ...]]:
    """Resolve scale mode and pixel spacing from tag facts."""
    spacing = facts.imager_spacing or facts.pixel_spacing

    # A zero, negative or absent spacing is not a spacing. Never let one through
    # into a millimetre measurement.
    if spacing is None or any(value <= 0 for value in spacing):
        return (
            "ratio_only",
            None,
            (QCFlagRecord(code=ReasonCode.CALIB_NO_PIXEL_SPACING, severity="warn"),),
        )

    row, column = spacing
    flags: list[QCFlagRecord] = []
    if abs(row - column) / max(row, column) > ANISOTROPY_TOLERANCE:
        flags.append(QCFlagRecord(code=ReasonCode.CALIB_SPACING_ANISOTROPIC, severity="warn"))
    return "absolute", [row, column], tuple(flags)
