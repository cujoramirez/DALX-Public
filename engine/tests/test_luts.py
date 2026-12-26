"""The LUT chain. Its failures do not crash — they produce plausible wrong numbers.

Every assertion here exists because getting the corresponding detail wrong yields an
image that looks fine and measurements that are quietly incorrect.
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
import pydicom
import pytest

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO))
sys.path.insert(0, str(REPO / "engine/src"))
sys.path.insert(0, str(REPO / "engine/tests"))

from dalx_engine.ingest.luts import standardize  # noqa: E402
from dalx_engine.ingest.reader import decode_pixels, read_dataset  # noqa: E402
from golden.builders import _base, build  # noqa: E402

from contracts.python.reason_codes import ReasonCode  # noqa: E402


def _run(case: str, tmp_path: Path):
    ds = read_dataset(build(case, tmp_path / f"{case}.dcm"))
    return standardize(ds, decode_pixels(ds))


def test_output_is_float32_in_unit_range(tmp_path: Path) -> None:
    pixels, _ = _run("nominal", tmp_path)
    assert pixels.dtype == np.float32
    assert float(pixels.min()) >= 0.0
    assert float(pixels.max()) <= 1.0


def test_gradient_stays_monotonic(tmp_path: Path) -> None:
    """The synthetic input is a ramp; a correct chain leaves it one."""
    pixels, _ = _run("nominal", tmp_path)
    assert np.all(np.diff(pixels[0]) >= -1e-6)


def test_monochrome1_is_the_exact_complement_of_monochrome2(tmp_path: Path) -> None:
    """MONOCHROME1 means a low stored value renders white.

    If inversion is applied on the wrong side of the VOI stage, or twice, or not at
    all, this fails. The image would still look like a radiograph either way.
    """
    m1, _ = _run("lut_monochrome1", tmp_path)
    m2, _ = _run("lut_monochrome2", tmp_path)
    assert np.allclose(m1, 1.0 - m2, atol=1e-5)


def test_monochrome1_extremes(tmp_path: Path) -> None:
    m1, _ = _run("lut_monochrome1", tmp_path)
    assert float(m1[0, 0]) == pytest.approx(1.0, abs=1e-5)
    assert float(m1[0, -1]) == pytest.approx(0.0, abs=1e-5)


def _with_nonlinear_voi(photometric: str, tmp_path: Path, name: str):
    """A gamma-shaped VOI LUT. With a linear window, inverting before or after the
    VOI stage gives identical output — only a non-linear LUT can tell them apart."""
    ds = _base()
    ds.PhotometricInterpretation = photometric
    del ds.WindowCenter, ds.WindowWidth
    item = pydicom.Dataset()
    item.LUTDescriptor = [4096, 0, 16]
    curve = (np.linspace(0.0, 1.0, 4096) ** 2.5 * 65535).astype("<u2")
    item.LUTData = curve.tobytes()
    ds.VOILUTSequence = [item]
    path = tmp_path / name
    ds.save_as(path, enforce_file_format=True)
    loaded = pydicom.dcmread(path)
    return standardize(loaded, decode_pixels(loaded))[0]


def test_inversion_happens_after_the_voi_stage(tmp_path: Path) -> None:
    """The order test that actually discriminates.

    Inverting before the VOI LUT means the gamma curve is applied to the flipped
    values, giving a different shape entirely. Inverting after — the correct order,
    since the VOI LUT operates in modality-output space — yields exactly the
    complement of the MONOCHROME2 result. Getting this wrong produces a plausible
    radiograph with wrong contrast and no error anywhere.
    """
    m1 = _with_nonlinear_voi("MONOCHROME1", tmp_path, "g1.dcm")
    m2 = _with_nonlinear_voi("MONOCHROME2", tmp_path, "g2.dcm")

    assert np.allclose(m1, 1.0 - m2, atol=1e-5), "inversion is on the wrong side of VOI"

    # And prove the curve really is non-linear, or the assertion above is vacuous.
    mid = m2[0, m2.shape[1] // 2]
    assert not np.isclose(mid, 0.5, atol=0.05), "the VOI LUT was not applied"


def test_both_luts_present_raises_the_ambiguity_flag(tmp_path: Path) -> None:
    """The sequence wins silently inside pydicom. The fact that the file was
    ambiguous is worth surfacing to the operator regardless."""
    _, flags = _run("lut_both_present", tmp_path)
    assert ReasonCode.INGEST_LUT_AMBIGUOUS in {f.code for f in flags}


def test_window_only_raises_no_ambiguity_flag(tmp_path: Path) -> None:
    _, flags = _run("lut_window_only", tmp_path)
    assert ReasonCode.INGEST_LUT_AMBIGUOUS not in {f.code for f in flags}


def test_voi_sequence_alone_raises_no_ambiguity_flag(tmp_path: Path) -> None:
    _, flags = _run("lut_voi_sequence", tmp_path)
    assert ReasonCode.INGEST_LUT_AMBIGUOUS not in {f.code for f in flags}


def test_multi_window_uses_the_first_pair(tmp_path: Path) -> None:
    multi, _ = _run("lut_multi_window", tmp_path)
    single, _ = _run("lut_window_only", tmp_path)
    assert np.allclose(multi, single, atol=1e-5)


def test_bit_depth_mismatch_raises_a_flag(tmp_path: Path) -> None:
    _, flags = _run("bits_highbit_mismatch", tmp_path)
    assert ReasonCode.INGEST_BIT_DEPTH_UNEXPECTED in {f.code for f in flags}


def test_nominal_raises_no_bit_depth_flag(tmp_path: Path) -> None:
    _, flags = _run("nominal", tmp_path)
    assert ReasonCode.INGEST_BIT_DEPTH_UNEXPECTED not in {f.code for f in flags}


def test_constant_image_does_not_divide_by_zero(tmp_path: Path) -> None:
    """A flat image has zero range. Normalizing must not produce NaN."""
    ds = _base()
    ds.PixelData = np.full((64, 64), 2048, dtype=np.uint16).tobytes()
    path = tmp_path / "flat.dcm"
    ds.save_as(path, enforce_file_format=True)
    loaded = pydicom.dcmread(path)
    pixels, _ = standardize(loaded, decode_pixels(loaded))
    assert np.all(np.isfinite(pixels))
    assert pixels.dtype == np.float32


def test_a_malformed_lut_does_not_kill_the_pipeline(tmp_path: Path) -> None:
    """A broken VOI LUT must degrade to the un-windowed image, not raise."""
    ds = _base()
    item = pydicom.Dataset()
    item.LUTDescriptor = [4096, 0, 16]
    item.LUTData = b"\x00\x01"  # far too short for the descriptor
    ds.VOILUTSequence = [item]
    path = tmp_path / "badlut.dcm"
    ds.save_as(path, enforce_file_format=True)
    loaded = pydicom.dcmread(path)
    pixels, _ = standardize(loaded, decode_pixels(loaded))
    assert np.all(np.isfinite(pixels))


@pytest.mark.parametrize("case", ["bits_12_in_16", "bits_10_in_16", "bits_16_in_16", "bits_8_in_8"])
def test_every_bit_depth_normalizes_into_range(case: str, tmp_path: Path) -> None:
    pixels, _ = _run(case, tmp_path)
    assert float(pixels.min()) >= 0.0 and float(pixels.max()) <= 1.0
