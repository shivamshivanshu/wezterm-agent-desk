# Configuring Agent Desk

Call `desk.apply_to_config(config, options)` once, after defining your leader and key bindings. Choose either the [plugin manager](README.md#install) or a local checkout.

Local helper commands require Python 3.14 or newer. Set `python` to the interpreter name or absolute path if `python3` is older. The inbox and other Lua-only actions work without Python.

If the plugin manager has multiple Agent Desk checkouts, set `root` to the absolute path of the one you loaded. This keeps the Lua modules and Python helper in the same checkout.

## Local checkout

Adjust `root` to point to a trusted checkout. This loads the Lua files directly, which is useful during development.

```lua
local root = wezterm.home_dir .. "/src/wezterm-agent-desk"
local desk = dofile(root .. "/plugin/init.lua")
desk.apply_to_config(config, {
  root = root,
  projects = {
    {
      name = "Agent Desk",
      path = root,
      base = "main",
      templates = {
        {
          name = "desk-dev",
          windows = {
            { name = "edit", args = { "nvim", "." } },
            { name = "shell" },
          },
        },
      },
    },
  },
  keys = { inbox = "g", overview = false },
})
```

## Actions and shortcuts

The example adds **leader + g** for the inbox and removes the overview shortcut. Remove the `keys` line to keep the four defaults. Set `keys = false` to disable all plugin shortcuts. Existing leader bindings win, followed by explicit mappings and finally defaults.

Open **leader + o** and type part of an action name to filter the list. The native WezTerm palette contains all 22 entries, including the menu itself. Both the native palette and Lua functions work without a leader.

After `desk.apply_to_config(config, options)`, use the functions on `desk.actions` from a callback that receives the current window and pane. The object returned by setup exposes the same table. This example opens the inbox from a custom event.

```lua
wezterm.on("show-agent-inbox", function(window, pane)
  desk.actions.inbox(window, pane)
end)
```

Each function takes `(window, pane)`. Its name is also the key for an optional shortcut in `keys`.

| Group | Function names |
| --- | --- |
| Menu and navigation | `menu`, `attention`, `back`, `overview` |
| Launch and resume | `projects`, `agent`, `resume`, `templates` |
| Git | `changes`, `worktrees` |
| Agent activity | `inbox`, `peek`, `timeline`, `rename`, `pin`, `settle`, `zen` |
| History and usage | `history`, `prompts`, `usage` |
| Checks | `health`, `diagnostics` |

To restore the previous optional shortcuts, use `keys = { projects = "p", resume = "s", changes = "d", inbox = "g", peek = "v", zen = "z" }`.

## Projects and commands

Project paths must be absolute local directories. Use checkout roots for Git actions. The last 64 distinct managed launch directories are ranked first in the project and worktree pickers. Local launches and plugin focus actions update the list. Manual tab changes and SSH connections leave it alone. The list expires when the WezTerm process exits.

To add an SSH preset, put `connections = { { name = "Dev", target = "my-ssh-alias" } }` in the options table. Choose a target from your SSH configuration. Selecting it starts a new interactive SSH tab. The feed cannot supply an SSH target, executable or project path.

Commands use argument arrays. Set absolute executable paths if the GUI has a different search path from your shell. Shell aliases are unavailable. The following fields go inside the options table.

```lua
editor = { "nvim", "." },
python = "python3",
tmux = "tmux",
tuicr = "tuicr",
agents = {
  { name = "Claude", kind = "claude", args = { "claude" }, resume = { "--resume" } },
  { name = "Codex", kind = "codex", args = { "codex" }, resume = { "resume" } },
},
```

The shell defaults to the local domain's shell. Set `shell` to an argument array to override it. Keep each agent's `kind` when configuring a wrapper. Omit `resume` for a wrapper without resume support.

### Git and worktrees

**Git changes and review** shows the branch, changed file count and tracked line changes relative to HEAD. Untracked files count toward the file total. Ahead and behind use the local upstream reference, so results reflect the last fetch. Agent Desk never fetches. Use **Refresh** to bypass the 30-second cache. **Review with tuicr** runs `tuicr --working-tree` in that checkout.

**Manage worktrees** opens registered checkouts or creates a branch from the project's `base` (default `main`). New worktrees go under `<root>/<repository>/<branch>`. The root comes from `worktree_root`, then `LOCAL_WORKTREE_ROOT`, then `~/worktree`.

Removal asks you to type the branch name and rechecks the checkout. Close any tools using that directory first. Agent Desk checks managed tabs and the configured tmux server. Other sockets and external processes may still be using the directory. Dirty, untracked or ignored files block removal. The branch is retained.

### Workspace templates

Each template defines a named local tmux session and an ordered list of windows. An omitted `args` starts a shell. Use a unique session name per template. A repeat launch reuses the managed session. An unrelated session with the same name blocks creation. Inspect a partially created session in tmux before retrying.

## Appearance

The `▎` tab marker uses soft amber for waiting, sage green for unread and muted blue for working. Explicit tab titles take precedence. Git branch information comes from the recent changes cache. Zen mode keeps waiting visible across windows while hiding other indicators. The inbox, timeline and attention shortcut remain available.

Set `tabs = false` to keep your tab formatter and `status = false` to keep your right status. A custom handler can call `desk.tab_prefix(tab)` for format items or `desk.right_summary(window)` for formatted text. `desk.commands(window, pane)` returns palette entries.

## Optional data sources

### Live status and preview

The [feed contract](FEED.md) describes the separate publisher. A summary provides counts. Optional detail rows provide individual agent states. **Name this view** sets a local label. **Pin** promotes a server within its priority group. **Settle** folds eligible entries into **Earlier**. Waiting requests stay visible. You can settle running-only servers or one unread completion with complete detail and a notice ID. A new request or completion brings the server back. The activity timeline displays up to 100 recent events in memory.

For local preview, set `preview_command` to an argument array for a trusted executable implementing [preview v1](FEED.md#optional-local-preview-v1). The viewer displays a snapshot in a temporary terminal. Treat the contents and scrollback as sensitive. For remote agents, use the remote monitor's own preview action.

### Session and prompt search

Native resume works without reading history through the plugin. To enable local session search, set the canonical directories you want to read. Add only the providers you use.

```lua
history = {
  claude = wezterm.home_dir .. "/.claude/projects",
  codex = wezterm.home_dir .. "/.codex/sessions",
},
prompt_search = false,
```

Search matches the selected project in recognized Claude and Codex JSONL records. It checks up to 96 recent files per provider and samples the first 512 KiB of each. Results can be incomplete. Session IDs must be UUIDs in the source filename. The chosen record is checked again before resuming.

Set `prompt_search = true` to search user-message excerpts. This also samples up to 512 KiB from the end of each file. Type to filter, use the arrow keys to select, press Enter to preview, and press **c** to copy via macOS `pbcopy`. Esc closes the list. Leave history disabled on shared terminals.

### Usage

Set `usage_file` to the absolute path of a local JSON report. Timestamps are Unix seconds. Supply `used` or `remaining` with the unit and an optional limit. A measurement becomes stale after 15 minutes or at its reset time. Missing capacity stays unknown. The example timestamps are illustrative.

```json
{
  "version": 1,
  "windows": [
    {
      "provider": "Example",
      "remaining": 25,
      "limit": 50,
      "unit": "requests",
      "measured": 1700000000,
      "reset": 1700003600
    }
  ]
}
```

## Troubleshooting

- **Empty inbox** — Open **Connection health**. Connected means a valid update arrived within 30 seconds. Stale means the update expired or the clock moved backwards. Disconnected means an explicit clear. These describe publisher activity, independent of SSH connectivity.
- **Missing tool** — Open **Diagnostics** to check the helper, executables and configured integrations. It does not start agents, read transcripts or check account credentials.
- **Missing shortcut** — Check the command palette and `wezterm show-keys`. Without a leader or with a conflicting binding, use the palette or remap the action.
- **Unexpected Back destination** — Plugin switches record focus immediately. Manual switches are sampled during focused status updates. A short visit may be missed. Reopen **Workspace overview** if a target has moved or closed.

To uninstall, remove the plugin call and reload WezTerm. Disable any external publisher separately. Existing terminals, sessions and worktrees stay in place.
