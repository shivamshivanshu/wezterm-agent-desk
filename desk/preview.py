from __future__ import annotations

import curses
import json
import re

from desk.process import clean, require, run
from desk.viewer import pick, show


def read(command: list[str], handle: str) -> str:
    require(re.fullmatch(r"[A-Za-z0-9_-]{1,128}", handle), "Invalid preview handle")
    result = json.loads(run([*command, "preview-read", handle], cap=131072))
    require(isinstance(result["text"], str), "Unsupported preview")
    return "\n".join(clean(line, 500) for line in result["text"].splitlines()[-20:])


def browse(screen: curses.window, command: list[str]) -> None:
    while True:
        targets = json.loads(run([*command, "preview-list"], cap=65536))["targets"][:100]
        index = pick(screen, [clean(row["label"]) for row in targets], "Local agent previews")
        if index is None:
            return
        text = read(command, targets[index]["handle"])
        show(screen, text, "Read-only preview · any key goes back")


def preview(settings: str) -> None:
    command = json.loads(settings)
    require(isinstance(command, list) and command and all(isinstance(s, str) for s in command),
            "Missing preview command")
    curses.wrapper(browse, command)
