from __future__ import annotations

import re
import secrets

from desk.process import DeskError, absolute, require, run


def validate_name(text: str) -> None:
    require(re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_-]{0,62}", text), "Invalid template or window name")


def template(project: str, spec: dict, tmux: list[str]) -> dict[str, str]:
    root = absolute(project).resolve(strict=True)
    require(root.is_dir() and not str(root).endswith(";"), "Invalid template directory")
    name = spec["name"]
    validate_name(name)
    windows = spec["windows"]
    require(1 <= len(windows) <= 12, "A template needs 1–12 windows")
    for item in windows:
        validate_name(item["name"])
        args = item.get("args", [])
        require(isinstance(args, list) and all(isinstance(arg, str) and not arg.endswith(";") for arg in args),
                "Invalid command arguments")
        require(not args or (args[0] and not args[0].startswith("-")), "Invalid program")
    target = "=" + name + ":"
    try:
        run([*tmux, "has-session", "-t", target])
    except DeskError:
        pass
    else:
        owner = run([*tmux, "show-options", "-qv", "-t", target, "@desk_root"])
        require(owner == str(root).encode() + b"\n", "Existing session is not this managed template")
        return {"session": name, "status": "existing"}

    tag = secrets.token_hex(8)
    created = False
    try:
        for i, item in enumerate(windows):
            command = ["new-session", "-d", "-P", "-F", "#{session_id}", "-s", name] if i == 0 else ["new-window", "-d", "-t", target]
            args = item.get("args", [])
            command.extend(["-n", item["name"], "-c", str(root)])
            if args:
                command.extend(["--", "/usr/bin/env", *args])
            output = run([*tmux, *command])
            if i == 0:
                target = output.decode().strip() + ":"
                created = True
                run([*tmux, "set-option", "-t", target, "@desk_build", tag])
        require(run([*tmux, "show-options", "-qv", "-t", target, "@desk_build"]).strip() == tag.encode(),
                "Session replaced during launch")
        run([*tmux, "set-option", "-t", target, "@desk_root", str(root)])
        run([*tmux, "set-option", "-ut", target, "@desk_build"])
    except DeskError as error:
        if created:
            raise DeskError(f"Check partial tmux session {name} before retrying") from error
        raise
    return {"session": name, "status": "created"}
