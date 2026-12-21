import curses
import unittest
from unittest.mock import Mock

from desk.viewer import pick


class PickerTest(unittest.TestCase):
    def test_filter_navigation_and_backspace(self) -> None:
        screen = Mock()
        screen.getmaxyx.return_value = (8, 60)
        labels = ["one", "Straße", "two", "STRASSE"]
        screen.get_wch.side_effect = [*"strass", curses.KEY_DOWN, "\n"]
        self.assertEqual(pick(screen, labels, "Choose"), 3)
        screen.get_wch.side_effect = ["s", curses.KEY_DOWN, "x", curses.KEY_BACKSPACE, "\n"]
        self.assertEqual(pick(screen, labels, "Choose"), 1)
        screen.get_wch.side_effect = [curses.KEY_DOWN, curses.KEY_BACKSPACE, "\n"]
        self.assertEqual(pick(screen, labels, "Choose"), 0)
