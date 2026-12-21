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
    keys=$(wezterm --config-file "$PWD/$config" show-keys 2>&1)
    test "$(grep -Ec 'LEADER[[:space:]]+[^[:space:]]+[[:space:]]+.*EmitEvent' <<< "$keys")" -eq 4
    for key in a b o w; do
        grep -Eq "LEADER[[:space:]]+$key[[:space:]]+.*EmitEvent" <<< "$keys"
    done
    if [[ "$config" == tests/fixtures/wezterm.lua ]]; then
        if [[ -n "${MONITOR_ROOT:-}" ]]; then
            grep -q 'AGENT_FEED_V1_OK' <<< "$keys" || { head -12 <<< "$keys" >&2; exit 1; }
            echo "tmux-agent-monitor fixtures OK"
        fi
        grep -Eq 'LEADER[[:space:]]+t[[:space:]]+.*SpawnTab' <<< "$keys"
    fi
    echo "$config bindings OK"
done
