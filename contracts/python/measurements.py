# GENERATED — DO NOT EDIT
"""Measurement catalog and precondition table. Frozen snapshot for the public release."""
from __future__ import annotations

from dataclasses import dataclass

from .reason_codes import ReasonCode


@dataclass(frozen=True, slots=True)
class MeasurementSpec:
    name: str
    unit: str
    requires_scale: str
    requires_view: tuple[str, ...]
    requires_intermediates: tuple[str, ...]
    requires_qc_clear: tuple[ReasonCode, ...]
    depends_on: tuple[str, ...]
    physio_min: float
    physio_max: float
    annotation_kind: str | None


MEASUREMENTS: tuple[MeasurementSpec, ...] = (
    MeasurementSpec(
        name="cardiothoracic_ratio",
        unit="ratio",
        requires_scale="any",
        requires_view=('PA',),
        requires_intermediates=('cardiac_width_px', 'thoracic_width_inner_rib_px'),
        requires_qc_clear=(ReasonCode.QC_ROTATION_EXCESSIVE, ReasonCode.QC_INSPIRATION_INADEQUATE,),
        depends_on=('cardiac_width', 'thoracic_width_inner_rib'),
        physio_min=0.25,
        physio_max=0.85,
        annotation_kind="hline",
    ),
    MeasurementSpec(
        name="cardiac_width",
        unit="mm",
        requires_scale="absolute",
        requires_view=('PA', 'AP'),
        requires_intermediates=('cardiac_width_px',),
        requires_qc_clear=(),
        depends_on=(),
        physio_min=60.0,
        physio_max=250.0,
        annotation_kind="hline",
    ),
    MeasurementSpec(
        name="thoracic_width_inner_rib",
        unit="mm",
        requires_scale="absolute",
        requires_view=('PA', 'AP'),
        requires_intermediates=('thoracic_width_inner_rib_px',),
        requires_qc_clear=(),
        depends_on=(),
        physio_min=150.0,
        physio_max=450.0,
        annotation_kind="hline",
    ),
    MeasurementSpec(
        name="mediastinal_width",
        unit="mm",
        requires_scale="absolute",
        requires_view=('PA',),
        requires_intermediates=('mediastinum_band',),
        requires_qc_clear=(ReasonCode.QC_ROTATION_EXCESSIVE,),
        depends_on=(),
        physio_min=20.0,
        physio_max=150.0,
        annotation_kind="hline",
    ),
    MeasurementSpec(
        name="cp_angle_right",
        unit="deg",
        requires_scale="any",
        requires_view=('PA', 'AP'),
        requires_intermediates=('lung_contour_right',),
        requires_qc_clear=(),
        depends_on=(),
        physio_min=5.0,
        physio_max=120.0,
        annotation_kind="angle",
    ),
    MeasurementSpec(
        name="cp_angle_left",
        unit="deg",
        requires_scale="any",
        requires_view=('PA', 'AP'),
        requires_intermediates=('lung_contour_left',),
        requires_qc_clear=(),
        depends_on=(),
        physio_min=5.0,
        physio_max=120.0,
        annotation_kind="angle",
    ),
    MeasurementSpec(
        name="lung_area_ratio_lr",
        unit="ratio",
        requires_scale="any",
        requires_view=('PA',),
        requires_intermediates=('lung_contour_left', 'lung_contour_right'),
        requires_qc_clear=(ReasonCode.QC_ROTATION_EXCESSIVE,),
        depends_on=(),
        physio_min=0.4,
        physio_max=2.5,
        annotation_kind=None,
    ),
    MeasurementSpec(
        name="tracheal_deviation",
        unit="mm",
        requires_scale="absolute",
        requires_view=('PA',),
        requires_intermediates=('trachea_axis', 'spine_midline'),
        requires_qc_clear=(ReasonCode.QC_ROTATION_EXCESSIVE,),
        depends_on=(),
        physio_min=-60.0,
        physio_max=60.0,
        annotation_kind="polyline",
    ),
    MeasurementSpec(
        name="diaphragm_dome_height_right",
        unit="mm",
        requires_scale="absolute",
        requires_view=('PA', 'AP'),
        requires_intermediates=('diaphragm_dome_right', 'lung_contour_right'),
        requires_qc_clear=(ReasonCode.QC_INSPIRATION_INADEQUATE,),
        depends_on=(),
        physio_min=0.0,
        physio_max=80.0,
        annotation_kind="polyline",
    ),
    MeasurementSpec(
        name="diaphragm_dome_height_left",
        unit="mm",
        requires_scale="absolute",
        requires_view=('PA', 'AP'),
        requires_intermediates=('diaphragm_dome_left', 'lung_contour_left'),
        requires_qc_clear=(ReasonCode.QC_INSPIRATION_INADEQUATE,),
        depends_on=(),
        physio_min=0.0,
        physio_max=80.0,
        annotation_kind="polyline",
    ),
    MeasurementSpec(
        name="hemithorax_area_right",
        unit="mm2",
        requires_scale="absolute",
        requires_view=('PA', 'AP'),
        requires_intermediates=('lung_contour_right',),
        requires_qc_clear=(),
        depends_on=(),
        physio_min=5000.0,
        physio_max=60000.0,
        annotation_kind=None,
    ),
    MeasurementSpec(
        name="hemithorax_area_left",
        unit="mm2",
        requires_scale="absolute",
        requires_view=('PA', 'AP'),
        requires_intermediates=('lung_contour_left',),
        requires_qc_clear=(),
        depends_on=(),
        physio_min=5000.0,
        physio_max=60000.0,
        annotation_kind=None,
    ),
)

MEASUREMENT_NAMES: tuple[str, ...] = tuple(m.name for m in MEASUREMENTS)
MEASUREMENTS_BY_NAME: dict[str, MeasurementSpec] = {m.name: m for m in MEASUREMENTS}

# First match wins. See the spec, Task 3 precedence table.
PRECEDENCE: tuple[ReasonCode, ...] = (
    ReasonCode.PRECON_RUN_ABSTAINED,
    ReasonCode.STAGE_CRASHED,
    ReasonCode.STAGE_TIMEOUT,
    ReasonCode.SEG_CONTOUR_DEGENERATE,
    ReasonCode.SEG_STRUCTURE_NOT_FOUND,
    ReasonCode.PRECON_ANATOMY_MISSING,
    ReasonCode.PRECON_VIEW_UNDETERMINED,
    ReasonCode.PRECON_VIEW_NOT_PA,
    ReasonCode.PRECON_SCALE_NOT_ABSOLUTE,
    ReasonCode.PRECON_ROTATION_EXCEEDS_LIMIT,
    ReasonCode.PRECON_INSPIRATION_INADEQUATE,
    ReasonCode.PRECON_INPUT_MEASUREMENT_INVALID,
    ReasonCode.MEASURE_DEGENERATE_GEOMETRY,
    ReasonCode.MEASURE_OUT_OF_PHYSIO_RANGE,
)
