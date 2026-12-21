local M = {}
local default_agents = {
	{ name = "Claude", kind = "claude", args = { "claude" }, resume = { "--resume" } },
	{ name = "Codex", kind = "codex", args = { "codex" }, resume = { "resume" } },
}
function M.new(ctx)
	local ui, w, opts = ctx.ui, ctx.w, ctx.opts
	local P = { agents = opts.agents or default_agents }
	P.roots = opts.projects or { { name = "Home", path = w.home_dir } }
	for _, project in ipairs(P.roots) do
		assert(
			type(project.name) == "string" and type(project.path) == "string" and project.path:sub(1, 1) == "/",
			"Projects need a name and absolute path"
		)
	end
	local function project_rows()
		local rows = {}
		for _, project in ipairs(ui.ranked(P.roots)) do
			table.insert(rows, { label = project.name .. "   " .. project.path, project = project })
		end
		return rows
	end
	function P.select(win, pane, accept)
		ui.pick(win, pane, "Choose local project", project_rows(), function(row)
			accept(row.project)
		end)
	end
	function P.resume_args(agent)
		local args = { table.unpack(agent.args) }
		for _, arg in ipairs(agent.resume) do
			table.insert(args, arg)
		end
		return args
	end
	function P.agent(win, pane, project, resume)
		local rows = {}
		for _, agent in ipairs(P.agents) do
			if not resume or agent.resume then
				table.insert(rows, { label = agent.name, agent = agent })
			end
		end
		ui.pick(win, pane, (resume and "Resume in " or "Start in ") .. project.name, rows, function(row)
			local args = resume and P.resume_args(row.agent) or row.agent.args
			ui.spawn(win, pane, project.path, args, project.name)
		end)
	end
	function P.resume(win, pane, project)
		P.agent(win, pane, project, true)
	end
	function P.templates(win, pane, root)
		local rows = {}
		for _, spec in ipairs(root.templates or {}) do
			rows[#rows + 1] = { label = spec.name, spec = spec }
		end
		if #rows == 0 then
			return ui.message(win, pane, "No templates configured for this project")
		end
		ui.pick(win, pane, "tmux workspace", rows, function(row)
			local tmux = ctx.tools.tmux
			local open, owner = ui.find(root.path, row.spec.name)
			if open and ui.focus(pane, open, owner:window_id()) then
				return
			end
			local data = ctx.helper.query(win, pane, "template", root.path, w.json_encode(row.spec), tmux)
			if data then
				ui.spawn(
					win,
					pane,
					root.path,
					{ tmux, "attach-session", "-t", "=" .. data.session .. ":" },
					root.name,
					data.session
				)
			end
		end)
	end
	function P.open(win, pane, project)
		local rows = {
			{ label = "Shell", args = opts.shell },
			{ label = "Neovim", args = ctx.tools.editor },
			{ label = "tmux", args = { ctx.tools.tmux, "new-session", "-c", project.path } },
			{ label = "Start agent", run = P.agent },
			{ label = "Resume agent", run = P.resume },
			{ label = "Git changes and review", run = ctx.git.stats },
			{ label = "Worktrees", run = ctx.git.trees },
		}
		if project.templates then
			rows[#rows + 1] = { label = "Workspace templates", run = P.templates }
		end
		local prior = ui.find(project.path)
		if prior then
			table.insert(rows, 1, {
				label = "Focus open view",
				run = function()
					local current, owner_now = ui.find(project.path)
					if not current or current:pane_id() ~= prior:pane_id() then
						return ui.message(win, pane, "View closed")
					end
					if not ui.focus(pane, current, owner_now:window_id()) then
						ui.message(win, pane, "View unavailable")
					end
				end,
			})
		end
		ui.pick(win, pane, project.name, rows, function(row)
			if row.run then
				row.run(win, pane, project)
			else
				ui.spawn(win, pane, project.path, row.args, project.name)
			end
		end)
	end
	function P.launch(win, pane)
		local rows = project_rows()
		for _, host in ipairs(opts.connections or {}) do
			table.insert(rows, { label = "SSH   " .. host.name, host = host })
		end
		ui.pick(win, pane, "Projects and connections", rows, function(row)
			if row.host then
				ui.spawn(win, pane, w.home_dir, { "ssh", "--", row.host.target }, row.host.name, nil, true)
			else
				P.open(win, pane, row.project)
			end
		end)
	end
	return P
end
return M
