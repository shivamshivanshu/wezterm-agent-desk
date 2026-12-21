import json
import sys
from pathlib import Path
from subprocess import run
from tempfile import TemporaryDirectory
import unittest

from desk import git_info


class GitTest(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve() / "Test repo"
        self.root.mkdir()
        self.git("init", "-b", "main")
        (self.root / "code").write_text("a\nb\n")
        (self.root / ".gitignore").write_text("local\n")
        self.git("add", ".")
        self.git("commit", "-m", "base")

    def git(self, *args):
        return run(["git", "-c", "user.name=Fixture", "-c", "user.email=test@example.org",
                    "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null",
                    *args], cwd=self.root, check=True, capture_output=True)

    def test_changes(self):
        (self.root / "code").write_text("a\nx\ny\n")
        (self.root / "name\nwith unicode λ").write_text("untracked")
        self.git("add", "code")
        report = git_info.info(str(self.root))
        self.assertEqual((report["branch"], report["changed"], report["added"], report["removed"]),
                         ("main", 2, 2, 1))
        self.git("switch", "--detach")
        self.assertEqual(len(git_info.info(str(self.root))["branch"]), 10)

    def test_divergence_uses_local_tracking_ref(self) -> None:
        def counts() -> tuple[object, object]:
            report = git_info.info(str(self.root))
            return report.get("ahead"), report.get("behind")

        self.assertEqual(counts(), (None, None))
        self.git("branch", "upstream")
        self.git("branch", "--set-upstream-to=upstream", "main")
        self.assertEqual(counts(), (0, 0))
        self.git("switch", "upstream")
        self.git("commit", "--allow-empty", "-m", "upstream change")
        self.git("switch", "main")
        self.assertEqual(counts(), (0, 1))
        for i in range(2):
            self.git("commit", "--allow-empty", "-m", f"local {i}")
        self.assertEqual(counts(), (2, 1))
        self.git("switch", "--detach")
        self.assertEqual(counts(), (None, None))

    def test_diagnostics_only_looks_up_executables(self) -> None:
        helper = Path(__file__).resolve().parents[1] / "bin" / "desk"
        output = run([sys.executable, "-I", str(helper), "diagnostics",
                      json.dumps([sys.executable, str(self.root / "absent")])], check=True, capture_output=True)
        self.assertEqual(json.loads(output.stdout), {"version": 1, "result": [True, False]})

    def test_rename_has_zero_delta(self):
        self.git("mv", "code", "renamed")
        report = git_info.info(str(self.root))
        self.assertEqual((report["added"], report["removed"], report["changed"]), (0, 0, 1))
