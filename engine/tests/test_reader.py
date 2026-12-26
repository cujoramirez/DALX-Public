"""reader turns a path into a dataset and an array, or a typed failure.

Every failure must leave as a ReadError carrying a ReasonCode. A raw pydicom
exception reaching the orchestrator would be a section 16 rule 2 violation.
"""

from __future__ import annotations

import sys
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO))
sys.path.insert(0, str(REPO / "engine/src"))
sys.path.insert(0, str(REPO / "engine/tests"))

from dalx_engine.ingest.reader import ReadError, decode_pixels, read_dataset  # noqa: E402
from golden.builders import CASES, build  # noqa: E402

from contracts.python.reason_codes import ReasonCode  # noqa: E402


def test_reads_a_nominal_study(tmp_path: Path) -> None:
    ds = read_dataset(build("nominal", tmp_path / "n.dcm"))
    assert ds.Modality == "DX"
    assert decode_pixels(ds).shape == (64, 64)


def test_not_a_dicom(tmp_path: Path) -> None:
    victim = tmp_path / "notes.txt"
    victim.write_text("hello", encoding="utf-8")
    with pytest.raises(ReadError) as excinfo:
        read_dataset(victim)
    assert excinfo.value.code is ReasonCode.ADMISSION_NOT_DICOM


def test_missing_file(tmp_path: Path) -> None:
    with pytest.raises(ReadError) as excinfo:
        read_dataset(tmp_path / "nope.dcm")
    assert excinfo.value.code is ReasonCode.ADMISSION_NOT_DICOM


def test_directory(tmp_path: Path) -> None:
    with pytest.raises(ReadError) as excinfo:
        read_dataset(tmp_path)
    assert excinfo.value.code is ReasonCode.ADMISSION_NOT_DICOM


def test_empty_file(tmp_path: Path) -> None:
    victim = tmp_path / "empty.dcm"
    victim.write_bytes(b"")
    with pytest.raises(ReadError) as excinfo:
        read_dataset(victim)
    assert excinfo.value.code is ReasonCode.ADMISSION_NOT_DICOM


def test_missing_pixel_data(tmp_path: Path) -> None:
    ds = read_dataset(build("admit_no_pixel_data", tmp_path / "p.dcm"))
    with pytest.raises(ReadError) as excinfo:
        decode_pixels(ds)
    assert excinfo.value.code is ReasonCode.ADMISSION_MISSING_PIXEL_DATA


@pytest.mark.parametrize(
    "case",
    [
        "malformed_truncated",
        "malformed_zero_dimension",
        "malformed_empty_pixel_data",
        "malformed_missing_rows",
        "malformed_missing_columns",
        "malformed_length_mismatch",
    ],
)
def test_malformed_pixels_are_typed_never_raw(case: str, tmp_path: Path) -> None:
    """A corrupt file is a typed abstain, never a raw pydicom exception."""
    ds = read_dataset(build(case, tmp_path / f"{case}.dcm"))
    with pytest.raises(ReadError) as excinfo:
        decode_pixels(ds)
    assert excinfo.value.code in {
        ReasonCode.ADMISSION_DECODE_FAILURE,
        ReasonCode.ADMISSION_MISSING_PIXEL_DATA,
    }


@pytest.mark.parametrize(
    "case",
    [
        "syntax_implicit_vr_le",
        "syntax_explicit_vr_le",
        "syntax_explicit_vr_be",
        "syntax_deflated",
        "syntax_jpeg_ls_lossless",
        "syntax_jpeg2000_lossless",
        "syntax_rle",
    ],
)
def test_supported_syntaxes_decode(case: str, tmp_path: Path) -> None:
    ds = read_dataset(build(case, tmp_path / f"{case}.dcm"))
    assert decode_pixels(ds).shape == (64, 64)


@pytest.mark.parametrize(
    "case",
    [
        "syntax_jpeg_lossless_undecodable",
        "syntax_unsupported_jpeg_baseline",
        "syntax_unsupported_jpeg_extended",
        "syntax_unsupported_mpeg2",
    ],
)
def test_undecodable_syntaxes_are_typed(case: str, tmp_path: Path) -> None:
    ds = read_dataset(build(case, tmp_path / f"{case}.dcm"))
    with pytest.raises(ReadError) as excinfo:
        decode_pixels(ds)
    assert excinfo.value.code is ReasonCode.ADMISSION_DECODE_FAILURE


@pytest.mark.parametrize("case", sorted(CASES))
def test_no_case_escapes_as_an_untyped_exception(case: str, tmp_path: Path) -> None:
    """The whole point of the module: every one of the 56 is typed or succeeds."""
    path = build(case, tmp_path / f"{case}.dcm")
    try:
        ds = read_dataset(path)
    except ReadError:
        return
    try:
        decode_pixels(ds)
    except ReadError:
        return
