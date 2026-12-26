# GENERATED — DO NOT EDIT
"""Reason code taxonomy. Frozen snapshot for the public release."""
from __future__ import annotations

from dataclasses import dataclass
from enum import StrEnum


class ReasonCode(StrEnum):
    ADMISSION_DECODE_FAILURE = "ADMISSION_DECODE_FAILURE"
    ADMISSION_MISSING_PIXEL_DATA = "ADMISSION_MISSING_PIXEL_DATA"
    ADMISSION_MULTIFRAME_UNSUPPORTED = "ADMISSION_MULTIFRAME_UNSUPPORTED"
    ADMISSION_NOT_CXR = "ADMISSION_NOT_CXR"
    ADMISSION_NOT_DICOM = "ADMISSION_NOT_DICOM"
    ADMISSION_PEDIATRIC = "ADMISSION_PEDIATRIC"
    ADMISSION_VIEW_LATERAL = "ADMISSION_VIEW_LATERAL"
    CALIB_NO_PIXEL_SPACING = "CALIB_NO_PIXEL_SPACING"
    CALIB_SPACING_ANISOTROPIC = "CALIB_SPACING_ANISOTROPIC"
    DETECT_LOW_CONFIDENCE_PRESENT = "DETECT_LOW_CONFIDENCE_PRESENT"
    INGEST_BIT_DEPTH_UNEXPECTED = "INGEST_BIT_DEPTH_UNEXPECTED"
    INGEST_LUT_AMBIGUOUS = "INGEST_LUT_AMBIGUOUS"
    INGEST_TRANSFER_SYNTAX_UNSUPPORTED = "INGEST_TRANSFER_SYNTAX_UNSUPPORTED"
    MEASURE_DEGENERATE_GEOMETRY = "MEASURE_DEGENERATE_GEOMETRY"
    MEASURE_OUT_OF_PHYSIO_RANGE = "MEASURE_OUT_OF_PHYSIO_RANGE"
    OK = "OK"
    PRECON_ANATOMY_MISSING = "PRECON_ANATOMY_MISSING"
    PRECON_INPUT_MEASUREMENT_INVALID = "PRECON_INPUT_MEASUREMENT_INVALID"
    PRECON_INSPIRATION_INADEQUATE = "PRECON_INSPIRATION_INADEQUATE"
    PRECON_ROTATION_EXCEEDS_LIMIT = "PRECON_ROTATION_EXCEEDS_LIMIT"
    PRECON_RUN_ABSTAINED = "PRECON_RUN_ABSTAINED"
    PRECON_SCALE_NOT_ABSOLUTE = "PRECON_SCALE_NOT_ABSOLUTE"
    PRECON_VIEW_NOT_PA = "PRECON_VIEW_NOT_PA"
    PRECON_VIEW_UNDETERMINED = "PRECON_VIEW_UNDETERMINED"
    QC_EXPOSURE_OUT_OF_RANGE = "QC_EXPOSURE_OUT_OF_RANGE"
    QC_INSPIRATION_INADEQUATE = "QC_INSPIRATION_INADEQUATE"
    QC_ROTATION_EXCESSIVE = "QC_ROTATION_EXCESSIVE"
    QC_TILT_EXCESSIVE = "QC_TILT_EXCESSIVE"
    REPORT_LM_UNAVAILABLE = "REPORT_LM_UNAVAILABLE"
    REPORT_TEMPLATE_ONLY = "REPORT_TEMPLATE_ONLY"
    REPORT_VALIDATOR_REJECTED = "REPORT_VALIDATOR_REJECTED"
    SEG_CONTOUR_DEGENERATE = "SEG_CONTOUR_DEGENERATE"
    SEG_DISAGREEMENT = "SEG_DISAGREEMENT"
    SEG_OUT_OF_BOUNDS = "SEG_OUT_OF_BOUNDS"
    SEG_STRUCTURE_NOT_FOUND = "SEG_STRUCTURE_NOT_FOUND"
    STAGE_CRASHED = "STAGE_CRASHED"
    STAGE_TIMEOUT = "STAGE_TIMEOUT"


@dataclass(frozen=True, slots=True)
class ReasonCodeMeta:
    scope: str
    implies_status: str | None
    layer: str
    display_en: str
    operator_action: str


REASON_CODE_METADATA: dict[ReasonCode, ReasonCodeMeta] = {
    ReasonCode.ADMISSION_DECODE_FAILURE: ReasonCodeMeta(scope="run", implies_status=None, layer="admission", display_en="Pixel data is present but could not be decoded.", operator_action="none"),
    ReasonCode.ADMISSION_MISSING_PIXEL_DATA: ReasonCodeMeta(scope="run", implies_status=None, layer="admission", display_en="The file contains no pixel data.", operator_action="none"),
    ReasonCode.ADMISSION_MULTIFRAME_UNSUPPORTED: ReasonCodeMeta(scope="run", implies_status=None, layer="admission", display_en="Multi-frame instances are not supported.", operator_action="none"),
    ReasonCode.ADMISSION_NOT_CXR: ReasonCodeMeta(scope="run", implies_status=None, layer="admission", display_en="This is not a chest radiograph.", operator_action="none"),
    ReasonCode.ADMISSION_NOT_DICOM: ReasonCodeMeta(scope="run", implies_status=None, layer="admission", display_en="This file is not a DICOM object.", operator_action="none"),
    ReasonCode.ADMISSION_PEDIATRIC: ReasonCodeMeta(scope="run", implies_status=None, layer="admission", display_en="Patient age is below the supported range.", operator_action="none"),
    ReasonCode.ADMISSION_VIEW_LATERAL: ReasonCodeMeta(scope="run", implies_status=None, layer="admission", display_en="Lateral projection is out of scope.", operator_action="reacquire"),
    ReasonCode.CALIB_NO_PIXEL_SPACING: ReasonCodeMeta(scope="qc_flag", implies_status=None, layer="calibration", display_en="No pixel spacing in the file; only ratios and angles can be reported.", operator_action="none"),
    ReasonCode.CALIB_SPACING_ANISOTROPIC: ReasonCodeMeta(scope="qc_flag", implies_status=None, layer="calibration", display_en="Row and column spacing differ beyond tolerance.", operator_action="none"),
    ReasonCode.DETECT_LOW_CONFIDENCE_PRESENT: ReasonCodeMeta(scope="qc_flag", implies_status=None, layer="detect", display_en="One or more regions were surfaced below the calibrated reporting threshold and are marked exploratory.", operator_action="none"),
    ReasonCode.INGEST_BIT_DEPTH_UNEXPECTED: ReasonCodeMeta(scope="qc_flag", implies_status=None, layer="ingest", display_en="Stored bit depth does not match the allocated container.", operator_action="none"),
    ReasonCode.INGEST_LUT_AMBIGUOUS: ReasonCodeMeta(scope="qc_flag", implies_status=None, layer="ingest", display_en="Both a VOI LUT sequence and window values are present; the LUT sequence was used.", operator_action="none"),
    ReasonCode.INGEST_TRANSFER_SYNTAX_UNSUPPORTED: ReasonCodeMeta(scope="qc_flag", implies_status=None, layer="ingest", display_en="Transfer syntax is not supported by the installed decoders.", operator_action="none"),
    ReasonCode.MEASURE_DEGENERATE_GEOMETRY: ReasonCodeMeta(scope="measurement", implies_status="unavailable", layer="measurement", display_en="Not reported: the geometry is degenerate.", operator_action="none"),
    ReasonCode.MEASURE_OUT_OF_PHYSIO_RANGE: ReasonCodeMeta(scope="measurement", implies_status="invalid", layer="measurement", display_en="Suppressed: the computed value falls outside the plausible range.", operator_action="accept"),
    ReasonCode.OK: ReasonCodeMeta(scope="measurement", implies_status="ok", layer="ok", display_en="Computed.", operator_action="none"),
    ReasonCode.PRECON_ANATOMY_MISSING: ReasonCodeMeta(scope="measurement", implies_status="unavailable", layer="precondition", display_en="Not reported: required anatomy was not segmented.", operator_action="none"),
    ReasonCode.PRECON_INPUT_MEASUREMENT_INVALID: ReasonCodeMeta(scope="measurement", implies_status="invalid", layer="precondition", display_en="Not reported: an input this measurement depends on is not valid.", operator_action="none"),
    ReasonCode.PRECON_INSPIRATION_INADEQUATE: ReasonCodeMeta(scope="measurement", implies_status="invalid", layer="precondition", display_en="Not reported: inspiration is too shallow for this measurement to be meaningful.", operator_action="reacquire"),
    ReasonCode.PRECON_ROTATION_EXCEEDS_LIMIT: ReasonCodeMeta(scope="measurement", implies_status="invalid", layer="precondition", display_en="Not reported: rotation exceeds the limit for this measurement.", operator_action="reacquire"),
    ReasonCode.PRECON_RUN_ABSTAINED: ReasonCodeMeta(scope="measurement", implies_status="unavailable", layer="precondition", display_en="Not computed: the study was not admitted for measurement.", operator_action="none"),
    ReasonCode.PRECON_SCALE_NOT_ABSOLUTE: ReasonCodeMeta(scope="measurement", implies_status="invalid", layer="precondition", display_en="Not reported in millimetres: the study has no pixel spacing.", operator_action="none"),
    ReasonCode.PRECON_VIEW_NOT_PA: ReasonCodeMeta(scope="measurement", implies_status="invalid", layer="precondition", display_en="Not reported: the projection is not PA.", operator_action="reacquire"),
    ReasonCode.PRECON_VIEW_UNDETERMINED: ReasonCodeMeta(scope="measurement", implies_status="invalid", layer="precondition", display_en="Not reported: the projection could not be determined from the study.", operator_action="accept"),
    ReasonCode.QC_EXPOSURE_OUT_OF_RANGE: ReasonCodeMeta(scope="qc_flag", implies_status=None, layer="qc", display_en="Image exposure falls outside the expected band.", operator_action="reacquire"),
    ReasonCode.QC_INSPIRATION_INADEQUATE: ReasonCodeMeta(scope="qc_flag", implies_status=None, layer="qc", display_en="Inspiration depth is shallow.", operator_action="reacquire"),
    ReasonCode.QC_ROTATION_EXCESSIVE: ReasonCodeMeta(scope="qc_flag", implies_status=None, layer="qc", display_en="The patient is rotated beyond the acceptable limit.", operator_action="reacquire"),
    ReasonCode.QC_TILT_EXCESSIVE: ReasonCodeMeta(scope="qc_flag", implies_status=None, layer="qc", display_en="The patient is tilted beyond the acceptable limit.", operator_action="reacquire"),
    ReasonCode.REPORT_LM_UNAVAILABLE: ReasonCodeMeta(scope="run", implies_status=None, layer="report", display_en="The report model was unavailable; the deterministic template was used.", operator_action="none"),
    ReasonCode.REPORT_TEMPLATE_ONLY: ReasonCodeMeta(scope="run", implies_status=None, layer="report", display_en="Report generated from the deterministic template.", operator_action="none"),
    ReasonCode.REPORT_VALIDATOR_REJECTED: ReasonCodeMeta(scope="run", implies_status=None, layer="report", display_en="Model output failed validation; the deterministic template was used.", operator_action="none"),
    ReasonCode.SEG_CONTOUR_DEGENERATE: ReasonCodeMeta(scope="measurement", implies_status="unavailable", layer="segmentation", display_en="The contour for this structure is self-intersecting or has zero area.", operator_action="none"),
    ReasonCode.SEG_DISAGREEMENT: ReasonCodeMeta(scope="qc_flag", implies_status=None, layer="segmentation", display_en="The two segmentation models disagree beyond the agreement threshold.", operator_action="none"),
    ReasonCode.SEG_OUT_OF_BOUNDS: ReasonCodeMeta(scope="qc_flag", implies_status=None, layer="segmentation", display_en="A contour extends beyond the image bounds.", operator_action="none"),
    ReasonCode.SEG_STRUCTURE_NOT_FOUND: ReasonCodeMeta(scope="measurement", implies_status="unavailable", layer="segmentation", display_en="A structure this measurement needs was not found.", operator_action="none"),
    ReasonCode.STAGE_CRASHED: ReasonCodeMeta(scope="measurement", implies_status="error", layer="system", display_en="Not reported: a pipeline stage failed.", operator_action="retry"),
    ReasonCode.STAGE_TIMEOUT: ReasonCodeMeta(scope="measurement", implies_status="error", layer="system", display_en="Not reported: a pipeline stage exceeded its time budget.", operator_action="retry"),
}
