from desk import git_info
from tests.git_fixture import GitFixture


class GitTest(GitFixture):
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

    def test_rename_has_zero_delta(self):
        self.git("mv", "code", "renamed")
        report = git_info.info(str(self.root))
        self.assertEqual((report["added"], report["removed"], report["changed"]), (0, 0, 1))
