local M = {}
function M.new(ctx)
	local w, ui, opts, helper = ctx.w, ctx.ui, ctx.opts, ctx.helper
	local api = {}
	function api.diagnostics(win, pane)
		local names, programs = {}, {}
		local function check(label, command)
			names[#names + 1] = label
			programs[#programs + 1] = command or ""
		end
		check("Git", "git")
		check("tmux", ctx.tools.tmux)
		check("Review", ctx.tools.review)
		check("Editor", ctx.tools.editor[1])
		check("SSH", "ssh")
		for _, agent in ipairs(ctx.projects.agents) do
			check(agent.name, agent.args[1])
		end
		if opts.preview_command then
			check("Preview", opts.preview_command[1])
		end

		local available, err = helper.request(win, pane, "diagnostics", w.json_encode(programs))
		if not available and not err then
			return
		end
		local rows = ctx.inbox.health_rows()
		local function add(label, value)
			rows[#rows + 1] = { label = label .. "   " .. value }
		end
		add("Local helper", err or "available")
		for i, label in ipairs(names) do
			local status = "unknown"
			if available then
				status = available[i] and "found" or "missing"
			end
			add(label .. " · " .. programs[i], status)
		end
		add("Local preview", opts.preview_command and "configured" or "not configured")
		add("History", opts.history and "configured" or "off")
		add("Prompt search", opts.history and opts.prompt_search == true and "enabled" or "off")
		add("Usage file", opts.usage_file and "configured" or "not configured")
		ui.pick(win, pane, "Diagnostics · local capabilities and feeds", rows)
	end
	function api.usage(win, pane)
		if not opts.usage_file then
			return ui.message(win, pane, "Usage unavailable · configure a local usage_file or use provider status")
		end
		local windows = helper.query(win, pane, "usage", opts.usage_file)
		if windows then
			local rows = {}
			for _, label in ipairs(windows) do
				rows[#rows + 1] = { label = label }
			end
			ui.pick(win, pane, "Provider measurements · local time", rows)
		end
	end
	function api.peek(win, pane)
		if opts.preview_command then
			return helper.view(win, pane, "preview", w.json_encode(opts.preview_command))
		end
		ui.message(win, pane, "Local preview extension not configured · use the tmux peek shortcut on the target host")
	end
	function api.history(win, pane, mode)
		if not opts.history or (mode == "prompts" and opts.prompt_search ~= true) then
			return ui.message(win, pane, "Local history search is opt-in · native resume is available separately")
		end
		local sources = {}
		for _, agent in ipairs(ctx.projects.agents) do
			local kind = agent.kind
			if kind and opts.history[kind] and agent.resume then
				sources[kind] = { root = opts.history[kind], resume = ctx.projects.resume_args(agent) }
			end
		end
		if not next(sources) then
			return ui.message(win, pane, "No matching history source and resume profile")
		end
		ctx.projects.select(win, pane, function(project)
			helper.view(win, pane, "history", project.path, w.json_encode(sources), mode)
		end)
	end
	return api
end
return M
