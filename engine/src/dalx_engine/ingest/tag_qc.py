"""Resolve view and quality flags from DICOM tags before reading pixels.

Research use only. Not for clinical use.
"""

from __future__ import annotations

import re
from datetime import datetime

import pydicom

from .luts import lut_flags
from .types import TagFacts, View, ViewSource

PA_PATTERN = re.compile(r"\bPA\b|POSTERO.?ANTERIOR", re.IGNORECASE)
AP_PATTERN = re.compile(r"\bAP\b|ANTERO.?POSTERIOR", re.IGNORECASE)
LATERAL_PATTERN = re.compile(r"\bLAT\b|LATERAL", re.IGNORECASE)

# PORTABLE and BEDSIDE are deliberately absent from AP_PATTERN. The inference is
# usually right — portable chest films are nearly always AP — but "usually right" is
# the wrong standard here. A wrongly inferred AP yields a CTR-suppressed-but-widths-
# valid result that reads as authoritative; an honest UNKNOWN does not.
DESCRIPTION_TAGS = ("SeriesDescription", "ProtocolName", "StudyDescription")

CXR_MODALITIES = frozenset({"DX", "CR", "DR"})
ADULT_AGE_YEARS = 18
ASSERTABLE_VIEWS = frozenset({"PA", "AP"})

_LATERAL_CODES = frozenset({"LATERAL", "LL", "RL"})
_AGE_STRING_LENGTH = 4
_DATE_STRING_LENGTH = 8
_DAYS_PER_YEAR = 365
_MONTHS_PER_YEAR = 12
_SPACING_PAIR = 2


def _normalize_view_tag(value: str) -> View | None:
    text = value.strip().upper()
    if text in _LATERAL_CODES:
        return "LATERAL"
    if text in {"PA", "AP"}:
        return text  # type: ignore[return-value]
    return None


def resolve_view(ds: pydicom.Dataset, asserted_view: str | None) -> tuple[View, ViewSource]:
    """ViewPosition, then the description cascade, then an assertion, then UNKNOWN.

    An operator assertion fills an absent view. It never overrides evidence already
    in the file, so it is consulted only after both tag sources have failed.
    """
    tagged = _normalize_view_tag(str(getattr(ds, "ViewPosition", "") or ""))
    if tagged is not None:
        return tagged, "dicom_tag"

    for tag in DESCRIPTION_TAGS:
        text = str(getattr(ds, tag, "") or "")
        if not text:
            continue
        if LATERAL_PATTERN.search(text):
            return "LATERAL", "fallback_rule"
        if PA_PATTERN.search(text):
            return "PA", "fallback_rule"
        if AP_PATTERN.search(text):
            return "AP", "fallback_rule"

    if asserted_view is not None:
        if asserted_view not in ASSERTABLE_VIEWS:
            raise ValueError(
                f"asserted_view must be PA or AP, got {asserted_view!r}; an operator "
                "may fill an absent projection, not declare a study out of scope"
            )
        return asserted_view, "operator_asserted"  # type: ignore[return-value]

    return "UNKNOWN", "fallback_rule"


def _age_from_patient_age(raw: str) -> int | None:
    """Parse the DICOM AS format: three digits then Y, M, W or D.

    Treat "000Y" as a possible placeholder. This convention can miss newborns.
    Ages under a year that are genuinely recorded as months, weeks or days still
    floor to 0 and abstain, which is correct.
    """
    if len(raw) != _AGE_STRING_LENGTH or not raw[:3].isdigit():
        return None
    value, unit = int(raw[:3]), raw[3].upper()
    if unit == "Y":
        return None if value == 0 else value
    if unit == "M":
        return value // _MONTHS_PER_YEAR
    # Weeks and days both floor to zero years, which is unambiguously paediatric.
    return 0 if unit in {"W", "D"} else None


def _age_from_dates(birth: str, study: str) -> int | None:
    if len(birth) != _DATE_STRING_LENGTH or len(study) != _DATE_STRING_LENGTH:
        return None
    try:
        born = datetime.strptime(birth, "%Y%m%d")
        scanned = datetime.strptime(study, "%Y%m%d")
    except ValueError:
        return None
    return max(0, (scanned - born).days // _DAYS_PER_YEAR)


def _age_years(ds: pydicom.Dataset) -> int | None:
    """Patient age in years, or None when the study does not say.

    None admits. Returning 0 for an absent tag would abstain on every de-identified
    study with a missing age.
    """
    from_tag = _age_from_patient_age(str(getattr(ds, "PatientAge", "") or "").strip())
    if from_tag is not None:
        return from_tag
    return _age_from_dates(
        str(getattr(ds, "PatientBirthDate", "") or "").strip(),
        str(getattr(ds, "StudyDate", "") or "").strip(),
    )


def _spacing(ds: pydicom.Dataset, name: str) -> tuple[float, float] | None:
    """A row/column pair, or None when the tag is absent or unusable as a pair."""
    value = getattr(ds, name, None)
    if value is None:
        return None
    try:
        if len(value) < _SPACING_PAIR:
            return None
        return (float(value[0]), float(value[1]))
    except (TypeError, ValueError, IndexError):
        return None


def extract(ds: pydicom.Dataset, asserted_view: str | None = None) -> TagFacts:
    """Every fact knowable from tags. Never decodes pixels."""
    view, view_source = resolve_view(ds, asserted_view)
    transfer_syntax = getattr(getattr(ds, "file_meta", None), "TransferSyntaxUID", None)

    return TagFacts(
        view=view,
        view_source=view_source,
        modality=str(getattr(ds, "Modality", "") or "") or None,
        body_part=str(getattr(ds, "BodyPartExamined", "") or "") or None,
        age_years=_age_years(ds),
        number_of_frames=int(getattr(ds, "NumberOfFrames", 1) or 1),
        photometric=str(getattr(ds, "PhotometricInterpretation", "") or "") or None,
        bits_stored=getattr(ds, "BitsStored", None),
        bits_allocated=getattr(ds, "BitsAllocated", None),
        transfer_syntax_uid=str(transfer_syntax) if transfer_syntax else None,
        imager_spacing=_spacing(ds, "ImagerPixelSpacing"),
        pixel_spacing=_spacing(ds, "PixelSpacing"),
        has_pixel_data="PixelData" in ds and bool(ds.PixelData),
        qc_flags=lut_flags(ds),
    )
