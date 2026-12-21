#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
scratch=$(mktemp -d /tmp/desk.gui.XXXXXXXX)
unset TMUX TMUX_PANE WEZTERM_PANE WEZTERM_UNIX_SOCKET SSH_AUTH_SOCK
export HOME=$scratch XDG_CONFIG_HOME=$scratch XDG_CACHE_HOME=$scratch/cache XDG_DATA_HOME=$scratch/data
export SAMPLE_DIR=$PWD/tests/fixtures
git init -q -b main "$HOME/sample"
printf 'check' > "$HOME/sample/example"
log=$scratch/log
echo "Log $log"
wezterm --config-file "$SAMPLE_DIR/smoke.lua" start --always-new-process --no-auto-connect --class AgentDeskSmoke -- /bin/sh -c '
send() { printf "\033]1337;SetUserVar=TMUX_AGENT_DESK_V1=%s\007" "$1"; }
sleep .6
send "$(base64 < "$SAMPLE_DIR/waiting.json" | tr -d "\r\n")"
sleep 3
send "$(base64 < "$SAMPLE_DIR/done.json" | tr -d "\r\n")"
sleep 1
send ""
sleep .8' > "$log" 2>&1
for step in HELPER SPAWN FOCUS BACK OVERVIEW TRANSITION CLEAR; do
    grep -qm1 "DESK_${step}_OK" "$log" || { tail -25 "$log"; exit 1; }
    echo "$step OK"
done
if grep -E 'ERROR|runtime error' "$log"; then exit 1; fi
