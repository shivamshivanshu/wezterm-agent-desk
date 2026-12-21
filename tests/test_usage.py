import json
import tempfile
import time
import unittest

from desk.usage import usage


class UsageTest(unittest.TestCase):
    def test_units_staleness_and_no_inference(self):
        with tempfile.NamedTemporaryFile() as file:
            report = {"version": 1, "windows": [
                {"provider": "Example", "unit": "tokens", "used": 5, "measured": time.time() - 2000},
                {"provider": "Other", "unit": "requests", "remaining": 20, "limit": 50, "measured": time.time()},
            ]}
            file.write(json.dumps(report).encode())
            file.flush()
            used, quota = usage(file.name)
            self.assertIn("5 tokens used", used)
            self.assertIn("stale", used)
            self.assertNotIn("remaining", used)
            self.assertIn("20/50 requests remaining", quota)
