# WezTerm Agent Desk

Switch projects, find tabs across windows and return to the pane you were using before an agent needed attention.

Agent Desk runs inside WezTerm. The launcher and navigation work on their own. **Live agent status requires a separate publisher** on each monitored host. [Enable the tmux-agent-monitor feed](FEED.md#agent-feed-v1) on each attachment. The demo uses synthetic events.

| Task | What you need |
| --- | --- |
| Search tabs, jump back, launch a shell or open an SSH connection | WezTerm and the program you launch |
| Start or resume Claude or Codex | The corresponding CLI on your local machine |
| Inspect Git changes, manage worktrees or reuse a tmux workspace | Python 3.14+ and the relevant tools. Review opens `tuicr` |
| See waiting agents, pin servers and browse recent activity | A [compatible status feed](FEED.md) in each attached terminal |
| Preview output, search prompts or view usage | Python 3.14+ and an [explicitly configured local source](CONFIGURATION.md#optional-data-sources) |

The Python helper uses the standard library. Agent Desk runs no background service, installs no hooks and never types into an existing shell.

## Try the demo

From the repository root, open a separate WezTerm window with the [example configuration](example/wezterm.lua).

```sh
wezterm --config-file "$PWD/example/wezterm.lua" start \
  --always-new-process --no-auto-connect --cwd "$PWD"
```

In the new window, run this directly in the shell, outside tmux.

```sh
bash example/demo.sh
```

Press **Ctrl-M**, release it, then press **o**. Type **inbox** and select **Agent inbox · connected servers**. The demo shows a waiting request for ten seconds, then an unread completion for ten seconds. Press **Ctrl-M o** and choose **Activity timeline** to see the transitions. The script clears its feed when it exits.

## Install

Use the [WezTerm plugin manager](https://wezterm.org/config/plugins.html). Add the following to `wezterm.lua` after your existing keys and before `return config`. It assumes the file already defines `wezterm` and `config`.

```lua
local desk = wezterm.plugin.require("https://github.com/shivamshivanshu/wezterm-agent-desk")
desk.apply_to_config(config, {
  projects = {
    { name = "Home", path = wezterm.home_dir },
  },
})
```

Reload WezTerm and search its command palette for **Agent Desk**. Start with **Workspace overview** or **Diagnostics**. If you already customize tab titles or the right status, see [rendering options](CONFIGURATION.md#appearance) before enabling those features.

For live status, [install tmux-agent-monitor and the agent hooks](https://github.com/shivamshivanshu/tmux-agent-monitor/blob/main/INSTALL.md#quickstart) on each host where you run agents. Then [enable the feed](FEED.md#agent-feed-v1) inside each local or SSH tmux attachment.

For a local checkout, use the [direct loader](CONFIGURATION.md#local-checkout). The plugin manager keeps its own copy. To refresh all managed plugins, run `wezterm.plugin.update_all()` in the WezTerm debug overlay.

## Shortcuts

The plugin uses your existing leader. If you have no leader, the command palette still works. Occupied leader keys are skipped. The demo uses **Ctrl-M**.

| After leader | Action | Configuration key |
| --- | --- | --- |
| `o` | Search all actions, including diagnostics and connection health | `menu` |
| `w` | Find an open tab across windows | `overview` |
| `b` | Jump back to the previous pane | `back` |
| `a` | Focus the oldest waiting request, then unread work | `attention` |

Use **leader + o** to fuzzy-search the other actions. Try `project`, `git`, `inbox`, `resume` or `peek`. You can also [call any action from Lua or opt into more bindings](CONFIGURATION.md#actions-and-shortcuts).

Selecting an inbox entry focuses the WezTerm pane, tab and window for that connection. Use your tmux bindings to select a hidden pane inside the connection. Duplicate connections to one server share a single set of counts.

## Further reading

- [Configuration](CONFIGURATION.md) covers projects, templates, custom commands, privacy and troubleshooting.
- [Integration contracts](FEED.md) describe the status publisher and optional preview interface.
- [Roadmap](TODO.md) lists deferred features.

## Development

Run from the repository root with Bash, Lua 5.4+ including `luac`, Python 3.14+, Git, tmux and WezTerm. The first script also checks formatting when StyLua is installed. The second opens a short-lived GUI with a temporary home directory. Both use synthetic fixtures.

```sh
bash tests/check.sh
bash tests/gui.sh
```

The GUI checks have been exercised on macOS. Prompt copying uses macOS `pbcopy`. No provider credentials or live agents are needed for the tests.

## License

[MIT](LICENSE)

## Python development checks

Run these from the repository root with Python 3.14 or newer.
The tools are only needed for development.

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements-dev.txt
.venv/bin/ruff check .
.venv/bin/mypy
```
