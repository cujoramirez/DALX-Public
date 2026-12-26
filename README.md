# DALX · Measurement engine

What happens when a chest radiograph has no pixel spacing? DALX withholds the two widths in millimetres. It can still divide one pixel width by the other. If the inner rib margin is missing, it withholds the ratio too.

This research release shows how DALX makes those decisions for 12 geometric measurements. Run six synthetic cases in Python and read the results in Swift. The demo uses ellipses and landmarks generated in memory. It needs no image files, model downloads or network access after installation.

> **Research use only.** DALX has no clinical validation. Do not use it for diagnosis or patient care. Keep all examples and issue reports synthetic.

## Try it

Use Python 3.12 from the repository root on macOS or Linux.

```sh
python3.12 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python demo.py
```

The synthetic heart spans 360 pixels and the inner rib width spans 900. With 0.3 mm per pixel, the two widths are 108 and 270 mm. The common scale cancels in the ratio.

| Case | Heart width (mm) | Inner rib width (mm) | Ratio | Ratio reason |
|---|---:|---:|---:|---|
| Baseline | 108 | 270 | 0.4 | `OK` |
| No spacing | null | null | 0.4 | `OK` |
| Missing rib margin | 108 | null | null | `SEG_STRUCTURE_NOT_FOUND` |
| AP projection | 108 | 270 | null | `PRECON_VIEW_NOT_PA` |
| Excessive rotation flag | 108 | 270 | null | `PRECON_ROTATION_EXCEEDS_LIMIT` |
| Entire run withheld | null | null | null | `PRECON_RUN_ABSTAINED` |

Inspect all 12 records for a single case, then run the tests.

```sh
python demo.py --case no-ribs --json
python -m pytest -q
```

### Read the output in Swift

With a Swift toolchain installed, pipe the JSON directly to the [example client](examples/ReadMeasurements.swift).

```sh
python demo.py --json | swift examples/ReadMeasurements.swift
```

The client checks for 12 distinct records and verifies that values, statuses and reason codes agree. A missing ratio appears as `withheld` with its reason. Displaying zero would turn missing information into a measurement.

## How the engine works

1. The [catalog](contracts/measurements.json) defines the inputs, units and dependencies of each measurement.
2. The [precondition checks](engine/src/dalx_engine/measure/preconditions.py) evaluate dependencies first. They distinguish missing scale from missing geometry.
3. The [geometry resolver](engine/src/dalx_engine/measure/geometry.py) computes eligible values and emits every record in catalog order. Each failed check produces a null value and a reason code.
4. The [property tests](engine/tests/test_preconditions.py) vary the projection, scale, available sources, contours and abstention state. The [demo test](engine/tests/test_demo.py) checks the six cases above.

The [DICOM reader](engine/src/dalx_engine/ingest) has a separate test path. [Fixture builders](engine/tests/golden/builders.py) generate 64 × 64 pixel ramps in temporary directories to exercise metadata, compression and decoding failures. The geometry demo starts after segmentation and does not run the reader.

## Scope and limits

This is a standalone extract from a five-person Apple Developer Academy @ BINUS project. The full macOS prototype includes learned models and a SwiftUI interface. This release includes the deterministic Python measurement and ingestion code, frozen contract definitions, synthetic tests and a standalone Swift example. It contains no trained models or study data.

The demo supplies quality flags and landmarks directly. It cannot establish segmentation accuracy, estimate model performance or verify clinical reliability. Missing age tags can pass the admission checks. Pixel spacing can refer to the detector plane. Catalog limits are software guardrails.

Gading Aditya Perdana led machine learning on DALX. The original project team also included Teo Apriyandi, Haikal Izzanour, Rosamond Patricia Selamat Lie and Carolyn Santana. The public extract has its own history.

[MIT license](LICENSE) · Dependencies retain their own licenses.
