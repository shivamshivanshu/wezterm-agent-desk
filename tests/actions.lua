local mock = require("tests.mock")
local w, cfg, win, p, desk, instance = mock.load(
	{ projects = { { name = "Example", path = "/home/a b" } } },
	{ { key = "a", mods = "LEADER", action = "existing" } }
)
assert(instance.actions == desk.actions and instance == desk.apply_to_config(cfg, {}))
assert(cfg.keys[1].action == "existing" and #cfg.keys == 4)
local counts = {}
for _, key in ipairs(cfg.keys) do
	assert(not counts[key.key])
	counts[key.key] = true
end
desk.actions.projects(win, p)
w.select(1)
w.select(2)
assert(win.last.args[1] == "nvim" and win.last.cwd == "/home/a b" and win.last.domain.DomainName == "local")
w.menu("Resume session")
w.select(1)
w.select(2)
assert(table.concat(win.last.args, " ") == "codex resume")
w.menu("Resume session")
w.select(1)
w.select(1)
assert(table.concat(win.last.args, " ") == "claude --resume")
w.run("o")
local menu = win.last
menu.action(win, p, nil, nil)
assert(win.last == menu and menu.fuzzy and #menu.choices == 21)
local choices = {}
for _, choice in ipairs(menu.choices) do
	assert(not choices[choice.label])
	choices[choice.label] = true
end
local commands = w.handlers["augment-command-palette"]()
assert(#commands == 22)
for _, cmd in ipairs(commands) do
	local label = cmd.brief:match("^Agent Desk · (.*)$")
	assert(label == "All actions" or choices[label])
end
local wrapper = { "wrapper", "--flag" }
local custom, _, window = mock.load({
	agents = { { name = "Wrapped", kind = "claude", args = wrapper, resume = { "--resume" } } },
	connections = { { name = "remote", target = "box" } },
	history = { claude = "/tmp/history" },
})
custom.menu("Open project or connection")
assert(#window.last.choices == 2)
custom.select(2)
assert(table.concat(window.last.args, " ") == "ssh -- box")
for _ = 1, 2 do
	custom.menu("Resume session")
	assert(#window.last.choices == 1)
	custom.select(1)
	custom.select(1)
	assert(table.concat(window.last.args, " ") == "wrapper --flag --resume")
end
custom.json_encode = function(sources)
	return table.concat(sources.claude.resume, " ")
end
custom.menu("Find local sessions")
custom.select(1)
assert(window.last.args[6] == "wrapper --flag --resume" and #wrapper == 2)
local occupied, existing, frame = mock.load(
	{ keys = { zen = "z" } },
	{ { mods = "LEADER", key = "z", action = "fullscreen" } }
)
local zenKeys, zenEntries = 0, 0
for _, key in ipairs(existing.keys) do
	if key.key == "z" then
		zenKeys = zenKeys + 1
		assert(key.action == "fullscreen")
	end
end
for _, entry in ipairs(occupied.handlers["augment-command-palette"]()) do
	if entry.brief:find("Zen mode") then
		zenEntries = zenEntries + 1
	end
end
occupied.run("o")
for _, entry in ipairs(frame.last.choices) do
	if entry.label:find("Zen mode") then
		zenEntries = zenEntries + 1
	end
end
assert(zenKeys == 1 and zenEntries == 2)
occupied.choose("Toggle Zen mode")
assert(occupied.GLOBAL.agent_desk_zen)
custom.json_encode = function(programs)
	assert(programs[6] == "wrapper")
	return "programs"
end
custom.menu("Diagnostics")
assert(window.last.choices[2].label:find("unavailable") and window.last.choices[3].label:find("unknown"))
custom.run_child_process = function(args)
	assert(args[4] == "diagnostics")
	custom.payload = { version = 1, result = { true, false, true, false, true, true } }
	return true, "fixture"
end
custom.menu("Diagnostics")
assert(window.last.choices[3].label:find("found") and window.last.choices[4].label:find("missing"))
assert(window.last.choices[8].label:find("wrapper"))
custom.run_child_process = function()
	custom.GLOBAL.desk_request_1 = 100
	return true, "late"
end
local before = custom.menu("Diagnostics")
assert(window.last == before)
custom.run_child_process = function()
	window.is_focused = function()
		return false
	end
	return true, "late"
end
local original_menu = custom.menu("Diagnostics")
assert(window.last == original_menu, "diagnostics appeared after window lost focus")
w.menu("Git changes and review")
w.run_child_process = function()
	w.payload =
		{ version = 1, result = { branch = "main", added = 2, removed = 1, changed = 1, ahead = 0, behind = 2 } }
	return true, "fixture"
end
w.select(1)
assert(win.last.title:find("0 ahead · 2 behind"))
local recent, _, view = mock.load({
	projects = { { name = "A", path = "/a" }, { name = "B", path = "/b" } },
	connections = { { name = "host", target = "host" } },
})
recent.menu("Open project or connection")
recent.select(2)
recent.select(1)
assert(view.last.cwd == "/b")
recent.menu("Open project or connection")
assert(view.last.choices[1].label:find("/b"))
recent.select(3)
assert(#recent.GLOBAL.agent_desk_recent == 1 and recent.GLOBAL.agent_desk_recent[1] == "/b")
local launcher, _, target =
	mock.load({ projects = { { name = "Demo", path = "/demo", templates = { { name = "dev" } } } } })
local function project_action(label)
	launcher.menu("Open project or connection")
	launcher.select(1)
	launcher.choose(label)
end
project_action("Start agent")
launcher.choose("Claude")
assert(table.concat(target.last.args, " ") == "claude")
project_action("Resume agent")
launcher.choose("Codex")
assert(table.concat(target.last.args, " ") == "codex resume")
launcher.json_encode = function(spec)
	return spec.name
end
launcher.run_child_process = function(args)
	assert(args[4] == "template" and args[5] == "/demo" and args[6] == "dev")
	launcher.payload = { version = 1, result = { session = "dev" } }
	return true, "fixture"
end
project_action("Workspace templates")
launcher.choose("dev")
assert(table.concat(target.last.args, " ") == "tmux attach-session -t =dev:")
launcher.menu("Open workspace template")
launcher.select(1)
launcher.choose("dev")
assert(target.last.cwd == "/demo")
local ids = {
	"menu",
	"attention",
	"back",
	"overview",
	"projects",
	"agent",
	"resume",
	"changes",
	"worktrees",
	"templates",
	"usage",
	"peek",
	"history",
	"prompts",
	"diagnostics",
	"health",
	"zen",
	"inbox",
	"rename",
	"pin",
	"settle",
	"timeline",
}
for _, case in ipairs({ { keys = false, leader = true }, { leader = false } }) do
	local host, config, caller, source, plugin = mock.load({ keys = case.keys }, nil, case.leader)
	assert(#config.keys == 0)
	local palette = host.handlers["augment-command-palette"]()
	assert(#palette == #ids)
	for _, id in ipairs(ids) do
		caller.last = nil
		plugin.actions[id](caller, source)
		assert(caller.last, id)
	end
	for _, entry in ipairs(palette) do
		caller.last = nil
		entry.action(caller, source)
		assert(caller.last, entry.brief)
	end
end
local keyed, bindings, caller, source, api = mock.load({ keys = { inbox = "o", peek = "v", attention = false } })
assert(#bindings.keys == 4)
keyed.run("o")
local text = caller.last.choices[1].label
assert(text:find("No fresh"))
api.actions.inbox(caller, source)
assert(caller.last.choices[1].label == text)
keyed.run("v")
assert(caller.last.choices[1].label:find("preview"))
local _, mapped = mock.load(
	{ keys = { projects = "phys:w" } },
	{ { key = "mapped:w", mods = "LEADER", action = "existing" } }
)
assert(#mapped.keys == 4 and mapped.keys[1].action == "existing")
local host = mock.load()
local installed = { { plugin_dir = "." } }
host.plugin = {
	list = function()
		return installed
	end,
}
local managed = dofile("plugin/init.lua")
assert(managed.apply_to_config({}).actions.menu)
installed[2] = { plugin_dir = "/another/agent-desk" }
local open = io.open
io.open = function(path, mode)
	if path == "/another/agent-desk/plugin/agent_desk.lua" then
		return open("plugin/agent_desk.lua", mode)
	end
	return open(path, mode)
end
local ambiguous = dofile("plugin/init.lua")
local ok, err = pcall(ambiguous.apply_to_config, {})
io.open = open
assert(not ok and err:find("multiple", 1, true) and err:find("root", 1, true))
assert(ambiguous.apply_to_config({}, { root = "." }).actions.inbox)
print("actions OK")
