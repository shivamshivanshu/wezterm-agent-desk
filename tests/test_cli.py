import json
import sys
import unittest
from pathlib import Path
from subprocess import run


class CliTest(unittest.TestCase):
    def test_diagnostics_only_looks_up_executables(self) -> None:
        helper = Path(__file__).resolve().parents[1] / "bin" / "desk"
        output = run([sys.executable, "-I", str(helper), "diagnostics",
                      json.dumps([sys.executable, str(helper / "absent")])], check=True, capture_output=True)
        self.assertEqual(json.loads(output.stdout), {"version": 1, "result": [True, False]})
