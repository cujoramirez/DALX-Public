"""Apply the research admission policy. Missing age or body-part tags pass this gate.
Missing age can therefore let an unsupported pediatric study through.

Research use only. Not for clinical use.
"""

from __future__ import annotations

from contracts.python.reason_codes import ReasonCode

from .tag_qc import ADULT_AGE_YEARS, CXR_MODALITIES
from .types import TagFacts

CHEST_TOKENS = ("CHEST", "THORAX", "LUNG")
SINGLE_FRAME = 1


def admit(facts: TagFacts) -> ReasonCode | None:  # noqa: PLR0911 — one return per gate rank
    """Return an ADMISSION_* code to abstain, or None to proceed.

    Order is fixed and cheap-first: tag checks reject a non-CXR before anything pays
    for decompression. First failure wins, so the reported code is stable rather than
    depending on which check happened to run.

    The return count is the point. Each early return is exactly one rank of that
    order, in sequence; folding them into a loop would hide the ordering that decides
    which code a study reports.
    """
    if not facts.has_pixel_data:
        return ReasonCode.ADMISSION_MISSING_PIXEL_DATA

    if facts.number_of_frames != SINGLE_FRAME:
        return ReasonCode.ADMISSION_MULTIFRAME_UNSUPPORTED

    if facts.modality is not None and facts.modality.upper() not in CXR_MODALITIES:
        return ReasonCode.ADMISSION_NOT_CXR

    if facts.body_part is not None:
        body = facts.body_part.upper()
        if not any(token in body for token in CHEST_TOKENS):
            return ReasonCode.ADMISSION_NOT_CXR

    if facts.age_years is not None and facts.age_years < ADULT_AGE_YEARS:
        return ReasonCode.ADMISSION_PEDIATRIC

    # UNKNOWN is deliberately NOT an abstain. It reaches the measurement gate, where
    # all twelve fail with PRECON_VIEW_UNDETERMINED — but the image, contours and
    # detected regions still render. Losing two thirds of the evidence because a tag
    # was missing would be the worse trade.
    if facts.view == "LATERAL":
        return ReasonCode.ADMISSION_VIEW_LATERAL

    return None
