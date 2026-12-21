from __future__ import annotations

from pathlib import Path

from desk.process import absolute, clean, require, run


def git(root: Path, *args: str, timeout: float = 3) -> bytes:
    return run(["git", "--no-optional-locks", "-C", str(root), *args], timeout=timeout)


def checkout(value: str) -> Path:
    root = absolute(value).resolve(strict=True)
    reported = git(root, "rev-parse", "--show-toplevel").decode().removesuffix("\n")
    require(Path(reported).resolve() == root, "Choose the project root")
    return root


def info(value: str) -> dict[str, object]:
    root = checkout(value)
    status = git(root, "status", "--porcelain=v2", "-z", "--branch", "--ahead-behind", "--untracked-files=all")
    branch = ""
    oid = ""
    divergence = {}
    changed = 0
    records = iter(status.split(b"\0"))
    for line in records:
        if line.startswith(b"# branch.head "):
            branch = line[14:].decode(errors="replace")
        elif line.startswith(b"# branch.oid "):
            oid = line[13:].decode()
        elif line.startswith(b"# branch.ab "):
            ahead, behind = line.split()[2:]
            if ahead[1:].isdigit() and behind[1:].isdigit():
                divergence = {"ahead": int(ahead[1:]), "behind": int(behind[1:])}
        elif line.startswith((b"1 ", b"2 ", b"u ", b"? ")):
            changed += 1
            if line.startswith(b"2 "):
                next(records, None)
    result = {"path": str(root), "branch": clean(oid[:10] if branch == "(detached)" else branch),
              "changed": changed, **divergence}
    if not oid or oid == "(initial)":
        return result
    delta = git(root, "diff", "--no-ext-diff", "--no-textconv", "--numstat", "--find-renames", "-z", "HEAD", "--")
    added = removed = 0
    changes = iter(delta.split(b"\0"))
    for entry in changes:
        if entry:
            a, b, name = entry.split(b"\t", 2)
            if not name:
                next(changes, None)
                next(changes, None)
            if a.isdigit() and b.isdigit():
                added += int(a)
                removed += int(b)
    return {**result, "added": added, "removed": removed}
