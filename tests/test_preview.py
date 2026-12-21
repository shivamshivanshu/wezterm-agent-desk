import json
import sys
import tempfile
import unittest
from pathlib import Path

from desk.preview import read
from desk.process import DeskError


class PreviewTest(unittest.TestCase):
    def test_bounded_preview_and_expiry(self):
        with tempfile.TemporaryDirectory() as d:
            source = Path(d) / "fixture.py"
            data = json.dumps({"text": "old line\n" * 20 + "end\x1b]9;redraw\x07"})
            source.write_text(f"import sys\nassert sys.argv[1:]==['preview-read','valid']\nprint({data!r})")
            args = [sys.executable, str(source)]
            text = read(args, "valid")
            self.assertEqual(len(text.splitlines()), 20)
            self.assertNotIn("\x1b", text)
            for handle in ("expired", "%1", "../../bad"):
                with self.assertRaises(DeskError):
                    read(args, handle)
