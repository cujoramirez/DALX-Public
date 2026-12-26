# DALX · Measurement engine

What happens when a chest radiograph has no pixel spacing? DALX withholds the two widths in millimetres. It can still divide one pixel width by the other. If the inner rib margin is missing, it withholds the ratio too.

This research release shows how DALX makes those decisions for 12 geometric measurements. Run six synthetic cases in Python and read the results in Swift. The demo uses ellipses and landmarks generated in memory. It needs no image files, model downloads or network access after installation.

> **Research use only.** DALX has no clinical validation. Do not use it for diagnosis or patient care. Keep all examples and issue reports synthetic.

[Run the demo](#try-it) · [Explore the 12 measurements](#measurement-catalog) · [Read the Swift client](examples/ReadMeasurements.swift) · [See the tests](engine/tests)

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

This is a standalone extract from a five-person Apple Developer Academy @ BINUS project. The full macOS prototype includes learned models and a SwiftUI interface. This release includes the deterministic Python measurement and ingestion code, frozen contract definitions, synthetic tests and a standalone Swift example. It contains no trained models or study data.

The demo supplies quality flags and landmarks directly. It cannot establish segmentation accuracy, estimate model performance or verify clinical reliability. Missing age tags can pass the admission checks. Pixel spacing can refer to the detector plane. Catalog limits are software guardrails.

## SwiftUI viewer example

The [viewer example](examples/Viewer) combines four original team contributions on a blank canvas. Drag in any direction to draw a rectangle. Hide the area label or the entire region. The starting rectangle spans 180 × 100 synthetic pixels, so its area is 18,000 px². The example has no image loader or model dependency.

On macOS with the SwiftUI SDK, run these commands from the repository root.

```sh
swiftc examples/Viewer/*.swift -o /tmp/dalx-viewer
/tmp/dalx-viewer
```

## Contributors

| Team member | Work included in this repository |
|---|---|
| [Gading Aditya Perdana](https://github.com/cujoramirez) | ML lead, [measurement engine](engine/src/dalx_engine/measure), synthetic demo and viewer integration |
| [Carolyn Santana](https://github.com/olynsn15) | [SwiftUI layer visibility row](examples/Viewer/LayerRow.swift) |
| [Haikal Izzanour](https://github.com/HaikalIZ) | [Parent-controlled visibility and toggle callback](examples/Viewer/LayerRow.swift) |
| [Teo Apriyandi](https://github.com/TeoApr) | [Region bounds and area calculation](examples/Viewer/ROIRectangle.swift) |
| [Rosamond Patricia Selamat Lie](https://github.com/rosamondlie) | [Checkbox style for overlay controls](examples/Viewer/CheckboxToggleStyle.swift) |

The maintainer imported these Swift components from the Academy project with original author credits. The standalone demo connects them to synthetic geometry. The full app remains separate.

[MIT license](LICENSE) · Dependencies retain their own licenses.
