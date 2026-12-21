from pathlib import Path
import unittest
from unittest.mock import patch
import subprocess
import json

from desk import worktrees
from desk.process import DeskError
from tests import test_git_info


class WorktreeTest(unittest.TestCase):
    setUp = test_git_info.GitTest.setUp
    git = test_git_info.GitTest.git

    def create_fixture(self):
        self.idle = patch("desk.worktrees.ensure_idle")
        self.idle.start()
        self.addCleanup(self.idle.stop)
        self.project = str(self.root)
        self.parent = self.root.parent / "worktrees"
        row = worktrees.create(self.project, "feat/change", "main", str(self.parent))
        self.target = Path(row["path"])
        listing = worktrees.list_worktrees(self.project)
        self.assertFalse(listing[0]["removable"])
        self.args = [self.project, *(listing[1][k] for k in ("path", "branch", "head", "identity"))]

    def test_refuse_local_changes(self):
        self.create_fixture()
        for file in ["local", "other", "code"]:
            path = self.target / file
            path.write_text("keep")
            with self.assertRaises(DeskError):
                worktrees.remove(*self.args)
            self.assertEqual(path.read_text(), "keep")
            path.unlink()
        self.git("-C", str(self.target), "restore", "code")
        worktrees.remove(*self.args)
        self.assertFalse(self.target.exists())
        self.git("show-ref", "--verify", "refs/heads/feat/change")

    def test_wrong_owner_and_lock(self):
        self.create_fixture()
        with self.assertRaises(DeskError):
            worktrees.remove(*self.args[:-1], "stale")
        self.git("worktree", "lock", str(self.target))
        with self.assertRaises(DeskError):
            worktrees.remove(*self.args)
        self.git("worktree", "unlock", str(self.target))
        self.git("-C", str(self.target), "switch", "-c", "replacement")
        with self.assertRaises(DeskError):
            worktrees.remove(*self.args)

    def test_active_descendant(self):
        self.create_fixture()
        with self.assertRaises(DeskError):
            worktrees.remove(*self.args, "tmux", json.dumps([str(self.target / "subdir")]))
        self.idle.stop()
        with patch("desk.worktrees.subprocess.run",
                   return_value=subprocess.CompletedProcess([], 0, stdout=str(self.target).encode())):
            with self.assertRaisesRegex(DeskError, "tmux pane"):
                worktrees.ensure_idle(self.target, "tmux")

    def test_symlink_escape(self):
        outside = self.root.parent / "other"
        outside.mkdir()
        root = self.root.parent / "worktree"
        root.mkdir()
        (root / self.root.name).symlink_to(outside)
        with self.assertRaises(DeskError):
            worktrees.create(str(self.root), "escape", "main", str(root))
        self.assertEqual(list(outside.iterdir()), [])
