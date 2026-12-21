from __future__ import annotations

import curses

from desk.process import clean


def draw(screen: curses.window, y: int, value: str, style: int = 0) -> None:
    height, width = screen.getmaxyx()
    if y >= height or width <= 1:
        return
    try:
        screen.addnstr(y, 0, clean(value, width), width - 1, style)
    except curses.error:
        pass


def pick(screen: curses.window, labels: list[str], title: str) -> int | None:
    folded = [label.casefold() for label in labels]
    query = ""
    indices = None
    cursor = 0
    while True:
        screen.erase()
        size = max(1, screen.getmaxyx()[0] - 3)
        if indices is None:
            term = query.casefold()
            indices = [i for i, text in enumerate(folded) if term in text]
            cursor = 0
        cursor = max(0, min(cursor, len(indices) - 1))
        draw(screen, 0, f"{title}    {len(indices)} matches    Esc closes", curses.A_BOLD)
        start = cursor // size * size
        for row, idx in enumerate(indices[start:start + size]):
            draw(screen, row + 1, labels[idx], curses.A_REVERSE if row + start == cursor else 0)
        draw(screen, size + 1, "Filter  " + query)
        screen.refresh()
        key = screen.get_wch()
        if key == "\x1b":
            return None
        if key in ("\n", "\r", curses.KEY_ENTER) and indices:
            return indices[cursor]
        if key in (curses.KEY_UP, "\x10"):
            cursor -= 1
        elif key in (curses.KEY_DOWN, "\x0e"):
            cursor += 1
        elif key in (curses.KEY_BACKSPACE, "\x7f", "\b"):
            query = query[:-1]
            indices = None
        elif isinstance(key, str) and key.isprintable() and len(query) < 100:
            query += key
            indices = None


def show(screen: curses.window, text: str, hint: str) -> str | int:
    screen.erase()
    draw(screen, 0, hint, curses.A_BOLD)
    width = max(screen.getmaxyx()[1] - 1, 1)
    row = 1
    for line in text.splitlines():
        for start in range(0, max(1, len(line)), width):
            draw(screen, row, line[start:start + width])
            row += 1
            if row >= screen.getmaxyx()[0]:
                break
        if row >= screen.getmaxyx()[0]:
            break
    screen.refresh()
    return screen.get_wch()
