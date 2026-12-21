from __future__ import annotations

import json
import math
import time

from desk.process import absolute, clean, regular_file, require


def usage(filename: str) -> list[str]:
    with regular_file(absolute(filename)) as (stream, _):
        report = json.loads(stream.read(65537))
    require(report["version"] == 1, "Unsupported usage format")
    now = time.time()
    output = []
    for item in report["windows"][:32]:
        provider = clean(item["provider"], 40)
        unit = clean(item["unit"], 24)
        measured = item["measured"]
        require(0 < measured <= now + 60, "Invalid measurement time")
        age = max(0, int(now - measured))
        value = "unknown"
        for field in ("remaining", "used"):
            if item.get(field) is not None:
                amount = item[field]
                require(math.isfinite(amount) and amount >= 0, "Invalid usage value")
                value = f"{amount:g}"
                if item.get("limit") is not None:
                    limit = item["limit"]
                    require(math.isfinite(limit) and limit > 0, "Invalid limit")
                    value += f"/{limit:g}"
                value += f" {unit} {field}"
                break
        reset = item.get("reset")
        suffix = time.strftime("%m-%d %H:%M", time.localtime(reset)) if reset else "unknown"
        state = "stale" if age > 900 or (reset and reset <= now) else "updated"
        output.append(f"{provider} · {value} · {state} {age // 60}m ago · reset {suffix}")
    return output
