# Agent Desk integration contracts

Agent Desk consumes status updates and optional local previews from a separate monitor. This repository provides the receiver, [test fixtures](tests/fixtures) and a [demo publisher](example/demo.sh) with synthetic data. Compatibility with a production monitor still needs end-to-end verification.

## Terminal feed v1

Publish one complete snapshot using OSC 1337 SetUserVar with variable name `TMUX_AGENT_DESK_V1`. The value is standard base64 of UTF-8 JSON, no line wrapping, at most 2,304 decoded bytes. See [waiting](tests/fixtures/waiting.json) and [completion](tests/fixtures/done.json). Send an empty value to clear. [WezTerm user variables](https://wezterm.org/recipes/passing-data.html) are visible to the terminal, so omit private data.

~~~json
{"version":1,"server":"host_a_7f3","seq":42,"waiting":1,"wait_age":7,"running":3,"run_age":50,"unread":0}
~~~

* `server` is a short opaque instance ID. Generate a fresh one on server restart. Use the same ID across attached clients. Never send hostnames or socket paths. A terminal can spoof another server's summary. Do not rely on these messages for authorization.
* `seq` strictly increases per snapshot including heartbeats. Use the same sequence for all clients receiving that snapshot. Publish on changes, attach and roughly every 10 seconds. The GUI expires a view after 30 seconds without a fresh frame. It uses the latest live counts per server, never the sum of multiple attachments.
* `waiting`, `unread` and `running` are nonnegative integer counts of distinct physical panes in those states, up to 100,000. `wait_age` and `unread_age` give the oldest matching age in whole seconds, required for nonzero counts. `run_age` is optional. Age limit is 315,360,000 seconds.
* Optional `rows` contains up to 12 agents in priority order and requires `total`, the full agent count before truncation. Each row has an opaque unique `id`, `kind` (claude or codex), `phase` (working, waiting, idle, suspended or unknown), boolean `unread` and integer `age`. Optional `reason` is permission, question, trust or other. Optional `completion` is a unique occurrence ID for an unseen completion. All opaque IDs are 1–64 ASCII letters, digits, hyphens or underscores. Each heartbeat repeats the same completion ID until the event is superseded.
* Do not include prompts, credentials, Git data or any commands. No reverse command channel. Plain SSH can carry the terminal sequence, but hidden tmux panes cannot ordinarily pass it through. An opt-in publisher must use a verified attached client's terminal output, exclude control clients and handle disconnects safely. Do not enable unrestricted passthrough.
* The demonstration script writes to the terminal in which it runs. It does not register an exporter, connect to tmux or access live agents.

## Optional local preview v1

Configure `preview_command` as an explicit local executable and arguments. The GUI helper appends one of the following commands. Both return JSON on stdout and nonzero exit status on failure.

| Operation | Example response |
|---|---|
| `preview-list` | `{"targets":[{"label":"Claude · waiting","handle":"short_lived_random_token"}]}` |
| `preview-read short_lived_random_token` | `{"text":"Current visible terminal lines"}` |

The monitor owns the opaque handle, not the terminal feed. Never use pane numbers or feed IDs as handles. Require expiration and revalidate endpoint, server generation and agent identity before and after capture. No scrolling, acknowledgement, keystrokes or focus changes. Keep preview reads under 128 KiB and the list under 64 KiB. Handles use letters, digits, hyphens and underscores up to 128 characters.
