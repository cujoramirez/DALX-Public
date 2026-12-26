"""Build synthetic DICOMs from deterministic 64 by 64 pixel ramps in temporary folders.

Research use only. Not for clinical use.
"""

from __future__ import annotations

from collections.abc import Callable
from pathlib import Path

import numpy as np
import pydicom
from pydicom.dataset import Dataset, FileMetaDataset
from pydicom.encaps import encapsulate
from pydicom.uid import (
    DeflatedExplicitVRLittleEndian,
    ExplicitVRBigEndian,
    ExplicitVRLittleEndian,
    ImplicitVRLittleEndian,
    JPEG2000Lossless,
    JPEGLosslessSV1,
    JPEGLSLossless,
    RLELossless,
)

Builder = Callable[[Dataset], None]

ROWS = COLS = 64
FIXED_UID = "1.2.826.0.1.3680043.8.498.11111111111111111111111111111111"
SOP_CLASS_DX = "1.2.840.10008.5.1.4.1.1.1.1"


def _gradient(bits: int = 12) -> np.ndarray:
    """Deterministic ramp. A known input is what makes a known expected output."""
    top = (1 << bits) - 1
    row = np.linspace(0, top, COLS, dtype=np.float64)
    return np.tile(row, (ROWS, 1)).astype(np.uint16)


def _base() -> Dataset:
    ds = Dataset()
    ds.file_meta = FileMetaDataset()
    ds.file_meta.MediaStorageSOPClassUID = SOP_CLASS_DX
    ds.file_meta.MediaStorageSOPInstanceUID = FIXED_UID
    ds.file_meta.TransferSyntaxUID = ExplicitVRLittleEndian
    ds.file_meta.ImplementationClassUID = "1.2.826.0.1.3680043.8.498.1"

    ds.SOPClassUID = SOP_CLASS_DX
    ds.SOPInstanceUID = FIXED_UID
    ds.StudyInstanceUID = FIXED_UID + ".1"
    ds.SeriesInstanceUID = FIXED_UID + ".2"
    ds.PatientID = "SYNTH"
    ds.PatientName = "Synthetic^Golden"
    ds.StudyDate = "20260101"
    ds.Modality = "DX"
    ds.BodyPartExamined = "CHEST"
    ds.ViewPosition = "PA"
    ds.PatientAge = "045Y"
    ds.SeriesDescription = "CHEST PA"

    ds.Rows, ds.Columns = ROWS, COLS
    ds.SamplesPerPixel = 1
    ds.PhotometricInterpretation = "MONOCHROME2"
    ds.BitsAllocated = 16
    ds.BitsStored = 12
    ds.HighBit = 11
    ds.PixelRepresentation = 0
    ds.ImagerPixelSpacing = [0.143, 0.143]
    ds.RescaleSlope = 1
    ds.RescaleIntercept = 0
    ds.WindowCenter = 2048
    ds.WindowWidth = 4096
    ds.PixelData = _gradient().tobytes()
    return ds


# ── mutation helpers ─────────────────────────────────────────────────────────


def _syntax(uid: str) -> Builder:
    def apply(ds: Dataset) -> None:
        ds.file_meta.TransferSyntaxUID = uid

    return apply


def _compressed(uid: str) -> Builder:
    """Encapsulate the pixel data so the transfer-syntax claim is truthful."""

    def apply(ds: Dataset) -> None:
        ds.compress(uid)

    return apply


def _del(*names: str) -> Builder:
    def apply(ds: Dataset) -> None:
        for name in names:
            if name in ds:
                delattr(ds, name)

    return apply


def _set(**kw: object) -> Builder:
    def apply(ds: Dataset) -> None:
        for key, value in kw.items():
            setattr(ds, key, value)

    return apply


def _chain(*builders: Builder) -> Builder:
    def apply(ds: Dataset) -> None:
        for builder in builders:
            builder(ds)

    return apply


def _lut_bytes(top: int, count: int = 4096) -> bytes:
    """LUTData is OW: little-endian uint16 bytes, not a list of ints."""
    return np.linspace(0, top, count, dtype="<u2").tobytes()


def _voi_lut_sequence(ds: Dataset) -> None:
    item = Dataset()
    item.LUTDescriptor = [4096, 0, 16]
    item.LUTExplanation = "synthetic linear"
    item.LUTData = _lut_bytes(65535)
    ds.VOILUTSequence = [item]


def _modality_lut_sequence(ds: Dataset) -> None:
    item = Dataset()
    item.LUTDescriptor = [4096, 0, 16]
    item.ModalityLUTType = "US"
    item.LUTData = _lut_bytes(4095)
    ds.ModalityLUTSequence = [item]
    for name in ("RescaleSlope", "RescaleIntercept"):
        if name in ds:
            delattr(ds, name)


def _declared_but_undecodable(uid: str) -> Builder:
    """Claim an encapsulated syntax and supply a codestream that is not one.

    Used for syntaxes pydicom can decode but not encode, and for ones it supports
    neither way. Both must surface as ADMISSION_DECODE_FAILURE rather than an
    exception escaping the reader.
    """

    def apply(ds: Dataset) -> None:
        ds.file_meta.TransferSyntaxUID = uid
        ds.PixelData = encapsulate([b"\xff\xd8not-a-real-codestream\xff\xd9"])
        ds["PixelData"].is_undefined_length = True

    return apply


def _eight_bit(ds: Dataset) -> None:
    ds.BitsAllocated = 8
    ds.BitsStored = 8
    ds.HighBit = 7
    ds.PixelData = (_gradient(8) >> 8).astype(np.uint8).tobytes()


def _truncate(ds: Dataset) -> None:
    ds.PixelData = ds.PixelData[: len(ds.PixelData) // 2]


CASES: dict[str, Builder] = {
    "nominal": lambda ds: None,
    # ── transfer syntax (11) ────────────────────────────────────────────────
    "syntax_implicit_vr_le": _syntax(ImplicitVRLittleEndian),
    "syntax_explicit_vr_le": _syntax(ExplicitVRLittleEndian),
    "syntax_explicit_vr_be": _syntax(ExplicitVRBigEndian),
    # pydicom 3 decodes JPEG Lossless but cannot encode it, so this cannot be
    # synthesized as a valid round trip. It is built as declared-but-undecodable,
    # which exercises the decode-failure path. Real JPEG-lossless coverage arrives
    # with an additional encoder.
    "syntax_jpeg_lossless_undecodable": _declared_but_undecodable(JPEGLosslessSV1),
    "syntax_jpeg_ls_lossless": _compressed(JPEGLSLossless),
    "syntax_jpeg2000_lossless": _compressed(JPEG2000Lossless),
    "syntax_rle": _compressed(RLELossless),
    "syntax_deflated": _syntax(DeflatedExplicitVRLittleEndian),
    "syntax_unsupported_jpeg_baseline": _declared_but_undecodable("1.2.840.10008.1.2.4.50"),
    "syntax_unsupported_jpeg_extended": _declared_but_undecodable("1.2.840.10008.1.2.4.51"),
    "syntax_unsupported_mpeg2": _declared_but_undecodable("1.2.840.10008.1.2.4.100"),
    # ── LUT chain (8) ───────────────────────────────────────────────────────
    "lut_modality_sequence": _modality_lut_sequence,
    "lut_rescale_only": _set(RescaleSlope=2, RescaleIntercept=-1024),
    "lut_voi_sequence": _chain(_del("WindowCenter", "WindowWidth"), _voi_lut_sequence),
    "lut_window_only": _set(WindowCenter=2048, WindowWidth=4096),
    # Window tags deliberately stay — this is the ambiguity case.
    "lut_both_present": _voi_lut_sequence,
    "lut_multi_window": _set(WindowCenter=[2048, 1024], WindowWidth=[4096, 2048]),
    "lut_monochrome1": _set(PhotometricInterpretation="MONOCHROME1"),
    "lut_monochrome2": _set(PhotometricInterpretation="MONOCHROME2"),
    # ── bit depth (8) ───────────────────────────────────────────────────────
    "bits_12_in_16": _set(BitsAllocated=16, BitsStored=12, HighBit=11),
    "bits_10_in_16": _set(BitsAllocated=16, BitsStored=10, HighBit=9),
    "bits_16_in_16": _set(BitsAllocated=16, BitsStored=16, HighBit=15),
    "bits_8_in_8": _eight_bit,
    "bits_signed": _set(PixelRepresentation=1),
    "bits_highbit_mismatch": _set(BitsAllocated=16, BitsStored=12, HighBit=15),
    "bits_stored_exceeds_allocated": _set(BitsAllocated=8, BitsStored=12, HighBit=11),
    "bits_padding_set": _set(PixelPaddingValue=0),
    # ── calibration (8) ─────────────────────────────────────────────────────
    "calib_both_spacings": _set(ImagerPixelSpacing=[0.143, 0.143], PixelSpacing=[0.2, 0.2]),
    "calib_imager_only": _del("PixelSpacing"),
    "calib_pixel_only": _chain(_del("ImagerPixelSpacing"), _set(PixelSpacing=[0.2, 0.2])),
    "calib_no_spacing": _del("ImagerPixelSpacing", "PixelSpacing"),
    "calib_anisotropic": _set(ImagerPixelSpacing=[0.143, 0.171]),
    "calib_zero": _set(ImagerPixelSpacing=[0.0, 0.0]),
    "calib_negative": _set(ImagerPixelSpacing=[-0.143, -0.143]),
    # DS cannot hold a non-numeric string, so a truly unparseable spacing is not
    # writable. These two are the realistic shapes of the same problem: a spacing
    # present in the header that cannot be read as a row/column pair.
    "calib_single_value": _set(ImagerPixelSpacing=[0.143]),
    "calib_empty": _set(ImagerPixelSpacing=[]),
    # ── admission (8) ───────────────────────────────────────────────────────
    "admit_not_cxr_modality": _set(Modality="CT"),
    "admit_not_cxr_bodypart": _set(BodyPartExamined="ABDOMEN"),
    "admit_pediatric": _set(PatientAge="008Y"),
    "admit_age_absent": _del("PatientAge", "PatientBirthDate"),
    "admit_bodypart_absent": _del("BodyPartExamined"),
    "admit_lateral": _chain(_set(ViewPosition="LATERAL"), _set(SeriesDescription="CHEST LAT")),
    "admit_multiframe": _set(NumberOfFrames=3),
    "admit_no_pixel_data": _del("PixelData"),
    # ── view resolution (5) ─────────────────────────────────────────────────
    "view_tag_ap": _set(ViewPosition="AP"),
    "view_from_series_description": _chain(
        _del("ViewPosition"), _set(SeriesDescription="CHEST AP UPRIGHT")
    ),
    "view_from_protocol_name": _chain(
        _del("ViewPosition"), _set(SeriesDescription="CHEST", ProtocolName="PA CHEST")
    ),
    "view_undetermined": _chain(_del("ViewPosition"), _set(SeriesDescription="CHEST")),
    # PORTABLE is deliberately not evidence of AP. See tag_qc.
    "view_portable_is_not_ap": _chain(
        _del("ViewPosition"), _set(SeriesDescription="PORTABLE CHEST")
    ),
    # ── malformed (6) ───────────────────────────────────────────────────────
    "malformed_truncated": _truncate,
    "malformed_length_mismatch": _set(Rows=128),
    "malformed_missing_rows": _del("Rows"),
    "malformed_missing_columns": _del("Columns"),
    "malformed_zero_dimension": _set(Rows=0),
    "malformed_empty_pixel_data": _set(PixelData=b""),
}


def build(case: str, path: Path) -> Path:
    """Write one case to path and return it.

    Always produces a real Part 10 file: 128-byte preamble then DICM. Without that
    the reader's magic check rejects every case before any of them is exercised.

    Well-formed cases go through the conforming writer. The deliberately malformed
    ones are written non-conformingly and given a preamble by hand — a file a
    conforming writer would refuse is exactly what a real scanner sometimes emits,
    and the point of those cases is that ingest survives them.
    """
    if case not in CASES:
        raise KeyError(f"unknown case {case!r}")
    ds = _base()
    CASES[case](ds)
    path.parent.mkdir(parents=True, exist_ok=True)

    try:
        ds.save_as(path, enforce_file_format=True)
    except Exception:  # noqa: BLE001 — malformed by design; fall back to raw bytes
        ds.save_as(path, enforce_file_format=False)
        body = path.read_bytes()
        if body[128:132] != b"DICM":
            path.write_bytes(b"\x00" * 128 + b"DICM" + body)
    return path


def build_all(directory: Path) -> dict[str, Path]:
    return {case: build(case, directory / f"{case}.dcm") for case in CASES}


def readable(path: Path) -> pydicom.Dataset:
    """Convenience for tests that only need the dataset."""
    return pydicom.dcmread(path, force=True)
