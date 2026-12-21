import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from desk.history import Entry, open_history, sample, search
from desk.process import DeskError


class HistoryTest(unittest.TestCase):
    def test_only_local_user_messages(self):
        with tempfile.TemporaryDirectory() as d:
            project = Path(d).resolve()
            sid = "0191ca11-cccc-dddd-bbbb-123456789abc"
            sources = {}
            for kind in ("claude", "codex"):
                base = project / kind
                base.mkdir()
                sources[kind] = {"root": str(base)}
                if kind == "codex":
                    records = [
                        {"type": "session_meta", "payload": {"cwd": str(project), "id": sid}},
                        {"type": "event_msg", "payload": {"type": "user_message", "message": "Question"}},
                        {"type": "response_item", "payload": {"text": "hidden"}},
                    ]
                else:
                    records = [
                        {"type": "user", "sessionId": sid, "cwd": str(project),
                         "message": {"role": "user", "content": "Question"}},
                        {"type": "assistant", "sessionId": sid, "cwd": str(project),
                         "message": {"role": "assistant", "content": "hidden"}},
                    ]
                source = base / (sid + ".jsonl")
                source.write_text("{bad\n" + "\n".join(map(json.dumps, records)))
                (base / ("link-" + sid + ".jsonl")).symlink_to(source)
            self.assertEqual([e.prompt for e in search(project, sources, True)], ["Question", "Question"])
            self.assertTrue(all(not e.prompt for e in search(project, sources, False)))
            self.assertEqual(search(project.parent, sources, True), [])

    def test_sample_tail_and_missing_provider(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d).resolve()
            sid = "0191ca11-cccc-eeee-bbbb-123456789abc"
            sources = {"claude": {"root": str(root / "absent")}, "codex": {"root": str(root)}}
            source = root / (sid + ".jsonl")
            source.write_text(json.dumps({"type": "session_meta", "payload": {"cwd": str(root), "id": sid}})
                              + "\n" + "{}\n" * 400000
                              + json.dumps({"type": "event_msg", "payload": {"type": "user_message", "message": "last"}}))
            self.assertEqual(search(root, sources, True)[0].prompt, "last")

    def test_prompt_limit_preserves_provider_order_and_skips_older_files(self) -> None:
        with tempfile.TemporaryDirectory() as d:
            root = Path(d).resolve()
            sources = {}
            for kind in ("codex", "claude"):
                base = root / kind
                base.mkdir()
                sources[kind] = {"root": str(base)}
                for i in range(5):
                    sid = f"0191ca11-cccc-eeee-bbbb-{i:012d}"
                    if kind == "codex":
                        header = {"type": "session_meta", "payload": {"cwd": str(root), "id": sid}}
                        message = {"type": "event_msg", "payload": {"type": "user_message", "message": str(i)}}
                    else:
                        header = {}
                        message = {"type": "user", "sessionId": sid, "cwd": str(root),
                                   "message": {"role": "user", "content": str(i)}}
                    path = base / (sid + ".jsonl")
                    path.write_text(json.dumps(header) + "\n" + (json.dumps(message) + "\n") * 80)
                    os.utime(path, (100 + i, 100 + i))
            with patch("desk.history.sample", wraps=sample) as reads:
                entries = search(root, sources, True)
            self.assertEqual(len(entries), 500)
            self.assertEqual([(entry.agent, entry.prompt) for entry in entries[::80]],
                             [("codex", "4"), ("claude", "4"), ("codex", "3"), ("claude", "3"),
                              ("codex", "2"), ("claude", "2"), ("codex", "1")])
            self.assertEqual(reads.call_count, 7)

    def test_sample_rejects_fifo_and_symlink(self) -> None:
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            os.mkfifo(root / "fifo")
            (root / "regular").touch()
            (root / "link").symlink_to(root / "regular")
            with self.assertRaises(DeskError):
                sample(root / "fifo", True)
            with self.assertRaises(OSError):
                sample(root / "link", True)

    def test_resume_revalidates_only_chosen_session(self) -> None:
        with tempfile.TemporaryDirectory() as d:
            root = Path(d).resolve()
            settings = json.dumps({"codex": {"root": str(root), "resume": ["codex", "resume"]}})
            for i in range(3):
                session = f"0191ca11-cccc-eeee-bbbb-{i:012d}"
                source = root / (session + ".jsonl")
                source.write_text(json.dumps({"type": "session_meta", "payload": {"cwd": str(root), "id": session}}))
            chosen = search(root, json.loads(settings), False)[0]
            with patch("curses.wrapper", return_value=chosen), patch("os.chdir"), patch("os.execvp") as launch:
                with patch("desk.history.sample", wraps=sample) as reads, patch("os.walk", wraps=os.walk) as walks:
                    open_history(str(root), settings, "sessions")
                walks.assert_called_once_with(root, followlinks=False)
                launch.assert_called_once_with("codex", ["codex", "resume", chosen.session])
                self.assertEqual(reads.call_count, 4)
                chosen.source.write_text("{}")
                os.utime(chosen.source, ns=(chosen.modified, chosen.modified))
                with self.assertRaises(DeskError):
                    open_history(str(root), settings, "sessions")
                chosen.source.unlink()
                with self.assertRaises(DeskError):
                    open_history(str(root), settings, "sessions")
                self.assertEqual(launch.call_count, 1)

    def test_resume_rejects_redirected_directory(self) -> None:
        with tempfile.TemporaryDirectory() as d:
            root = Path(d).resolve()
            history = root / "sessions"
            history.mkdir()
            settings = json.dumps({"codex": {"root": str(history), "resume": ["codex", "resume"]}})
            session = "0191ca11-cccc-eeee-bbbb-123456789abc"
            source = history / (session + ".jsonl")
            source.write_text(json.dumps({"type": "session_meta", "payload": {"cwd": str(root), "id": session}}))

            def redirect(_select: object, entries: list[Entry], _prompts: bool) -> Entry:
                history.rename(root / "moved")
                history.symlink_to(root / "moved", target_is_directory=True)
                return entries[0]

            with patch("curses.wrapper", side_effect=redirect), patch("os.chdir"), patch("os.execvp") as launch:
                with self.assertRaises(DeskError):
                    open_history(str(root), settings, "sessions")
                launch.assert_not_called()
