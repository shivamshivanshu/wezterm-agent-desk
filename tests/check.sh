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
    test "$(grep -Ec 'LEADER[[:space:]]+[^[:space:]]+[[:space:]]+.*EmitEvent' <<< "$keys")" -eq 4
    for key in a b o w; do
        grep -Eq "LEADER[[:space:]]+$key[[:space:]]+.*EmitEvent" <<< "$keys"
    done
    if [[ "$config" == tests/fixtures/wezterm.lua ]]; then
        grep -Eq 'LEADER[[:space:]]+t[[:space:]]+.*SpawnTab' <<< "$keys"
    fi
    echo "$config bindings OK"
done
