local M = {}
function M.new(ctx)
	local ui, w = ctx.ui, ctx.w
	local api = {}
	local function visit_tabs(visit)
		for _, window in ipairs(w.mux.all_windows()) do
			for _, tab in ipairs(window:tabs()) do
				if visit(window:window_id(), tab) then
					return true
				end
			end
		end
	end
	local function jump(win, source, id, row)
		local focused = visit_tabs(function(owner, tab)
			if row then
				if owner ~= row.window or tab:tab_id() ~= row.tab then
					return
				end
				local active = tab:active_pane()
				return active and active:pane_id() == id and ui.focus(source, active, owner)
			end
			for _, pane in ipairs(tab:panes()) do
				if pane:pane_id() == id then
					return ui.focus(source, pane, owner)
				end
			end
		end)
		if not focused then
			ui.message(win, source, "View unavailable · reopen the overview")
		end
	end
	function api.back(win, pane)
		local last = ctx.store.agent_desk_focus
		local id = last and last.current
		if id == pane:pane_id() then
			id = last.previous
		end
		if not id then
			return ui.message(win, pane, "No previous view")
		end
		jump(win, pane, id)
	end
	function api.overview(win, pane)
		local rows = {}
		visit_tabs(function(owner, tab)
			local active = tab:active_pane()
			if not active then
				return
			end
			local id = active:pane_id()
			local title = tab:get_title()
			if not title or title == "" then
				title = ctx.store["agent_desk_project_" .. id] or active:get_title()
			end
			rows[#rows + 1] = {
				window = owner,
				tab = tab:tab_id(),
				id = id,
				label = string.format("Window %d   Tab %d   %s", owner, tab:tab_id(), ctx.text.bounded(title, 120)),
			}
		end)
		ui.pick(win, pane, "Workspace overview", rows, function(row)
			jump(win, pane, row.id, row)
		end)
	end
	return api
end
return M
