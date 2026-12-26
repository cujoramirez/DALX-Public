"""A small integration test covering the same JSON consumed by the Swift client."""
import json
import subprocess
import sys
from pathlib import Path

from contracts.python.measurements import MEASUREMENTS


def test_demo_json():
    script = Path(__file__).resolve().parents[2] / "demo.py"
    output = json.loads(subprocess.check_output([sys.executable, str(script), "--json"]))
    expected = {
        "baseline": (0.4, "OK"),
        "no-spacing": (0.4, "OK"),
        "no-ribs": (None, "SEG_STRUCTURE_NOT_FOUND"),
        "ap": (None, "PRECON_VIEW_NOT_PA"),
        "rotation": (None, "PRECON_ROTATION_EXCEEDS_LIMIT"),
        "abstain": (None, "PRECON_RUN_ABSTAINED"),
    }
    assert output.keys() == expected.keys()
    for name, rows in output.items():
        assert [r["name"] for r in rows] == [m.name for m in MEASUREMENTS]
        ratio = next(r for r in rows if r["name"] == "cardiothoracic_ratio")
        assert (ratio["value"], ratio["reason_code"]) == expected[name]
        for row in rows:
            assert (row["status"] == "ok") == (row["value"] is not None)
            assert (row["status"] == "ok") == (row["reason_code"] == "OK")
    assert all(r["value"] is None for r in output["abstain"])
    widths = {"cardiac_width", "thoracic_width_inner_rib"}
    for r in output["no-spacing"]:
        if r["name"] in widths:
            assert r["value"] is None
            assert r["reason_code"] == "PRECON_SCALE_NOT_ABSOLUTE"
