# Agent Desk integration

## Agent feed v1

Agent Desk reads the [tmux-agent-monitor contract](https://github.com/shivamshivanshu/tmux-agent-monitor/blob/main/docs/agent-feed-v1.md). The publisher owns the schema and reference fixtures. The earlier Agent Desk draft is unsupported.

Install [tmux-agent-monitor](https://github.com/shivamshivanshu/tmux-agent-monitor/blob/main/INSTALL.md#quickstart) on each monitored host. Install the [hook plugin](https://github.com/shivamshivanshu/tmux-agent-monitor#install-the-hooks) in each CLI you use, including both Claude Code and Codex if you run both. The monitor can discover processes without hooks, but newly discovered agents stay IDLE until a status event arrives.

Run one command **inside the tmux attachment you want to publish**. On a TPM install, use these paths.

~~~sh
~/.tmux/plugins/tmux-agent-monitor/bin/agent-monitor wezterm summary
~/.tmux/plugins/tmux-agent-monitor/bin/agent-monitor wezterm detail
~/.tmux/plugins/tmux-agent-monitor/bin/agent-monitor wezterm off
~~~

Choose summary for counts and the oldest outstanding requests, detail for individual agent rows, or off to stop. Repeat separately on each host, including inside SSH. A new attachment or monitor reload requires a fresh opt-in. See [transport and client selection](https://github.com/shivamshivanshu/tmux-agent-monitor/blob/main/docs/wezterm.md) for multiple viewers.

The receiver accepts at most 2,304 decoded bytes, 100,000 agents and 12 visible rows. It expires a view after 30 seconds without a new snapshot. The optional `oldest_running_s` includes hidden agents. With older v1 frames, the receiver derives this age only when all working rows are visible. A changed `notice_id` distinguishes two requests from the same agent.

**Settle** can fold a single unread completion if detail is complete, its notice ID is present and no agents are waiting. A new ID, newer summary, incomplete detail or gap restores visibility. Settlement is local and leaves tmux unread state unchanged. Agent Desk never generates desktop alerts from snapshots. The monitor can separately send [opt-in terminal notifications](https://github.com/shivamshivanshu/tmux-agent-monitor/blob/main/docs/wezterm.md#optional-alerts).

A user-initiated jump focuses a terminal. Use the monitor's attention command inside tmux to reach an agent pane.

The demonstration script sends synthetic frames and clears them on exit. To verify current and legacy v1 fixtures against a local monitor checkout, run this from the Agent Desk root.

~~~sh
MONITOR_ROOT=/absolute/path/to/tmux-agent-monitor bash tests/check.sh
~~~

## Optional local preview v1

Configure `preview_command` as an explicit local executable and arguments. The GUI helper appends one of the following commands. Both return JSON on stdout and nonzero exit status on failure.

| Operation | Example response |
|---|---|
| `preview-list` | `{"targets":[{"label":"Claude · waiting","handle":"short_lived_random_token"}]}` |
| `preview-read short_lived_random_token` | `{"text":"Current visible terminal lines"}` |

The monitor owns the opaque handle, not the terminal feed. Never use pane numbers or feed IDs as handles. Require expiration and revalidate endpoint, server generation and agent identity before and after capture. No scrolling, acknowledgement, keystrokes or focus changes. Keep preview reads under 128 KiB and the list under 64 KiB. Handles use letters, digits, hyphens and underscores up to 128 characters.
