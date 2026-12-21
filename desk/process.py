from __future__ import annotations

import os
import selectors
import stat
import subprocess
import time
import unicodedata
from collections.abc import Iterator
from contextlib import contextmanager
from pathlib import Path
from typing import BinaryIO


class DeskError(Exception):
    pass


def clean(value: str, limit: int = 180) -> str:
    return "".join(c for c in value[:limit] if not unicodedata.category(c).startswith("C"))


def require(condition: object, reason: str) -> None:
    if not condition:
        raise DeskError(reason)


@contextmanager
def regular_file(path: Path) -> Iterator[tuple[BinaryIO, int]]:
    fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK | os.O_NOFOLLOW)
    with os.fdopen(fd, "rb") as stream:
        meta = os.fstat(fd)
        require(stat.S_ISREG(meta.st_mode), "Expected regular file")
        yield stream, meta.st_size


def run(args: list[str], *, timeout: float = 3, cap: int = 2**20) -> bytes:
    deadline = time.monotonic() + timeout
    with subprocess.Popen(
        args, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL,
    ) as child, selectors.DefaultSelector() as selector:
        assert child.stdout is not None
        selector.register(child.stdout, selectors.EVENT_READ)
        data = bytearray()
        try:
            while True:
                if not selector.select(max(0, deadline - time.monotonic())):
                    raise DeskError("Operation timed out")
                block = os.read(child.stdout.fileno(), 65536)
                if not block:
                    break
                data.extend(block)
                require(len(data) <= cap, "Too much output from local tool")
            child.wait(timeout=max(0, deadline - time.monotonic()))
            require(child.returncode == 0, f"{Path(args[0]).name} failed (exit {child.returncode})")
            return bytes(data)
        finally:
            if child.poll() is None:
                child.kill()


def absolute(value: str) -> Path:
    path = Path(value)
    require(path.is_absolute() and clean(value, 4096) == value, "Expected an absolute local path")
    return path
