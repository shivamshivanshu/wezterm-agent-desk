import shutil
import subprocess
import tempfile
import unittest

from desk.projects import template
from desk.process import DeskError


@unittest.skipUnless(shutil.which("tmux"), "requires tmux")
class TemplateTest(unittest.TestCase):
    def test_managed_session(self):
        with tempfile.TemporaryDirectory() as d:
            tmux = ["tmux", "-S", d + "/socket", "-f", "/dev/null"]
            spec = {"name": "demo", "windows": [
                {"name": "a", "args": ["sleep", "30"]},
                {"name": "b", "args": ["sleep", "30"]},
            ]}
            try:
                self.assertEqual(template(d, spec, tmux)["status"], "created")
                self.assertEqual(template(d, spec, tmux)["status"], "existing")
                windows = subprocess.check_output([*tmux, "list-windows", "-F", "#{window_name}"])
                self.assertEqual(windows, b"a\nb\n")
                with self.assertRaises(DeskError):
                    template("/", spec, tmux)
            finally:
                subprocess.run([*tmux, "kill-server"], capture_output=True)
