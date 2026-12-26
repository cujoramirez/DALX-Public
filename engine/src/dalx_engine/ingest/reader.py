"""Read a DICOM file and translate decoding failures into typed reason codes.

Research use only. Not for clinical use.
"""

from __future__ import annotations

from pathlib import Path

import numpy as np
import pydicom

from contracts.python.reason_codes import ReasonCode

from .types import IMAGE_RANK

DICOM_PREAMBLE_BYTES = 128
DICOM_MAGIC = b"DICM"
DICOM_HEADER_BYTES = DICOM_PREAMBLE_BYTES + len(DICOM_MAGIC)


class ReadError(Exception):
    """A typed read failure. `code` is the abstain reason to report."""

    def __init__(self, code: ReasonCode, detail: str = "") -> None:
        super().__init__(f"{code.value}: {detail}" if detail else code.value)
        self.code = code


def read_dataset(path: Path) -> pydicom.Dataset:
    """Read and parse. Anything that is not a parseable DICOM is NOT_DICOM."""
    try:
        raw = path.read_bytes()
    except (OSError, ValueError) as exc:
        raise ReadError(ReasonCode.ADMISSION_NOT_DICOM, str(exc)) from exc

    if len(raw) < DICOM_HEADER_BYTES:
        raise ReadError(ReasonCode.ADMISSION_NOT_DICOM, "shorter than a DICOM header")
    if raw[DICOM_PREAMBLE_BYTES:DICOM_HEADER_BYTES] != DICOM_MAGIC:
        raise ReadError(ReasonCode.ADMISSION_NOT_DICOM, "no DICM magic")

    try:
        return pydicom.dcmread(path, force=True)
    # Deliberately wide: pydicom raises a large exception family on malformed input.
    # BLE001 does not fire because this re-raises rather than swallowing.
    except Exception as exc:
        raise ReadError(ReasonCode.ADMISSION_NOT_DICOM, str(exc)) from exc


def decode_pixels(ds: pydicom.Dataset) -> np.ndarray:
    """Decode pixel data to an array, or raise a typed failure.

    Dimension checks run before decoding so a zero-row study is rejected without
    asking a codec to make sense of it.
    """
    if "PixelData" not in ds or not ds.PixelData:
        raise ReadError(ReasonCode.ADMISSION_MISSING_PIXEL_DATA)

    rows = getattr(ds, "Rows", 0) or 0
    columns = getattr(ds, "Columns", 0) or 0
    if rows <= 0 or columns <= 0:
        raise ReadError(ReasonCode.ADMISSION_DECODE_FAILURE, f"bad dimensions {rows}x{columns}")

    try:
        array = ds.pixel_array
    # Deliberately wide: each codec plugin raises its own exception family.
    except Exception as exc:
        raise ReadError(ReasonCode.ADMISSION_DECODE_FAILURE, str(exc)) from exc

    if array.ndim != IMAGE_RANK:
        raise ReadError(
            ReasonCode.ADMISSION_DECODE_FAILURE, f"expected 2-D, got shape {array.shape}"
        )
    return np.asarray(array)
