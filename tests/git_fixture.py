from pathlib import Path
from subprocess import CompletedProcess, run
from tempfile import TemporaryDirectory
from unittest import TestCase


class GitFixture(TestCase):
    def setUp(self) -> None:
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve() / "Test repo"
        self.root.mkdir()
        self.git("init", "-b", "main")
        (self.root / "code").write_text("a\nb\n")
        (self.root / ".gitignore").write_text("local\n")
        self.git("add", ".")
        self.git("commit", "-m", "base")

    def git(self, *args: str) -> CompletedProcess[bytes]:
        return run(["git", "-c", "user.name=Fixture", "-c", "user.email=test@example.org",
                    "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null",
                    *args], cwd=self.root, check=True, capture_output=True)
