"""Run the DALX measurement engine on mathematical shapes. No files or models needed."""
import argparse
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "engine" / "src"))
from dalx_engine.measure.geometry import resolve

CASES = {
    "baseline": {},
    "no-spacing": {"scale_mode": "ratio_only", "pixel_spacing_mm": None},
    "no-ribs": {"cxas_missing": frozenset({"inner_rib_margin", "thoracic_width_inner_rib_px"})},
    "ap": {"view": "AP"},
    "rotation": {"qc_flags": frozenset({"QC_ROTATION_EXCESSIVE"})},
    "abstain": {"abstained": True},
}


def ellipse(x, y, rx, ry):
    return [[x + rx * math.cos(i * math.tau / 64), y + ry * math.sin(i * math.tau / 64)]
            for i in range(64)]


def run(case):
    contours = {"heart": ellipse(800, 1230, 180, 340),
                "lung_right": ellipse(380, 980, 240, 690),
                "lung_left": ellipse(1140, 995, 220, 670)}
    landmarks = {"inner_rib_margin": 900, "trachea_axis": 755, "spine_midline": 760}
    if case == "no-ribs":
        del landmarks["inner_rib_margin"]
    params = {"view": "PA", "scale_mode": "absolute", "pixel_spacing_mm": [0.3, 0.3]}
    params.update(CASES[case])
    return resolve(contours, cxas=landmarks, **params)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--case", choices=CASES)
    parser.add_argument("--json", action="store_true", help="Show all twelve records per case")
    args = parser.parse_args()
    output = {case: run(case) for case in ([args.case] if args.case else CASES)}
    if args.json:
        print(json.dumps(output, indent=2, allow_nan=False))
        return
    print("DALX  /  synthetic geometry only  /  research use only\n")
    print(f"{'Scenario':14} {'Heart (mm)':>11} {'Ribs (mm)':>10} {'Ratio':>8}   Ratio reason")
    for case, rows in output.items():
        index = {r["name"]: r for r in rows}
        def display(name):
            value = index[name]["value"]
            return "null" if value is None else str(value)
        ratio = "cardiothoracic_ratio"
        print(f"{case:14} {display('cardiac_width'):>11} {display('thoracic_width_inner_rib'):>10} "
              f"{display(ratio):>8}   {index[ratio]['reason_code']}")


if __name__ == "__main__":
    main()
