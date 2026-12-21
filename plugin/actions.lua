local M = {}
function M.new(ctx)
	local w, ui, P = ctx.w, ctx.ui, ctx.projects
	local registry = {}
	local function add(id, label, key, run)
		registry[#registry + 1] = {
			id = id,
			label = label,
			key = key,
			run = run,
			action = w.action_callback(function(win, pane)
				run(win, pane)
			end),
		}
	end
	local function with_project(fn)
		return function(win, pane)
			P.select(win, pane, function(project)
				fn(win, pane, project)
			end)
		end
	end
	add("back", "Jump back", "b", ctx.navigation.back)
	add("overview", "Workspace overview", "w", ctx.navigation.overview)
	add("projects", "Open project or connection", "p", P.launch)
	add("agent", "Start agent", nil, with_project(P.agent))
	add(
		"resume",
		"Resume session",
		"s",
		with_project(function(win, pane, project)
			P.agent(win, pane, project, true)
		end)
	)
	add("changes", "Git changes and review", "d", with_project(ctx.git.stats))
	add("worktrees", "Manage worktrees", nil, with_project(ctx.git.trees))
	add("templates", "Open workspace template", nil, with_project(ctx.git.templates))
	add("usage", "Usage and limits", nil, ctx.extra.usage)
	add("peek", "Preview local agent", "v", ctx.extra.peek)
	add("history", "Find local sessions", nil, function(win, pane)
		ctx.extra.history(win, pane, "sessions")
	end)
	add("prompts", "Search local prompt excerpts", nil, function(win, pane)
		ctx.extra.history(win, pane, "prompts")
	end)
	local I = ctx.inbox
	add("diagnostics", "Diagnostics", nil, ctx.extra.diagnostics)
	add("health", "Connection health", nil, I.health)
	add("zen", "Toggle Zen mode", "z", function(win, pane)
		ctx.store.agent_desk_zen = not ctx.store.agent_desk_zen
		ui.message(
			win,
			pane,
			ctx.store.agent_desk_zen and "Zen on · waiting indicators only" or "Zen off · all indicators"
		)
	end)
	add("attention", "Focus waiting or unread work", "a", I.attention)
	add("inbox", "Connected servers", "g", I.show)
	add("rename", "Name this view", nil, I.rename)
	add("pin", "Pin or unpin server", nil, function(win, pane)
		I.toggle(win, pane, "pin")
	end)
	add("settle", "Settle or restore server", nil, function(win, pane)
		I.toggle(win, pane, "settled")
	end)
	add("timeline", "Activity timeline", nil, I.timeline)
	add("menu", "All actions", "o", function(win, pane)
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
				taken[bind.key:gsub("^mapped:", ""):gsub("^phys:", ""):lower()] = true
			end
		end
		for _, entry in ipairs(registry) do
			local key = (ctx.opts.keys or {})[entry.id]
			if key == nil then
				key = entry.key
			end
			if key then
				if taken[key:lower()] then
					w.log_warn("Agent Desk skipped occupied leader " .. key)
				else
					keys[#keys + 1] = { key = key, mods = "LEADER", action = entry.action }
					taken[key:lower()] = true
				end
			end
		end
		config.keys = keys
	end
	return { commands = commands, install = install }
end
return M
