local M = {}
local colors = { "#fb4934", "#689d6a", "#d79921" }
function M.new(ctx)
	local w, inbox, state = ctx.w, ctx.inbox, ctx.state
	local R = {}
	local function tabkey(id)
		return "agent_desk_tab_" .. id
	end
	local function visible(rank)
		return colors[rank] and (rank == 1 or not ctx.store.agent_desk_zen)
	end
	function R.tab_prefix(tab)
		local entry = ctx.store[tabkey(tab.tab_id)]
		local frame = entry and inbox.get(entry.id) or inbox.get(tab.active_pane.pane_id)
		local parts = {}
		if frame then
			local rank, age = state.priority(frame)
			if visible(rank) then
				table.insert(parts, { Background = { Color = colors[rank] } })
				table.insert(parts, { Text = "  " })
				table.insert(parts, { Attribute = { Intensity = "Normal" } })
				table.insert(parts, { Background = { Color = "Default" } })
				local elapsed = age and inbox.duration(age + ctx.now() - frame.received) .. " " or ""
				table.insert(parts, { Text = " " .. elapsed })
			end
		end
		return parts
	end
	function R.title(tab, _, _, _, _, max_width)
		local prefix = R.tab_prefix(tab)
		local pane = tab.active_pane
		local title = tab.tab_title
		if not title or title == "" then
			title = ctx.store["agent_desk_project_" .. pane.pane_id] or pane.title
		end
		local origin = ctx.store["agent_desk_origin_" .. pane.pane_id]
		local info = origin and ctx.store["agent_desk_stats_" .. origin.cwd]
		if info and ctx.now() - info.at <= 30 and not (tab.tab_title and tab.tab_title ~= "") then
			title = title .. " · " .. info.branch
		end
		local label = (pane.is_zoomed and "[Z] " or "") .. ctx.text.clean(title)
		if #prefix == 0 then
			return w.truncate_right(" " .. label .. " ", max_width)
		end
		table.insert(prefix, { Text = w.truncate_right(label .. " ", math.max(1, max_width - 9)) })
		return prefix
	end
	function R.right_summary()
		local g = inbox.groups()[1]
		if not g or not visible(g.rank) then
			return ""
		end
		local elapsed = g.age and " " .. inbox.duration(g.age) or ""
		return w.format({
			{ Foreground = { Color = colors[g.rank] } },
			{ Text = " " .. g.name .. "  " .. g.phase .. elapsed .. "  " },
		})
	end
	function R.update(win, pane)
		inbox.touch(win, pane)
		for _, tab in ipairs(win:mux_window():tabs()) do
			local best, rank = nil, math.huge
			for _, p in ipairs(tab:panes()) do
				local id = p:pane_id()
				local frame = inbox.get(id)
				local priority = frame and state.priority(frame)
				if priority and priority < rank then
					best, rank = id, priority
					if rank == 1 then
						break
					end
				end
			end
			local k = tabkey(tab:tab_id())
			local prior = ctx.store[k]
			if (prior and prior.id) ~= best then
				ctx.store[k] = best and { id = best }
			end
		end
		if ctx.opts.status ~= false then
			win:set_right_status(R.right_summary())
		end
	end
	return R
end
return M
