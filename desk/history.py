import curses
import json
import os
import re
import stat
import subprocess
import time
from collections import deque
from dataclasses import dataclass
from operator import itemgetter
from pathlib import Path

from desk.process import DeskError, absolute, clean, regular_file, require
from desk.viewer import pick, show

UUID = re.compile(r"[\da-fA-F]{8}-(?:[\da-fA-F]{4}-){3}[\da-fA-F]{12}")
MAX_ENTRIES = 500
MAX_FILES = 96
MAX_BYTES = 512 * 1024


@dataclass(frozen=True, slots=True)
class Entry:
    agent: str
    session: str
    source: Path
    modified: int
    title: str
    prompt: str = ""


def files(base: Path) -> list[tuple[int, Path]]:
    require(base.is_dir() and base.resolve() == base, "Choose a canonical history directory")
    candidates: list[tuple[int, Path]] = []
    budget = 4000
    for directory, dirs, names in os.walk(base, followlinks=False):
        dirs[:] = sorted((d for d in dirs if not d.startswith(".")), reverse=True)
        budget -= 1
        for name in sorted(names, reverse=True):
            budget -= 1
            if budget < 0:
                break
            if not name.endswith(".jsonl"):
                continue
            path = Path(directory) / name
            if "/subagents/" in str(path):
                continue
            try:
                info = path.lstat()
                if not stat.S_ISLNK(info.st_mode) and path.resolve() == path and base in path.parents:
                    candidates.append((info.st_mtime_ns, path))
            except OSError:
                continue
        if budget < 0:
            break
    return sorted(candidates, reverse=True)[:MAX_FILES]


def sample(path: Path, prompts: bool) -> bytes:
    with regular_file(path) as (stream, size):
        header = stream.read(MAX_BYTES)
        if not prompts or size <= MAX_BYTES:
            return header
        start = header.rfind(b"\n") + 1
        stream.seek(max(start, size - MAX_BYTES))
        if stream.tell() > start:
            stream.readline(MAX_BYTES)
        return header[:start] + stream.read(MAX_BYTES)


def records(agent: str, path: Path, project: Path, modified: int, prompts: bool) -> list[Entry]:
    session = ""
    title = ""
    messages: deque[str] = deque(maxlen=80)
    for raw in sample(path, prompts).splitlines():
        if len(raw) > 131072:
            continue
        try:
            record = json.loads(raw)
        except ValueError, RecursionError:
            continue
        if not isinstance(record, dict):
            continue
        kind = record.get("type")
        content = None
        if agent == "codex":
            payload = record.get("payload")
            if not isinstance(payload, dict):
                continue
            if kind == "session_meta":
                if session or payload.get("cwd") != str(project):
                    return []
                session = payload.get("id", "")
            if kind == "event_msg" and payload.get("type") == "user_message":
                content = payload.get("message")
        elif agent == "claude":
            if record.get("isSidechain"):
                continue
            if record.get("cwd") == str(project) and record.get("sessionId") and kind in ("user", "assistant"):
                if session and session != record["sessionId"]:
                    return []
                session = record["sessionId"]
            if kind == "custom-title" and isinstance(record.get("customTitle"), str):
                title = clean(record["customTitle"], 80)
            if kind == "user" and not record.get("isMeta") and record.get("cwd") == str(project):
                message = record.get("message")
                if isinstance(message, dict) and message.get("role") == "user":
                    content = message.get("content")
        if prompts and session and isinstance(content, str):
            text = clean(content.replace("\n", " "), 2048)
            if text and not text.startswith(("<system-", "<local-command", "<command-", "<task-notification")):
                messages.append(text)
    if not isinstance(session, str) or not UUID.fullmatch(session):
        return []
    if session not in path.name:
        return []
    return [Entry(agent, session, path, modified, title, text) for text in (reversed(messages) if prompts else [""])]


def search(project: Path, sources: dict, prompts: bool) -> list[Entry]:
    candidates: list[tuple[int, Path, str]] = []
    for agent, spec in sources.items():
        if agent not in {"claude", "codex"}:
            continue
        base = absolute(spec["root"])
        if base.exists():
            candidates.extend((modified, path, agent) for modified, path in files(base))

    entries = []
    for modified, path, agent in sorted(candidates, key=itemgetter(0), reverse=True):
        try:
            entries.extend(records(agent, path, project, modified, prompts))
        except OSError, ValueError, DeskError:
            continue
        if len(entries) >= MAX_ENTRIES:
            return entries[:MAX_ENTRIES]
    return entries


def select(screen: curses.window, entries: list[Entry], prompts: bool) -> Entry | None:
    labels = [
        f"{time.strftime('%m-%d %H:%M', time.localtime(e.modified / 1e9))}  "
        f"{e.agent}  {e.session[:8]}  {e.prompt or e.title}" for e in entries
    ]
    while True:
        idx = pick(screen, labels, "Sampled prompt excerpts" if prompts else "Sampled sessions")
        if idx is None:
            return None
        entry = entries[idx]
        if not prompts:
            return entry
        if show(screen, entry.prompt, "c copies this excerpt to macOS · any other key goes back") == "c":
            subprocess.run(["/usr/bin/pbcopy"], input=entry.prompt.encode(), check=True, timeout=2)
            return None


def session_unchanged(project: Path, entry: Entry) -> bool:
    path = entry.source
    try:
        if path.resolve(strict=True) != path or path.stat().st_mtime_ns != entry.modified:
            return False
        return entry in records(entry.agent, path, project, entry.modified, prompts=False)
    except OSError, ValueError, DeskError:
        return False


def open_history(value: str, settings: str, mode: str) -> None:
    project = absolute(value).resolve(strict=True)
    sources = json.loads(settings)
    prompts = mode == "prompts"
    entries = search(project, sources, prompts)
    selected = curses.wrapper(select, entries, prompts)
    if not selected:
        return
    require(not prompts and selected in entries and session_unchanged(project, selected),
            "Session changed, try again")
    args = sources[selected.agent]["resume"]
    require(isinstance(args, list) and args and all(isinstance(a, str) for a in args), "Missing resume profile")
    os.chdir(project)
    os.execvp(args[0], [*args, selected.session])
