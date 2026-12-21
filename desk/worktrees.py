from __future__ import annotations

import os
import subprocess
import json
from pathlib import Path

from desk.git_info import checkout, git
from desk.process import absolute, clean, require


def registered(root: Path) -> list[dict[str, object]]:
    result = []
    source = git(root, "worktree", "list", "--porcelain", "-z")
    for index, record in enumerate(source.split(b"\0\0")):
        if not record:
            continue
        fields = dict(field.partition(b" ")[::2] for field in record.split(b"\0"))
        path = fields[b"worktree"].decode()
        branch = fields.get(b"branch", b"").decode().removeprefix("refs/heads/")
        ready = not fields.keys() & {b"bare", b"prunable"} and Path(path).is_dir()
        if not ready or clean(path, 4096) != path or clean(branch, 1024) != branch:
            continue
        stat = Path(path).stat()
        result.append({
            "path": path, "branch": branch, "head": fields.get(b"HEAD", b"").decode(),
            "identity": f"{stat.st_dev}-{stat.st_ino}",
            "removable": index > 0 and b"locked" not in fields and bool(branch) and Path(path) != root,
        })
    return result


def list_worktrees(project: str) -> list[dict[str, object]]:
    return registered(checkout(project))


def create(project: str, branch: str, base: str, parent: str) -> dict[str, str]:
    root = checkout(project)
    require(git(root, "check-ref-format", "--branch", branch).decode().strip() == branch, "Invalid branch")
    require(clean(branch, 240) == branch, "Invalid branch")
    oid = git(root, "rev-parse", "--verify", "--end-of-options", base + "^{commit}").decode().strip()
    first = registered(root)[0]
    directory = absolute(parent or os.getenv("LOCAL_WORKTREE_ROOT") or str(Path.home() / "worktree"))
    directory = directory.resolve()
    dest = directory / Path(str(first["path"])).name / branch
    require(dest.resolve() == dest and directory in dest.parents and not dest.is_symlink(), "Unsafe target")
    require(not dest.exists(), "Destination already exists")
    git(root, "worktree", "add", "-b", branch, "--", str(dest), oid, timeout=60)
    return {"path": str(checkout(str(dest))), "branch": branch}


def ensure_idle(target: Path, tmux: str) -> None:
    reply = subprocess.run([tmux, "-N", "list-panes", "-a", "-F", "#{pane_current_path}"],
                           capture_output=True, timeout=3, env={**os.environ, "LC_ALL": "C"})
    if reply.returncode:
        error = reply.stderr.lower()
        require(b"no server running" in error or b"no such file or directory" in error,
                "Cannot check the tmux server for active panes")
        return
    for value in reply.stdout.decode().splitlines():
        cwd = absolute(value).resolve(strict=True)
        require(cwd != target and target not in cwd.parents, "Checkout in use by a tmux pane")


def remove(project: str, path: str, branch: str, head: str, identity: str,
           tmux: str = "tmux", managed: str = "[]") -> dict[str, str]:
    root = checkout(project)
    target = absolute(path)
    require(target.resolve(strict=True) == target and checkout(path) == target, "Worktree path changed")
    expected = {"path": path, "branch": branch, "head": head, "identity": identity, "removable": True}
    require(expected in registered(root), "Worktree changed or cannot be removed")
    for directory in json.loads(managed):
        cwd = absolute(directory).resolve()
        require(target != cwd and target not in cwd.parents, "Checkout in use by a managed tab")
    ensure_idle(target, tmux)
    git_dir = git(root, "rev-parse", "--path-format=absolute", "--git-common-dir")
    require(git_dir == git(target, "rev-parse", "--path-format=absolute", "--git-common-dir"),
            "Worktree belongs to another repository")
    require(git(target, "symbolic-ref", "HEAD").decode().strip() == f"refs/heads/{branch}",
            "Worktree branch changed")
    status = git(target, "status", "--porcelain", "-z", "--ignored", "--untracked-files=all", "--ignore-submodules=none")
    require(not status, "Worktree contains local, untracked or ignored files")
    require(expected in registered(root), "Worktree changed during checks")
    git(root, "worktree", "remove", "--", path, timeout=60)
    return {"removed": path}
