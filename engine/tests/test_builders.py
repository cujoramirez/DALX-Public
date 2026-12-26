"""Check the synthetic DICOM builders and the cases they exercise.

Research use only. Not for clinical use.
"""

from __future__ import annotations

import sys
from pathlib import Path

import pydicom
import pytest

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "engine/tests"))

from golden.builders import CASES, build  # noqa: E402

GROUPS = {
    "syntax_": 11,
    "lut_": 8,
    "bits_": 8,
    "calib_": 9,
    "admit_": 8,
    "view_": 5,
    "malformed_": 6,
}


def test_required_encoders_are_installed() -> None:
    """Require the codecs used by the synthetic compression tests."""
    from pydicom.pixels.encoders import (
        JPEG2000LosslessEncoder,
        JPEGLSLosslessEncoder,
        RLELosslessEncoder,
    )

    required = {
        "JPEG-LS Lossless": (JPEGLSLosslessEncoder, "pyjpegls"),
        "JPEG 2000 Lossless": (JPEG2000LosslessEncoder, "pylibjpeg-openjpeg"),
        "RLE Lossless": (RLELosslessEncoder, "pydicom (built in)"),
    }
    missing = [
        f"{name} — install {package}"
        for name, (encoder, package) in required.items()
        if not encoder.is_available
    ]
    assert not missing, "golden suite needs these encoders:\n  " + "\n  ".join(missing)


def test_suite_size_clears_the_dod() -> None:
    assert len(CASES) >= 50
    assert len(CASES) == 56


def test_every_case_is_a_part10_file(tmp_path: Path) -> None:
    """128-byte preamble then DICM. Without it the reader rejects the file before
    the property under test is ever reached."""
    for case in CASES:
        raw = build(case, tmp_path / f"{case}.dcm").read_bytes()
        assert raw[128:132] == b"DICM", f"{case} is not a Part 10 file"


def test_group_composition() -> None:
    """Every case belongs to a named group, and no group silently shrinks."""
    for prefix, expected in GROUPS.items():
        actual = sum(1 for c in CASES if c.startswith(prefix))
        assert actual == expected, f"{prefix}* has {actual}, expected {expected}"
    assert sum(GROUPS.values()) + 1 == len(CASES), "one ungrouped case: nominal"


@pytest.mark.parametrize("case", sorted(CASES))
def test_case_writes_a_nonempty_file(case: str, tmp_path: Path) -> None:
    out = build(case, tmp_path / f"{case}.dcm")
    assert out.exists() and out.stat().st_size > 0


@pytest.mark.parametrize("case", sorted(c for c in CASES if not c.startswith("malformed_")))
def test_wellformed_cases_parse(case: str, tmp_path: Path) -> None:
    ds = pydicom.dcmread(build(case, tmp_path / f"{case}.dcm"), force=True)
    assert ds.Modality


def test_monochrome1_case_is_actually_monochrome1(tmp_path: Path) -> None:
    ds = pydicom.dcmread(build("lut_monochrome1", tmp_path / "m1.dcm"))
    assert ds.PhotometricInterpretation == "MONOCHROME1"


def test_both_luts_case_carries_both(tmp_path: Path) -> None:
    """The silent-wrong-number case. Both must genuinely be present."""
    ds = pydicom.dcmread(build("lut_both_present", tmp_path / "b.dcm"))
    assert "VOILUTSequence" in ds
    assert "WindowCenter" in ds


def test_voi_sequence_case_has_no_window_tags(tmp_path: Path) -> None:
    ds = pydicom.dcmread(build("lut_voi_sequence", tmp_path / "v.dcm"))
    assert "VOILUTSequence" in ds
    assert "WindowCenter" not in ds


def test_no_spacing_case_has_neither_tag(tmp_path: Path) -> None:
    ds = pydicom.dcmread(build("calib_no_spacing", tmp_path / "n.dcm"))
    assert "ImagerPixelSpacing" not in ds
    assert "PixelSpacing" not in ds


@pytest.mark.parametrize(
    "case", ["syntax_jpeg_ls_lossless", "syntax_jpeg2000_lossless", "syntax_rle"]
)
def test_compressed_cases_round_trip(case: str, tmp_path: Path) -> None:
    """These three pydicom can genuinely encode, so the pixels must survive."""
    ds = pydicom.dcmread(build(case, tmp_path / f"{case}.dcm"))
    assert ds.pixel_array.shape == (64, 64)


def test_undecodable_cases_are_encapsulated_but_not_readable(tmp_path: Path) -> None:
    """pydicom 3 decodes JPEG Lossless but cannot encode it, so this case is built
    declared-but-undecodable."""
    ds = pydicom.dcmread(build("syntax_jpeg_lossless_undecodable", tmp_path / "j.dcm"))
    with pytest.raises(Exception):  # noqa: B017 — decoders raise a wide family
        _ = ds.pixel_array


def test_builders_are_deterministic(tmp_path: Path) -> None:
    """The suite is rebuilt every session; identical bytes or the checksums drift."""
    a = build("nominal", tmp_path / "a.dcm").read_bytes()
    b = build("nominal", tmp_path / "b.dcm").read_bytes()
    assert a == b


def test_unknown_case_name_raises() -> None:
    with pytest.raises(KeyError):
        build("no_such_case", Path("/tmp/x.dcm"))
