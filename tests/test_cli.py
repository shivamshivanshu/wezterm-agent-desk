import ast
import json
import sys
import unittest
from pathlib import Path
from subprocess import run

HELPER = Path(__file__).resolve().parents[1] / "bin" / "desk"


class CliTest(unittest.TestCase):
    def test_older_python_reports_errors_before_loading_desk(self) -> None:
        ast.parse(HELPER.read_text(), feature_version=(3, 9))
        bootstrap = ("import runpy, sys; sys.version_info = (3, 13); sys.argv.pop(0); "
                     "runpy.run_path(sys.argv[0], run_name='__main__')")
        for command in ("diagnostics", "preview", "history"):
            with self.subTest(command=command):
                output = run([sys.executable, "-I", "-c", bootstrap, str(HELPER), command, "[]"],
                             input="", capture_output=True, text=True)
                self.assertEqual(output.returncode, 1)
                if command == "diagnostics":
                    self.assertEqual(json.loads(output.stdout), {"version": 1, "error": "Python 3.14+ required"})
                    self.assertEqual(output.stderr, "")
                else:
                    self.assertEqual(output.stdout, "")
                    self.assertIn("Python 3.14+ required", output.stderr)
                    self.assertNotIn("Traceback", output.stderr)

    def test_diagnostics_only_looks_up_executables(self) -> None:
        output = run([sys.executable, "-I", str(HELPER), "diagnostics",
                      json.dumps([sys.executable, str(HELPER / "absent")])], check=True, capture_output=True)
        self.assertEqual(json.loads(output.stdout), {"version": 1, "result": [True, False]})
