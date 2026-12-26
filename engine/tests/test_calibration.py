"""Scale mode. Choosing the wrong spacing is wrong by the magnification factor."""

from __future__ import annotations

import sys
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO))
sys.path.insert(0, str(REPO / "engine/src"))
sys.path.insert(0, str(REPO / "engine/tests"))

from dalx_engine.ingest.calibration import ANISOTROPY_TOLERANCE, calibrate  # noqa: E402
from dalx_engine.ingest.reader import read_dataset  # noqa: E402
from dalx_engine.ingest.tag_qc import extract  # noqa: E402
from golden.builders import build  # noqa: E402

from contracts.python.reason_codes import ReasonCode  # noqa: E402


def _cal(case: str, tmp_path: Path):
    return calibrate(extract(read_dataset(build(case, tmp_path / f"{case}.dcm"))))


def test_imager_spacing_wins_over_pixel_spacing(tmp_path: Path) -> None:
    """PixelSpacing is the detector plane, not the patient plane. Picking it would
    scale every millimetre measurement by the magnification factor."""
    mode, spacing, _ = _cal("calib_both_spacings", tmp_path)
    assert mode == "absolute"
    assert spacing == [0.143, 0.143]


def test_pixel_spacing_used_when_alone(tmp_path: Path) -> None:
    mode, spacing, _ = _cal("calib_pixel_only", tmp_path)
    assert (mode, spacing) == ("absolute", [0.2, 0.2])


def test_imager_only(tmp_path: Path) -> None:
    mode, spacing, flags = _cal("calib_imager_only", tmp_path)
    assert (mode, spacing, flags) == ("absolute", [0.143, 0.143], ())


def test_no_spacing_is_ratio_only_and_flagged(tmp_path: Path) -> None:
    mode, spacing, flags = _cal("calib_no_spacing", tmp_path)
    assert (mode, spacing) == ("ratio_only", None)
    assert ReasonCode.CALIB_NO_PIXEL_SPACING in {f.code for f in flags}


def test_anisotropic_stays_absolute_but_is_flagged(tmp_path: Path) -> None:
    """Anisotropy is worth surfacing but does not invalidate the study."""
    mode, spacing, flags = _cal("calib_anisotropic", tmp_path)
    assert mode == "absolute"
    assert spacing is not None
    assert ReasonCode.CALIB_SPACING_ANISOTROPIC in {f.code for f in flags}


@pytest.mark.parametrize(
    "case", ["calib_zero", "calib_negative", "calib_single_value", "calib_empty"]
)
def test_degenerate_spacing_falls_back_to_ratio_only(case: str, tmp_path: Path) -> None:
    """A zero, negative or unreadable spacing is not a spacing. Never trust one
    into a millimetre measurement."""
    mode, spacing, flags = _cal(case, tmp_path)
    assert (mode, spacing) == ("ratio_only", None)
    assert ReasonCode.CALIB_NO_PIXEL_SPACING in {f.code for f in flags}


def test_isotropic_spacing_raises_no_flag(tmp_path: Path) -> None:
    _, _, flags = _cal("nominal", tmp_path)
    assert flags == ()


def test_anisotropy_threshold_is_one_percent() -> None:
    assert pytest.approx(0.01) == ANISOTROPY_TOLERANCE
