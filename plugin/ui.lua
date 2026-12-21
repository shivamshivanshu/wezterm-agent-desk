local M = {}
function M.new(ctx)
	local w = ctx.w
	local ui = {}
	local function perform(win, pane, action)
		win:perform_action(action, pane)
	end
	function ui.pick(win, pane, title, rows, accept)
		local choices = {}
		for i, row in ipairs(rows) do
			choices[i] = { id = tostring(i), label = ctx.text.bounded(row.label, 180) }
		end
		if #choices == 0 then
			choices[1] = { id = "0", label = "No entries available" }
		end
		local function choose(window, source, id)
			local row = rows[tonumber(id)]
			if row and accept then
				accept(row, window, source)
			end
		end
		perform(
			win,
			pane,
			w.action.InputSelector({
				title = title,
				choices = choices,
				fuzzy = true,
				action = w.action_callback(choose),
			})
		)
	end
	function ui.message(win, pane, message)
		ui.pick(win, pane, "Agent Desk", { { label = message } })
	end
	function ui.prompt(win, pane, title, accept)
		perform(
			win,
			pane,
			w.action.PromptInputLine({
				description = title,
				action = w.action_callback(function(window, source, value)
					if value and value ~= "" then
						accept(value, window, source)
					end
				end),
			})
		)
	end
	function ui.remember_focus(id)
		local last = ctx.store.agent_desk_focus
		if not last or last.current ~= id then
			ctx.store.agent_desk_focus = { current = id, previous = last and last.current }
		end
	end
	local function promote(cwd)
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
		local rank, order, sorted = {}, {}, {}
		for i, path in ipairs(ctx.store.agent_desk_recent or {}) do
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
		ui.remember_focus(pane:pane_id())
		ui.remember_focus(id)
		if name and not remote then
			promote(cwd)
			ctx.store["agent_desk_origin_" .. id] = { cwd = cwd, session = session }
		end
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
		ui.remember_focus(from)
		ui.remember_focus(focused)
		local origin = ctx.store["agent_desk_origin_" .. focused]
		if origin then
			promote(origin.cwd)
		end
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
