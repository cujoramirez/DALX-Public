"""Ingest types validate what is worth validating and nothing else."""

from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
import pydantic
import pytest

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO))
sys.path.insert(0, str(REPO / "engine/src"))

from dalx_engine.ingest.types import ImageMeta, QCFlagRecord, StandardizedImage  # noqa: E402


def _meta(**over: object) -> ImageMeta:
    base: dict[str, object] = {
        "view": "PA",
        "view_source": "dicom_tag",
        "scale_mode": "absolute",
        "pixel_spacing_mm": [0.143, 0.143],
        "photometric_original": "MONOCHROME2",
        "bits_stored": 12,
        "bits_allocated": 16,
        "transfer_syntax_uid": "1.2.840.10008.1.2.1",
        "qc_flags": [],
    }
    return ImageMeta(**(base | over))  # type: ignore[arg-type]


def test_meta_accepts_the_nominal_case() -> None:
    assert _meta().view == "PA"


def test_meta_rejects_a_view_outside_the_contract() -> None:
    with pytest.raises(pydantic.ValidationError):
        _meta(view="OBLIQUE")


def test_meta_accepts_operator_asserted_source() -> None:
    """contracts 1.1.0 added this value."""
    assert _meta(view_source="operator_asserted").view_source == "operator_asserted"


def test_meta_rejects_non_positive_spacing() -> None:
    with pytest.raises(pydantic.ValidationError):
        _meta(pixel_spacing_mm=[0.0, 0.143])


def test_ratio_only_requires_null_spacing() -> None:
    """A ratio_only study claiming a spacing is incoherent."""
    with pytest.raises(pydantic.ValidationError):
        _meta(scale_mode="ratio_only", pixel_spacing_mm=[0.143, 0.143])


def test_absolute_requires_a_spacing() -> None:
    with pytest.raises(pydantic.ValidationError):
        _meta(scale_mode="absolute", pixel_spacing_mm=None)


def test_standardized_image_asserts_dtype_rank_and_range() -> None:
    StandardizedImage(pixels=np.zeros((4, 4), dtype=np.float32), meta=_meta())

    with pytest.raises(ValueError, match="float32"):
        StandardizedImage(pixels=np.zeros((4, 4), dtype=np.uint16), meta=_meta())
    with pytest.raises(ValueError, match="two-dimensional"):
        StandardizedImage(pixels=np.zeros((4, 4, 3), dtype=np.float32), meta=_meta())
    with pytest.raises(ValueError, match=r"\[0, 1\]"):
        StandardizedImage(pixels=np.full((4, 4), 2.0, dtype=np.float32), meta=_meta())


def test_qc_flag_record_only_accepts_qc_scoped_codes() -> None:
    QCFlagRecord(code="CALIB_NO_PIXEL_SPACING", severity="warn")  # type: ignore[arg-type]
    with pytest.raises(pydantic.ValidationError):
        QCFlagRecord(code="PRECON_VIEW_NOT_PA", severity="warn")  # type: ignore[arg-type]


def test_meta_serializes_onto_the_contract_qc_block() -> None:
    """ImageMeta must map onto qc without translation."""
    schema = json.loads((REPO / "contracts/qc-required.json").read_text(encoding="utf-8"))
    required = set(schema)
    produced = set(_meta().to_qc_block(seg_agreement={"lung_iou": None, "heart_iou": None}))
    assert required <= produced


def test_qc_block_renders_flags_as_the_contract_expects() -> None:
    meta = _meta(
        qc_flags=[QCFlagRecord(code="CALIB_SPACING_ANISOTROPIC", severity="warn")]  # type: ignore[arg-type]
    )
    block = meta.to_qc_block(seg_agreement={"lung_iou": None, "heart_iou": None})
    assert block["flags"] == [{"code": "CALIB_SPACING_ANISOTROPIC", "severity": "warn"}]
