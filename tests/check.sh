#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
unset TMUX TMUX_PANE WEZTERM_PANE
if command -v stylua >/dev/null; then
    stylua --check plugin tests example
fi
for part in plugin/*.lua tests/*.lua tests/fixtures/*.lua example/*.lua; do
    luac -p "$part"
done
for suite in tests/actions.lua tests/feed.lua tests/views.lua tests/navigation.lua; do
    lua "$suite"
done
python3 -m unittest discover -s tests -t . -v
for config in tests/fixtures/wezterm.lua example/wezterm.lua; do
    keys=$(wezterm --config-file "$PWD/$config" show-keys)
    for key in a b d g o p s v w z; do
        grep -Eq "LEADER[[:space:]]+$key[[:space:]]+.*EmitEvent" <<< "$keys"
    done
    echo "$config bindings OK"
done
