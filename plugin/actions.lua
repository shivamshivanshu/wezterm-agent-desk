local M = {}
local defaults = { menu = "o", attention = "a", back = "b", overview = "w" }
local function key_name(key)
	return key:gsub("^mapped:", ""):gsub("^phys:", ""):lower()
end
function M.new(ctx)
	local w, ui, P = ctx.w, ctx.ui, ctx.projects
	local registry, actions = {}, {}
	local function add(id, label, handler)
		local function run(window, pane)
			handler(window, pane)
		end
		actions[id] = run
		registry[#registry + 1] = { id = id, label = label, run = run, action = w.action_callback(run) }
	end
	local function with_project(fn)
		return function(win, pane)
			P.select(win, pane, function(project)
				fn(win, pane, project)
			end)
		end
	end
	add("back", "Jump back", ctx.navigation.back)
	add("overview", "Workspace overview", ctx.navigation.overview)
	add("projects", "Open project or connection", P.launch)
	add("agent", "Start agent", with_project(P.agent))
	add("resume", "Resume session", with_project(P.resume))
	add("changes", "Git changes and review", with_project(ctx.git.stats))
	add("worktrees", "Manage worktrees", with_project(ctx.git.trees))
	add("templates", "Open workspace template", with_project(P.templates))
	add("usage", "Usage and limits", ctx.extra.usage)
	add("peek", "Peek · preview local agent", ctx.extra.peek)
	add("history", "Find local sessions", function(win, pane)
		ctx.extra.history(win, pane, "sessions")
	end)
	add("prompts", "Search local prompt excerpts", function(win, pane)
		ctx.extra.history(win, pane, "prompts")
	end)
	local I = ctx.inbox
	add("diagnostics", "Diagnostics", ctx.extra.diagnostics)
	add("health", "Connection health", I.health)
	add("zen", "Toggle Zen mode", function(win, pane)
		ctx.store.agent_desk_zen = not ctx.store.agent_desk_zen
		ui.message(
			win,
			pane,
			ctx.store.agent_desk_zen and "Zen on · waiting indicators only" or "Zen off · all indicators"
		)
	end)
	add("attention", "Focus waiting or unread work", I.attention)
	add("inbox", "Agent inbox · connected servers", I.show)
	add("rename", "Name this view", I.rename)
	add("pin", "Pin or unpin server", function(win, pane)
		I.toggle(win, pane, "pin")
	end)
	add("settle", "Settle or restore server", function(win, pane)
		I.toggle(win, pane, "settled")
	end)
	add("timeline", "Activity timeline", I.timeline)
	add("menu", "All actions", function(win, pane)
		local items = {}
		for _, entry in ipairs(registry) do
			if entry.id ~= "menu" then
				table.insert(items, entry)
			end
		end
		ui.pick(win, pane, "Agent Desk", items, function(item)
			item.run(win, pane)
		end)
	end)
	local function commands()
		local result = {}
		for _, entry in ipairs(registry) do
			result[#result + 1] = { brief = "Agent Desk · " .. entry.label, action = entry.action }
		end
		return result
	end
	local function install(config)
		w.on("augment-command-palette", commands)
		if not config.leader or ctx.opts.keys == false then
			return
		end
		local keys, taken = config.keys or {}, {}
		for _, bind in ipairs(keys) do
			if bind.mods == "LEADER" then
				taken[key_name(bind.key)] = true
			end
		end
		local function bind(entry, key)
			local name = key_name(key)
			if taken[name] then
				w.log_warn("Agent Desk skipped occupied leader " .. key)
				return
			end
			keys[#keys + 1] = { key = key, mods = "LEADER", action = entry.action }
			taken[name] = true
		end
		local overrides = ctx.opts.keys or {}
		for _, entry in ipairs(registry) do
			local key = overrides[entry.id]
			if key then
				bind(entry, key)
			end
		end
		for _, entry in ipairs(registry) do
			local key = defaults[entry.id]
			if key and overrides[entry.id] == nil then
				bind(entry, key)
			end
		end
		config.keys = keys
	end
	return { actions = actions, commands = commands, install = install }
end
return M
