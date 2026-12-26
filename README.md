# DALX · Chest X-ray measurement research

**When should a measurement stay blank?** If a scan lacks pixel spacing, DALX can still divide two widths measured in pixels. If the inner rib margin is missing, the ratio has no denominator. The viewer shows a reason in place of a number.

[Open the macOS project](macOS/DALX.xcodeproj) · [Watch the walkthrough](https://github.com/cujoramirez/DALX-Public/releases/download/v0.2.0/DALX-Walkthrough.mp4) · [Run the Python demo](#try-it) · [Meet the team](#contributors)

![The SwiftUI viewer displays synthetic ellipses, a 360-pixel line, a rectangular selection and a list of available and withheld measurements.](macOS/Preview/Viewer.png)

> **Research use only.** This software has no clinical validation. Do not use it for diagnosis or patient care. Use synthetic examples in issues and pull requests.

## Why synthetic contours?

A contour is an outline. The team’s original prototype used models to trace structures on chest X-rays. For this public demo, we draw three ellipses from equations and supply a few landmarks as numbers. No outline here was traced from a patient image.

**Open code and access to medical images have different rules.** The [PhysioNet license for VinDr-CXR](https://physionet.org/content/vindr-cxr/view-license/1.0.0/) restricts sharing access to the dataset. Removing patient names does not grant permission to redistribute scans. The MIT license in this repository covers the code. Researchers who need the radiographs can [request their own access through PhysioNet](https://physionet.org/content/vindr-cxr/1.0.0/).

We also leave out study-level outputs, patient-derived contours, real image overlays and model weights. That makes it possible to run the examples offline without credentials. **The geometry is deliberately simple** so that you can check the arithmetic by hand. All six cases use the same drawing. Each varies the information available to the measurement engine, such as scale, projection or a quality flag.

The examples test geometry, missing inputs and how the interface communicates uncertainty. They cannot tell you how accurately a model would segment a real radiograph.

## Run the macOS viewer

Use a Mac with Xcode 26 or newer. The deployment target is macOS 14. The viewer needs no Python installation, server, dataset or model download.

```sh
git clone https://github.com/cujoramirez/DALX-Public.git
cd DALX-Public
open macOS/DALX.xcodeproj
```

Select **DALX → My Mac** and press **⌘R**. The first case opens automatically.

1. Select the ruler in the toolbar and drag across the central ellipse. Its widest span is 360 source pixels. The dashed rectangle measures an area in square pixels.
2. Choose **02 No spacing**. The heart width is withheld in millimetres, but the ratio remains 0.4. Choose **03 Missing ribs** and the ratio disappears too.
3. Toggle the contour outlines, change zoom or select a split layout. Click a pane to focus it. The blue border identifies which pane the sidebar and export button follow.
4. Use the share button to preview or save a two-page PDF. It contains all 12 results and the synthetic contours. Manual marks are temporary and stay out of the report.

![A split view comparing the baseline with missing pixel spacing. The blue border marks the active pane.](macOS/Preview/Comparison.png)

### What runs where

```mermaid
flowchart TD
    A["Python demo · six synthetic cases"] --> B["Geometry and precondition checks"]
    B --> C["Examples.json · 12 records per case"]
    C --> D["Swift results decoder"]
    E["Generated grayscale grid and ellipses"] --> F["In-memory DICOM dataset"]
    F --> G["Swift DICOM parser and renderer"]
    D --> H["SwiftUI viewer"]
    G --> H
    H --> I["PDF preview and export"]
```

The app renders a synthetic DICOM pixel buffer in memory. It reads precomputed measurement records from [Examples.json](macOS/DALX/Examples.json). You can inspect [how the cases are built](macOS/DALX/DemoCases.swift) and [how the app selects them](macOS/DALX/Viewer/ViewModels/ViewerViewModel.swift). Manual measurements and overlay switches change the display. They do not rerun segmentation or recompute the saved results.

Run `bash macOS/test.sh` from the repository root on macOS to check all six cases, contour visibility and PDF exports. After installing the Python dependencies below, run `python macOS/generate_cases.py` to regenerate the records and `git diff --exit-code macOS/DALX/Examples.json` to check for drift.

## How DALX decides whether to report a ratio

The cardiothoracic ratio compares the width of the heart with the width inside the ribs. In this example, both widths use the same horizontal pixel scale. The engine checks whether it has the geometry it needs before it considers units.

```mermaid
flowchart TD
    A["Synthetic heart contour + rib landmarks"] --> B{"Both widths available?"}
    B -->|No| C["Withhold ratio<br/>Report the missing input"]
    B -->|Yes| D{"Projection and quality checks pass?"}
    D -->|No| E["Withhold ratio<br/>Report the failed check"]
    D -->|Yes| F{"Pixel spacing available?"}
    F -->|Yes| G["108 mm / 270 mm<br/>Ratio = 0.4"]
    F -->|No| H["360 px / 900 px<br/>Ratio = 0.4, widths in mm withheld"]
```

The diagram follows the demo cases. The [full resolver](engine/src/dalx_engine/measure/geometry.py) also handles degenerate geometry, failed dependencies and range checks. It always uses the inner rib margin for the denominator. Substituting a narrower lung contour would inflate the ratio.

## Try it

Use Python 3.12 on macOS or Linux. If you already have the repository, start at the virtual environment step from its root.

```sh
git clone https://github.com/cujoramirez/DALX-Public.git
cd DALX-Public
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

### Trace a missing measurement

In [the demo](demo.py), `no-ribs` removes the rib landmark and marks the corresponding width as missing. The engine still reports the heart width. The first record in the JSON explains exactly why it withheld the ratio.

```json
{
  "name": "cardiothoracic_ratio",
  "value": null,
  "unit": "ratio",
  "status": "unavailable",
  "reason_code": "SEG_STRUCTURE_NOT_FOUND",
  "reason_detail": {
    "failed_inputs": ["thoracic_width_inner_rib_px"]
  },
  "annotation": null
}
```

Compare that with `python demo.py --case no-spacing --json`. Both component widths have reason code `PRECON_SCALE_NOT_ABSOLUTE`. The [dependency check](engine/src/dalx_engine/measure/preconditions.py) lets the ratio use the underlying pixel geometry because only the unit conversion failed.

### Read the output in Swift

With a Swift toolchain installed, pipe the JSON directly to the [example client](examples/ReadMeasurements.swift).

```sh
python demo.py --json | swift examples/ReadMeasurements.swift
```

The client checks for 12 distinct records and verifies that values, statuses and reason codes agree. A missing ratio appears as `withheld` with its reason. Displaying zero would turn missing information into a measurement.

For example, the client prints these lines for the two missing-input cases.

```text
no-ribs: withheld (SEG_STRUCTURE_NOT_FOUND)
no-spacing: ratio 0.4
```

## Measurement catalog

Each run returns 12 records. Right and left measurements each have their own record.

| Geometric quantity | Records | Unit |
|---|---:|---|
| Cardiothoracic ratio | 1 | Ratio |
| Heart, inner rib and mediastinal widths | 3 | mm |
| Right and left costophrenic angles | 2 | Degrees |
| Left-to-right lung area ratio | 1 | Ratio |
| Tracheal deviation | 1 | mm |
| Right and left diaphragm dome heights | 2 | mm |
| Right and left hemithorax areas | 2 | mm² |

**Why does the baseline return two nulls?** The synthetic lungs are ellipses. Both dome heights fall outside the catalog bounds, so the engine returns `MEASURE_OUT_OF_PHYSIO_RANGE` for them. The other ten records still carry values. Run `python demo.py --case baseline --json` to inspect each one.

## How the engine works

1. The [catalog](contracts/measurements.json) defines the inputs, units and dependencies of each measurement.
2. The [precondition checks](engine/src/dalx_engine/measure/preconditions.py) evaluate dependencies first. They distinguish missing scale from missing geometry.
3. The [geometry resolver](engine/src/dalx_engine/measure/geometry.py) computes eligible values and emits every record in catalog order. Each failed check produces a null value and a reason code.
4. The [property tests](engine/tests/test_preconditions.py) vary the projection, scale, available sources, contours and abstention state. The [demo test](engine/tests/test_demo.py) checks the six cases above.

The [DICOM reader](engine/src/dalx_engine/ingest) has a separate test path. [Fixture builders](engine/tests/golden/builders.py) generate 64 × 64 pixel ramps in temporary directories to exercise metadata, compression and decoding failures. The geometry demo starts after segmentation and does not run the reader.

### What the tests cover

| Test | What it checks |
|---|---|
| [Constructed shapes](engine/tests/test_measure_derived.py) | Geometry agrees with known areas and angles. |
| [Measurement dependencies](engine/tests/test_preconditions.py) | A failed check cannot leave a number in the result. |
| [DICOM builders](engine/tests/test_builders.py) | 56 generated cases exercise file formats, missing tags and malformed inputs. |
| [End-to-end demo](engine/tests/test_demo.py) | All six cases produce the expected ratios and reason codes in JSON. |

## Scope and limits

We built the original DALX prototype as a five-person team at Apple Developer Academy @ BINUS. The public edition includes the viewer, DICOM processing, measurement logic and synthetic tests. The model pipeline, local inference server and external file import are outside this edition.

Missing age tags can pass the research admission checks. Pixel spacing can refer to the detector plane. Catalog limits are software guardrails.

## SwiftUI viewer example

The [viewer example](examples/Viewer) combines four original team contributions on a blank canvas. Drag in any direction to draw a rectangle. Hide the area label or the entire region. The starting rectangle spans 180 × 100 synthetic pixels, so its area is 18,000 px². The example has no image loader or model dependency.

On macOS with the SwiftUI SDK, run these commands from the repository root.

```sh
swiftc examples/Viewer/*.swift -o /tmp/dalx-viewer
/tmp/dalx-viewer
```

## Contributors

The original app was a team effort. These links point to examples of each person’s work in this edition. Several files have multiple authors.

| Team member | Selected contributions |
|---|---|
| [Gading Aditya Perdana](https://github.com/cujoramirez) | ML lead, [measurement engine](engine/src/dalx_engine/measure), [synthetic cases](macOS/DALX/DemoCases.swift) and public integration |
| [Carolyn Santana](https://github.com/olynsn15) | [DICOM parsing](macOS/DALX/Viewer/Services/DICOMParser.swift), [image sidebar](macOS/DALX/Viewer/Views/ImageSidebarView.swift) and [PDF export](macOS/DALX/Viewer/Services/PDFExportService.swift) |
| [Haikal Izzanour](https://github.com/HaikalIZ) | [Findings parsing](macOS/DALX/Viewer/Services/FindingsParserService.swift), [layer state](macOS/DALX/Viewer/Services/LayerManager.swift) and visibility controls |
| [Teo Apriyandi](https://github.com/TeoApr) | [Canvas interactions](macOS/DALX/Viewer/Views/ImageCanvasView.swift), [region geometry](macOS/DALX/Viewer/Models/ROIRectangle.swift), trackpad gestures and split views |
| [Rosamond Patricia Selamat Lie](https://github.com/rosamondlie) | [Segmentation overlays](macOS/DALX/Viewer/Views/SegmentationOverlayView.swift), [checkbox controls](macOS/DALX/Viewer/Views/Components/CheckboxToggleStyle.swift) and viewer integration |

[MIT license](LICENSE) · Dependencies retain their own licenses.
