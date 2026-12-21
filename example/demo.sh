#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../tests/fixtures"
export LC_ALL=C
publish_frame() {
    printf '\033]1337;SetUserVar=TMUX_AGENT_DESK_V1=%s\007' "$1"
}
trap 'publish_frame ""' EXIT
printf 'Press leader o and search for inbox. This demo lasts 20 seconds.\n'
publish_frame "$(base64 < waiting.json | tr -d '\r\n')"
sleep 10
printf 'The agent has finished. Check the timeline with leader o.\n'
publish_frame "$(base64 < done.json | tr -d '\r\n')"
sleep 10
