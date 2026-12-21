local M = {}
function M.new(ctx)
	local w = ctx.w
	local ui = {}
	function ui.pick(win, pane, title, rows, accept)
		local choices = {}
		for i, row in ipairs(rows) do
			choices[i] = { id = tostring(i), label = ctx.text.bounded(row.label, 180) }
		end
		if #choices == 0 then
			choices[1] = { id = "0", label = "No entries available" }
		end
		local function choose(_, _, id)
			local row = rows[tonumber(id)]
			if row and accept then
				accept(row)
			end
		end
		win:perform_action(
			w.action.InputSelector({
				title = title,
				choices = choices,
				fuzzy = true,
				action = w.action_callback(choose),
			}),
			pane
		)
	end
	function ui.message(win, pane, message)
		ui.pick(win, pane, "Agent Desk", { { label = message } })
	end
	function ui.prompt(win, pane, title, accept)
		win:perform_action(
			w.action.PromptInputLine({
				description = title,
				action = w.action_callback(function(_, _, value)
					if value and value ~= "" then
						accept(value)
					end
				end),
			}),
			pane
		)
	end
	function ui.remember_focus(id)
		local last = ctx.store.agent_desk_focus
		if not last or last.current ~= id then
			ctx.store.agent_desk_focus = { current = id, previous = last and last.current }
		end
	end
	local function record_switch(from, to, origin)
		ui.remember_focus(from)
		ui.remember_focus(to)
		if not origin then
			return
		end
		local cwd = origin.cwd
		local recent = { cwd }
		for _, path in ipairs(ctx.store.agent_desk_recent or {}) do
			if path ~= cwd then
				recent[#recent + 1] = path
				if #recent == 64 then
					break
				end
			end
		end
		ctx.store.agent_desk_recent = recent
	end
	function ui.ranked(entries)
		local recent = ctx.store.agent_desk_recent
		if #entries < 2 or not recent or #recent == 0 then
			return entries
		end
		local rank, order, sorted = {}, {}, {}
		for i, path in ipairs(recent) do
			rank[path] = i
		end
		for i, entry in ipairs(entries) do
			order[entry] = i
			sorted[i] = entry
		end
		table.sort(sorted, function(a, b)
			local left, right = rank[a.path] or math.huge, rank[b.path] or math.huge
			if left == right then
				return order[a] < order[b]
			end
			return left < right
		end)
		return sorted
	end
	function ui.spawn(win, pane, cwd, args, name, session, remote)
		local ok, _, created = pcall(function()
			return win:mux_window():spawn_tab({ domain = { DomainName = "local" }, cwd = cwd, args = args })
		end)
		if not ok or not created then
			return ui.message(win, pane, "Cannot open local tab · check project and executable")
		end
		local id = created:pane_id()
		local origin
		if name and not remote then
			origin = { cwd = cwd, session = session }
			ctx.store["agent_desk_origin_" .. id] = origin
		end
		record_switch(pane:pane_id(), id, origin)
		if name then
			ctx.store["agent_desk_project_" .. id] = ctx.text.bounded(name, 70)
		end
		return id
	end
	function ui.focus(source, pane, window_id)
		local from = source:pane_id()
		local ok, focused = pcall(function()
			local gui = w.gui.gui_window_for_mux_window(window_id)
			if not gui then
				return false
			end
			pane:activate()
			gui:focus()
			return pane:pane_id()
		end)
		if not ok or not focused then
			return false
		end
		record_switch(from, focused, ctx.store["agent_desk_origin_" .. focused])
		return true
	end
	function ui.visit_tabs(visit)
		for _, win in ipairs(w.mux.all_windows()) do
			for _, tab in ipairs(win:tabs()) do
				local match = visit(win, tab)
				if match then
					return match, win
				end
			end
		end
	end
	function ui.visit_panes(visit)
		return ui.visit_tabs(function(win, tab)
			for _, pane in ipairs(tab:panes()) do
				local match = visit(pane, win)
				if match then
					return match
				end
			end
		end)
	end
	function ui.managed_dirs()
		local result = {}
		ui.visit_panes(function(pane)
			local record = ctx.store["agent_desk_origin_" .. pane:pane_id()]
			if record then
				result[#result + 1] = record.cwd
			end
		end)
		return result
	end
	function ui.find(cwd, session)
		return ui.visit_panes(function(pane)
			local record = ctx.store["agent_desk_origin_" .. pane:pane_id()]
			if record and record.cwd == cwd and (not session or session == record.session) then
				return pane
			end
		end)
	end
	return ui
end
return M
