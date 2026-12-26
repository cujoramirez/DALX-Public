"""Regenerate only synthetic measurement records using the public demo."""
import json
from pathlib import Path
import sys

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent))
import demo

records = {}
for name in demo.CASES:
    records[name] = [{k: row[k] for k in ('name', 'status', 'unit', 'value', 'reason_code')}
                     for row in demo.run(name)]
(here/'DALX'/'Examples.json').write_text(json.dumps(records, indent=2, allow_nan=False)+'\n')
