# WezTerm Agent Desk

A Lua plugin for switching between coding projects and keeping track of agents across attached terminal tabs. The launcher works on its own. Live status requires a cooperating publisher on each host. The plugin does not run a daemon, change your agent hooks or send keystrokes into an existing shell.

## Try it from a checkout

Run the isolated test window from this repository on macOS with WezTerm, Bash and Python 3.9+ available.

~~~sh
bash tests/gui.sh
~~~

It opens two short-lived test tabs, sends synthetic waiting and completion events and checks overview, focus, Back and clearing. For an interactive trial, launch a separate instance with the minimal example.

~~~sh
wezterm --config-file "$PWD/example/wezterm.lua" start --always-new-process --no-auto-connect
~~~

In that terminal run `bash example/demo.sh` from the repository root to simulate one server for about 20 seconds. Run it directly in the outer terminal to keep tmux passthrough out of the experiment.

## Use in your config

Add this after setting your existing leader and keys, before returning the config. Use an absolute path to a trusted checkout. A direct load works without a Git remote or a published commit.

~~~lua
local root = wezterm.home_dir .. '/src/wezterm-agent-desk'
local desk = dofile(root .. '/plugin/init.lua')
desk.apply_to_config(config, {
  root = root,
  projects = {
    {
      name = 'Agent Desk',
      path = root,
      base = 'main',
      templates = {
        { name = 'desk-dev', windows = {
            { name = 'edit', args = { 'nvim', '.' } },
            { name = 'shell' },
        } },
      },
    },
  },
  connections = { { name = 'Dev server', target = 'my-ssh-alias' } },
})
~~~

Options are local trusted inputs. Commands are argument arrays. Use absolute executable paths if the GUI PATH differs from your shell. A project path must be an absolute local directory. Remove the sample connection or change its target to a known SSH alias. The SSH picker opens an interactive SSH tab only on selection.

### Shortcuts

All bindings use your existing leader. Without a leader use the WezTerm command palette and search for **Agent Desk**.

| Default key | Setting | Action |
|---|---|---|
| `o` | `menu` | All actions, including Connection health, Diagnostics, Zen, pin, settle, usage and history |
| `b` | `back` | Return to the previous pane, including across GUI windows |
| `w` | `overview` | Search open tabs by window, tab ID and title |
| `z` | `zen` | Toggle waiting-only indicators when this key is free |
| `p` | `projects` | Project, shell, editor, agent, worktree or SSH launcher |
| `s` | `resume` | Native Claude or Codex session picker in a project |
| `g` | `inbox` | Connected servers and optional per-agent rows |
| `a` | `attention` | Focus the oldest waiting request, then unread work |
| `d` | `changes` | Git summary, refresh and tuicr review |
| `v` | `peek` | Preview through a configured local monitor extension |

Use lowercase keys after the leader. `keys = { projects = 'f', peek = false }` remaps or disables individual shortcuts. `keys = false` leaves just the palettes. The plugin skips occupied leader keys and never changes Ctrl-A or the native pane navigation keys.

If your leader + z already toggles fullscreen, keep using it. Choose **Toggle Zen mode** under leader + o or remap it with `keys = { zen = 'f' }`. Zen applies to the tab strips and right status across windows. Waiting requests stay visible. Inbox, timeline, attention jumps and notifications are unaffected.

Back toggles between two panes. Plugin switches record focus immediately. Manual changes are sampled on focused status updates, so a very short visit may be missed. Overview lists one active pane per tab. If a selected view moves or closes, reopen the picker. Neither action sends text into a terminal.

Project and worktree pickers rank the last 64 distinct managed launch directories first. Successful local launches and plugin focus actions update this list. SSH launches and manual tab switches leave it alone. The list lives in memory until WezTerm exits.

**Connection health** reports each open pane with an observed publisher feed. Connected means a valid update in the last 30 seconds. Stale means an expired update or a clock reversal. Disconnected means an explicit feed clear. Last heartbeat measures time since the last accepted snapshot. These states describe the feed, so an SSH session may still be open after a clear.

**Diagnostics** checks the local helper and looks up configured tool executables on demand. It also shows feed health and which optional integrations are configured. It does not run the agents, read transcripts or check account credentials. Set `keys.health` or `keys.diagnostics` to assign optional shortcuts.

The selected inbox entry brings its outer WezTerm pane, tab and window to the front. It never selects a hidden remote tmux pane. To jump inside tmux use the monitor's own bindings. Use **Name this view** for a friendly local label, **Pin** for priority within a state, and **Settle** to fold quiet work under Earlier. A waiting request stays visible. The activity timeline retains at most 100 recent displayed transitions across connected views. Nothing in the feed can trigger a local command or toast.

The tab strip is red for waiting, teal for unseen completion and amber for working. Existing explicit titles take precedence. Set `tabs = false` or `status = false` to keep your own formatter or right status. For composition, use `desk.tab_prefix(tab)` for a list of format items, `desk.right_summary(window)` for formatted text and `desk.commands(window, pane)` for palette items. Don't register a second competing tab-title handler.

## Optional capabilities

* **Live status.** See [the proposed publisher contract](FEED.md) and [sample frame](tests/fixtures/waiting.json). Until a compatible publisher is enabled the inbox has no real events. There is no blind SSH polling or agent screen scraping.
* **Local tools.** `python`, `tmux` and `tuicr` are executable names or absolute paths. Default `python3`, `tmux` and `tuicr`. `editor` and `shell` are argv arrays. An omitted shell uses the local domain's default. Agent presets default to Claude and Codex. Example wrapper configuration follows. Choose only flags that the wrapper supports.
* **Git.** Open a configured checkout root for the branch and changes summary. File counts include untracked files, line totals cover tracked changes against HEAD. Ahead and behind counts use Git’s locally stored upstream when available. Agent Desk never fetches. Refresh explicitly to bypass the 30-second cache. Worktree creation starts from the configured base, default `main`, under `worktree_root`, `LOCAL_WORKTREE_ROOT` or `~/worktree`. Removal needs explicit branch confirmation and is restricted to eligible linked checkouts. Close sessions using the checkout first. Removal checks the configured tmux server and plugin-managed local tabs. It cannot identify arbitrary external processes or other sockets. It never removes the branch or runs a forced cleanup.
* **Templates.** Name a tmux session and its ordered windows in the project. Use a unique session name per template. Invoking it again reuses the managed session. An existing unrelated session blocks creation. Inspect a partial launch before retrying. A template does not alter an existing tmux layout.
* **Local preview.** `preview_command` is an argv prefix for a monitor implementing the optional read-only [preview contract](FEED.md). Without that extension use the target tmux session's own peek. The preview is a snapshot, displayed in a temporary terminal. Treat its visible content as sensitive.
* **Usage.** Set `usage_file` to the absolute path of a purpose-built local JSON file. Example below. Times are Unix seconds. Entries older than 15 minutes or past reset are marked stale. No account credentials or provider requests. Unknown capacity stays unknown.
* **History.** Native resume needs no data access by the plugin. The optional viewer reads only explicitly configured canonical local directories. Claimed session IDs must be UUIDs in the source filename and belong to the chosen project. Supports recent Claude message and Codex session_meta/event_msg JSONL shapes. Results are partial by design, scanning up to 96 recent files per source and the first 512 KiB of each plus a bounded 512 KiB tail for prompt search. Unknown records are skipped. Prompt search also requires `prompt_search = true`. Use arrow keys, type to filter, Enter to inspect and c to copy an excerpt with macOS pbcopy. Esc closes the list. Never enable private history in a shared terminal.

~~~lua
-- Optional fields inside apply_to_config
agents = {
  { name = 'Claude', kind = 'claude', args = { 'claude' }, resume = { '--resume' } },
  { name = 'Codex', kind = 'codex', args = { 'codex' }, resume = { 'resume' } },
},
history = {
  claude = wezterm.home_dir .. '/.claude/projects',
  codex = wezterm.home_dir .. '/.codex/sessions',
},
prompt_search = false,
~~~

~~~json
{"version":1,"windows":[{"provider":"Local example","remaining":25,"limit":50,"unit":"requests","measured":1797800000,"reset":1797810000}]}
~~~

## Verify and remove

~~~sh
bash tests/check.sh
bash tests/gui.sh
~~~

Tests use Lua 5.4+ with luac, Python 3.9+, Git, tmux and WezTerm. The GUI test is separate. The test suite uses disposable Git and tmux fixtures and synthetic history. It does not require real credentials or a monitor running.

Remove the plugin call and reload WezTerm, then disable your publisher separately. GUI state expires or disappears when WezTerm exits. Existing terminals, Git worktrees and conversations stay in place.
