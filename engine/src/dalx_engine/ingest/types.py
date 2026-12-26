"""Shared ingest types.

StandardizedImage is a frozen dataclass rather than a pydantic model: pydantic's
arbitrary_types_allowed disables validation on the array field anyway, so a fully-pydantic
version would pay the ceremony and get none of the benefit, while making a multi-megabyte
array awkward to carry. The array's dtype, rank and range are asserted at construction
instead. ImageMeta is pydantic because it holds real constraints and has to serialize onto
the contract's qc block.

"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Literal

import numpy as np
import numpy.typing as npt
from pydantic import BaseModel, ConfigDict, Field, model_validator

from contracts.python.reason_codes import REASON_CODE_METADATA, ReasonCode

View = Literal["PA", "AP", "LATERAL", "UNKNOWN"]
ViewSource = Literal["dicom_tag", "fallback_rule", "operator_asserted"]
ScaleMode = Literal["absolute", "ratio_only"]
Severity = Literal["info", "warn", "block"]

# A radiograph is a single-channel plane. Anything else is a decode bug upstream.
IMAGE_RANK = 2


class QCFlagRecord(BaseModel):
    """A qc_flag-scoped reason code with a severity."""

    model_config = ConfigDict(extra="forbid", frozen=True)

    code: ReasonCode
    severity: Severity

    @model_validator(mode="after")
    def _must_be_qc_scoped(self) -> QCFlagRecord:
        scope = REASON_CODE_METADATA[self.code].scope
        if scope != "qc_flag":
            raise ValueError(f"{self.code} is {scope}-scoped and cannot be a QC flag")
        return self


class ImageMeta(BaseModel):
    """Everything the pipeline learned about a study from its tags."""

    model_config = ConfigDict(extra="forbid", frozen=True)

    view: View
    view_source: ViewSource
    scale_mode: ScaleMode
    pixel_spacing_mm: list[float] | None = Field(default=None, min_length=2, max_length=2)
    photometric_original: str
    bits_stored: int = Field(ge=1, le=32)
    bits_allocated: int = Field(ge=1, le=64)
    transfer_syntax_uid: str
    qc_flags: list[QCFlagRecord]

    @model_validator(mode="after")
    def _scale_mode_agrees_with_spacing(self) -> ImageMeta:
        """A ratio_only study claiming a spacing is incoherent, and so is the reverse.

        Pairing the two is how a scale bug would first show up, so the model refuses
        to hold the combination at all.
        """
        if self.pixel_spacing_mm is not None:
            if any(s <= 0 for s in self.pixel_spacing_mm):
                raise ValueError("pixel spacing must be positive")
            if self.scale_mode != "absolute":
                raise ValueError("a pixel spacing implies scale_mode 'absolute'")
        elif self.scale_mode == "absolute":
            raise ValueError("scale_mode 'absolute' requires a pixel spacing")
        return self

    def to_qc_block(self, *, seg_agreement: dict[str, float | None]) -> dict[str, Any]:
        """Render onto the contract's qc block. No translation, by construction."""
        return {
            "view": self.view,
            "view_source": self.view_source,
            "scale_mode": self.scale_mode,
            "pixel_spacing_mm": self.pixel_spacing_mm,
            "flags": [{"code": f.code.value, "severity": f.severity} for f in self.qc_flags],
            "seg_agreement": seg_agreement,
        }


@dataclass(frozen=True, slots=True)
class StandardizedImage:
    """Normalized pixels plus the metadata that produced them."""

    pixels: npt.NDArray[np.float32]
    meta: ImageMeta

    def __post_init__(self) -> None:
        if self.pixels.dtype != np.float32:
            raise ValueError(f"pixels must be float32, got {self.pixels.dtype}")
        if self.pixels.ndim != IMAGE_RANK:
            raise ValueError(f"pixels must be two-dimensional, got shape {self.pixels.shape}")
        if self.pixels.size:
            lo, hi = float(self.pixels.min()), float(self.pixels.max())
            if lo < 0.0 or hi > 1.0:
                raise ValueError(f"pixels must lie in [0, 1], got [{lo}, {hi}]")


@dataclass(frozen=True, slots=True)
class TagFacts:
    """Everything tag_qc extracts before any pixel is touched."""

    view: View
    view_source: ViewSource
    modality: str | None
    body_part: str | None
    age_years: int | None
    number_of_frames: int
    photometric: str | None
    bits_stored: int | None
    bits_allocated: int | None
    transfer_syntax_uid: str | None
    imager_spacing: tuple[float, float] | None
    pixel_spacing: tuple[float, float] | None
    has_pixel_data: bool
    qc_flags: tuple[QCFlagRecord, ...]
