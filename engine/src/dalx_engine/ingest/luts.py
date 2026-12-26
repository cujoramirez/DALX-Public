"""Modality LUT, then VOI LUT, then MONOCHROME1 inversion, then normalize.

Both LUT stages are EXCLUSIVE branches: when a sequence is present it wins and the
scalar attributes are ignored. Applying both is the classic silent-wrong-number bug.
pydicom's helpers already encode that precedence, so they are used rather than
reimplemented — but the both-present case is detected separately and flagged, because
the helper resolves it silently and the ambiguity is worth surfacing.

Inversion happens AFTER the VOI stage, because the VOI LUT operates in modality-output
space. Inverting first yields a plausible image with inverted contrast, no crash, and
every downstream measurement subtly wrong.

"""

from __future__ import annotations

import contextlib

import numpy as np
import numpy.typing as npt
import pydicom

# pydicom.pixels re-exports these but declares no __all__, so mypy --strict rejects
# the shorter path. This is where they are actually defined.
from pydicom.pixels.processing import apply_modality_lut, apply_voi_lut

from contracts.python.reason_codes import ReasonCode

from .types import QCFlagRecord

MONOCHROME1 = "MONOCHROME1"


def lut_flags(ds: pydicom.Dataset) -> tuple[QCFlagRecord, ...]:
    """Tag-level LUT and bit-depth observations. Never terminal."""
    flags: list[QCFlagRecord] = []

    voi_ambiguous = "VOILUTSequence" in ds and "WindowCenter" in ds
    modality_ambiguous = "ModalityLUTSequence" in ds and "RescaleSlope" in ds
    if voi_ambiguous or modality_ambiguous:
        flags.append(QCFlagRecord(code=ReasonCode.INGEST_LUT_AMBIGUOUS, severity="warn"))

    stored = getattr(ds, "BitsStored", None)
    allocated = getattr(ds, "BitsAllocated", None)
    high_bit = getattr(ds, "HighBit", None)
    if stored is not None and allocated is not None:
        inconsistent = stored > allocated or (high_bit is not None and high_bit != stored - 1)
        if inconsistent:
            flags.append(QCFlagRecord(code=ReasonCode.INGEST_BIT_DEPTH_UNEXPECTED, severity="warn"))

    return tuple(flags)


def standardize(
    ds: pydicom.Dataset, raw: np.ndarray
) -> tuple[npt.NDArray[np.float32], tuple[QCFlagRecord, ...]]:
    """Apply the chain in order and normalize to [0, 1] float32."""
    flags = lut_flags(ds)

    # 1. Modality LUT. pydicom prefers ModalityLUTSequence when present.
    try:
        values = apply_modality_lut(raw, ds)
    except Exception:  # noqa: BLE001 — degrade, never kill; see module docstring
        # A malformed modality LUT leaves the raw values, which are still measurable.
        # Abstaining on a bad LUT would discard a usable study.
        values = raw

    # 2. VOI LUT. pydicom prefers VOILUTSequence, and index 0 of a multi-window pair.
    #
    # A VOILUTSequence is a lookup table: the input indexes into it, so it must be
    # integer. apply_modality_lut returns float64 whenever RescaleSlope/Intercept are
    # present, and handing that float array to apply_voi_lut makes the lookup a silent
    # no-op — pydicom logs a warning and returns the input unchanged, leaving an
    # un-windowed image that looks entirely reasonable and is wrong.
    #
    # Windowing (WindowCenter/Width) is float arithmetic and needs no such cast.
    if "VOILUTSequence" in ds and np.issubdtype(np.asarray(values).dtype, np.floating):
        values = np.rint(values).astype(np.int32)

    # A broken window leaves an un-windowed but usable image, so suppression is the
    # intended behaviour rather than an oversight.
    with contextlib.suppress(Exception):
        values = apply_voi_lut(values, ds, index=0)

    # 3. Normalize before inverting, so the complement is exact.
    values = np.asarray(values, dtype=np.float64)
    low, high = float(values.min()), float(values.max())
    span = high - low
    values = np.zeros_like(values) if span <= 0 else (values - low) / span

    # 4. MONOCHROME1: a low stored value renders white.
    if getattr(ds, "PhotometricInterpretation", "") == MONOCHROME1:
        values = 1.0 - values

    return np.ascontiguousarray(values, dtype=np.float32), flags
