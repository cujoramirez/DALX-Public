"""The admission gate. Terminal: an inadmissible study produces no measurements."""

from __future__ import annotations

import dataclasses
import sys
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO))
sys.path.insert(0, str(REPO / "engine/src"))
sys.path.insert(0, str(REPO / "engine/tests"))

from dalx_engine.ingest.admission import admit  # noqa: E402
from dalx_engine.ingest.reader import read_dataset  # noqa: E402
from dalx_engine.ingest.tag_qc import extract  # noqa: E402
from golden.builders import CASES, build  # noqa: E402

from contracts.python.reason_codes import ReasonCode  # noqa: E402


def _facts(case: str, tmp_path: Path):
    return extract(read_dataset(build(case, tmp_path / f"{case}.dcm")))


def _admit(case: str, tmp_path: Path) -> ReasonCode | None:
    return admit(_facts(case, tmp_path))


def test_nominal_is_admitted(tmp_path: Path) -> None:
    assert _admit("nominal", tmp_path) is None


@pytest.mark.parametrize(
    ("case", "code"),
    [
        ("admit_not_cxr_modality", ReasonCode.ADMISSION_NOT_CXR),
        ("admit_not_cxr_bodypart", ReasonCode.ADMISSION_NOT_CXR),
        ("admit_pediatric", ReasonCode.ADMISSION_PEDIATRIC),
        ("admit_multiframe", ReasonCode.ADMISSION_MULTIFRAME_UNSUPPORTED),
        ("admit_no_pixel_data", ReasonCode.ADMISSION_MISSING_PIXEL_DATA),
        ("admit_lateral", ReasonCode.ADMISSION_VIEW_LATERAL),
    ],
)
def test_each_code_fires(case: str, code: ReasonCode, tmp_path: Path) -> None:
    assert _admit(case, tmp_path) is code


def test_absent_age_admits(tmp_path: Path) -> None:
    """A missing age is unknown. Admission cannot establish adulthood."""
    assert _admit("admit_age_absent", tmp_path) is None


def test_absent_body_part_admits(tmp_path: Path) -> None:
    assert _admit("admit_bodypart_absent", tmp_path) is None


def test_undetermined_view_is_admitted_not_abstained(tmp_path: Path) -> None:
    """UNKNOWN reaches the measurement gate, where all twelve fail with
    PRECON_VIEW_UNDETERMINED. The image, contours and boxes still render — losing
    two thirds of the evidence because a tag was missing would be worse."""
    assert _admit("view_undetermined", tmp_path) is None


def test_ap_is_admitted(tmp_path: Path) -> None:
    """AP invalidates CTR at the measurement gate, not at admission."""
    assert _admit("view_tag_ap", tmp_path) is None


def test_gate_order_is_fixed(tmp_path: Path) -> None:
    """First failure wins, so the reported code does not depend on check order at
    runtime. A study that is both multiframe and paediatric reports multiframe."""
    facts = _facts("admit_multiframe", tmp_path)
    both = dataclasses.replace(facts, age_years=8)
    assert admit(both) is ReasonCode.ADMISSION_MULTIFRAME_UNSUPPORTED


def test_missing_pixel_data_outranks_everything(tmp_path: Path) -> None:
    facts = _facts("admit_no_pixel_data", tmp_path)
    worst = dataclasses.replace(facts, age_years=3, number_of_frames=7, modality="CT")
    assert admit(worst) is ReasonCode.ADMISSION_MISSING_PIXEL_DATA


@pytest.mark.parametrize("modality", ["DX", "CR", "DR", "dx", "cr"])
def test_radiographic_modalities_admit(modality: str, tmp_path: Path) -> None:
    facts = dataclasses.replace(_facts("nominal", tmp_path), modality=modality)
    assert admit(facts) is None


@pytest.mark.parametrize("body", ["CHEST", "THORAX", "LUNG", "chest pa"])
def test_chest_synonyms_admit(body: str, tmp_path: Path) -> None:
    facts = dataclasses.replace(_facts("nominal", tmp_path), body_part=body)
    assert admit(facts) is None


@pytest.mark.parametrize("case", sorted(CASES))
def test_admit_never_raises(case: str, tmp_path: Path) -> None:
    admit(_facts(case, tmp_path))
