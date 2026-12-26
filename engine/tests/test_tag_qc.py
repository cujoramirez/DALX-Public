"""Tag facts and the deterministic view cascade. No learned component."""

from __future__ import annotations

import sys
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO))
sys.path.insert(0, str(REPO / "engine/src"))
sys.path.insert(0, str(REPO / "engine/tests"))

from dalx_engine.ingest.reader import read_dataset  # noqa: E402
from dalx_engine.ingest.tag_qc import extract, resolve_view  # noqa: E402
from golden.builders import CASES, build  # noqa: E402


def _ds(case: str, tmp_path: Path):
    return read_dataset(build(case, tmp_path / f"{case}.dcm"))


def test_view_from_the_tag(tmp_path: Path) -> None:
    assert resolve_view(_ds("nominal", tmp_path), None) == ("PA", "dicom_tag")


def test_view_tag_ap(tmp_path: Path) -> None:
    assert resolve_view(_ds("view_tag_ap", tmp_path), None) == ("AP", "dicom_tag")


def test_view_from_series_description(tmp_path: Path) -> None:
    assert resolve_view(_ds("view_from_series_description", tmp_path), None) == (
        "AP",
        "fallback_rule",
    )


def test_view_from_protocol_name(tmp_path: Path) -> None:
    assert resolve_view(_ds("view_from_protocol_name", tmp_path), None) == (
        "PA",
        "fallback_rule",
    )


def test_unresolvable_view_is_unknown(tmp_path: Path) -> None:
    assert resolve_view(_ds("view_undetermined", tmp_path), None) == (
        "UNKNOWN",
        "fallback_rule",
    )


def test_portable_is_not_evidence_of_ap(tmp_path: Path) -> None:
    """Deliberately declined. Portable films are usually AP, but 'usually' is the
    wrong standard: a wrong AP produces a CTR-suppressed-but-widths-valid result that
    looks authoritative, and an honest UNKNOWN does not."""
    view, _ = resolve_view(_ds("view_portable_is_not_ap", tmp_path), None)
    assert view == "UNKNOWN"


def test_lateral_resolves_from_description(tmp_path: Path) -> None:
    view, _source = resolve_view(_ds("admit_lateral", tmp_path), None)
    assert view == "LATERAL"


def test_operator_assertion_fills_an_absent_view(tmp_path: Path) -> None:
    assert resolve_view(_ds("view_undetermined", tmp_path), "AP") == (
        "AP",
        "operator_asserted",
    )


def test_operator_assertion_never_overrides_an_explicit_tag(tmp_path: Path) -> None:
    """Filling an absent view is in scope. Correcting a present one is not: 'I changed
    the metadata until it produced a number' is not defensible in a methods section."""
    assert resolve_view(_ds("nominal", tmp_path), "AP") == ("PA", "dicom_tag")


def test_operator_assertion_does_not_override_a_description_match(tmp_path: Path) -> None:
    assert resolve_view(_ds("view_from_series_description", tmp_path), "PA") == (
        "AP",
        "fallback_rule",
    )


def test_operator_assertion_rejects_lateral(tmp_path: Path) -> None:
    with pytest.raises(ValueError, match="PA or AP"):
        resolve_view(_ds("view_undetermined", tmp_path), "LATERAL")


def test_operator_assertion_rejects_nonsense(tmp_path: Path) -> None:
    with pytest.raises(ValueError):
        resolve_view(_ds("view_undetermined", tmp_path), "SIDEWAYS")


def test_age_parsed_from_patient_age(tmp_path: Path) -> None:
    assert extract(_ds("nominal", tmp_path)).age_years == 45


def test_absent_age_is_none_not_zero(tmp_path: Path) -> None:
    """None means unknown and admits. Zero would mean a newborn and abstain."""
    assert extract(_ds("admit_age_absent", tmp_path)).age_years is None


def test_pediatric_age_parsed(tmp_path: Path) -> None:
    assert extract(_ds("admit_pediatric", tmp_path)).age_years == 8


def test_spacings_extracted_separately(tmp_path: Path) -> None:
    facts = extract(_ds("calib_both_spacings", tmp_path))
    assert facts.imager_spacing == (0.143, 0.143)
    assert facts.pixel_spacing == (0.2, 0.2)


@pytest.mark.parametrize("case", ["calib_single_value", "calib_empty"])
def test_unusable_spacing_is_none(case: str, tmp_path: Path) -> None:
    assert extract(_ds(case, tmp_path)).imager_spacing is None


def test_multiframe_count(tmp_path: Path) -> None:
    assert extract(_ds("admit_multiframe", tmp_path)).number_of_frames == 3
    assert extract(_ds("nominal", tmp_path)).number_of_frames == 1


def test_missing_pixel_data_is_recorded(tmp_path: Path) -> None:
    assert extract(_ds("admit_no_pixel_data", tmp_path)).has_pixel_data is False
    assert extract(_ds("nominal", tmp_path)).has_pixel_data is True


def test_lut_flags_are_carried_through(tmp_path: Path) -> None:
    codes = {f.code.value for f in extract(_ds("lut_both_present", tmp_path)).qc_flags}
    assert "INGEST_LUT_AMBIGUOUS" in codes


@pytest.mark.parametrize("case", sorted(CASES))
def test_extract_never_raises(case: str, tmp_path: Path) -> None:
    """Tag extraction runs before admission decides anything, so it must survive
    every case including the deliberately malformed ones."""
    extract(_ds(case, tmp_path))


# ── age placeholders ────────────────────────────────


def test_zero_years_is_unknown_not_newborn() -> None:
    """Treat the zero-year placeholder as unknown."""
    from dalx_engine.ingest.tag_qc import _age_from_patient_age

    assert _age_from_patient_age("000Y") is None


def test_genuine_infant_ages_still_abstain() -> None:
    """A real newborn is recorded in days or weeks, never in zero years."""
    from dalx_engine.ingest.tag_qc import _age_from_patient_age

    assert _age_from_patient_age("003D") == 0
    assert _age_from_patient_age("002W") == 0
    assert _age_from_patient_age("006M") == 0
    assert _age_from_patient_age("011M") == 0


def test_ordinary_ages_are_unaffected() -> None:
    from dalx_engine.ingest.tag_qc import _age_from_patient_age

    assert _age_from_patient_age("045Y") == 45
    assert _age_from_patient_age("001Y") == 1
    assert _age_from_patient_age("017Y") == 17


def test_malformed_age_strings_are_unknown() -> None:
    """Malformed ages include a bare 'Y' and an empty string."""
    from dalx_engine.ingest.tag_qc import _age_from_patient_age

    for raw in ("Y", "", "abcd", "45Y", "0000Y", "045X"):
        assert _age_from_patient_age(raw) is None, f"{raw!r} should be unknown"
