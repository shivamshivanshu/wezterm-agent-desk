local M = {}
function M.new(ctx)
	local w, ui, state, feed, store = ctx.w, ctx.ui, ctx.state, ctx.feed, ctx.store
	local api = {}
	local function key(id)
		return "agent_desk_v1_" .. id
	end
	local function name(id)
		return ctx.text.bounded(store[key(id) .. "_name"] or ("Pane " .. id), 40)
	end
	function api.receive(_, pane, var, value)
		if var ~= feed.variable then
			return
		end
		local k = key(pane:pane_id())
		if value == "" then
			if store[k] then
				store[k].cleared = true
			end
			return
		end
		local now = ctx.now()
		local decoded = feed.decode(value, now, w.json_parse)
		if not decoded then
			return
		end
		local old = store[k]
		local next_frame = state.receive(old, decoded, feed.fresh(old, now))
		if next_frame then
			store[k] = next_frame
		end
	end
	function api.get(id)
		local frame = store[key(id)]
		if feed.fresh(frame, ctx.now()) then
			return frame
		end
	end
	function api.groups(include_stale)
		local views, now = {}, ctx.now()
		for _, win in ipairs(w.mux.all_windows()) do
			for _, tab in ipairs(win:tabs()) do
				for _, pane in ipairs(tab:panes()) do
					local id = pane:pane_id()
					local x = store[key(id)]
					if x and (include_stale or feed.fresh(x, now)) then
						views[#views + 1] = {
							frame = x,
							id = id,
							name = name(id),
							used = store[key(id) .. "_used"] or 0,
							window = win:window_id(),
							pane = pane,
						}
					end
				end
			end
		end
		return state.groups(views, now)
	end
	function api.prune()
		local now = ctx.now()
		if store.desk_checked_at and now - store.desk_checked_at < 10 then
			return
		end
		local active = {}
		for _, win in ipairs(w.mux.all_windows()) do
			for _, tab in ipairs(win:tabs()) do
				active["t" .. tab:tab_id()] = true
				for _, p in ipairs(tab:panes()) do
					active["p" .. p:pane_id()] = true
				end
			end
		end
		for tag, _ in pairs(store.desk_known or {}) do
			if not active[tag] then
				local id = tag:sub(2)
				if tag:sub(1, 1) == "t" then
					store["agent_desk_tab_" .. id] = nil
				else
					for _, suffix in ipairs({ "", "_name", "_used" }) do
						store[key(id) .. suffix] = nil
					end
					for _, prefix in ipairs({ "agent_desk_origin_", "agent_desk_project_", "desk_request_" }) do
						store[prefix .. id] = nil
					end
				end
			end
		end
		store.desk_known = active
		store.desk_checked_at = now
	end
	function api.touch(win, pane)
		api.prune()
		local active = win:is_focused() and win:active_pane()
		if active and active:pane_id() == pane:pane_id() then
			ui.remember_focus(pane:pane_id())
			local k = key(pane:pane_id()) .. "_used"
			if store[k] ~= ctx.now() then
				store[k] = ctx.now()
			end
		end
	end
	local function find(server)
		for _, g in ipairs(api.groups()) do
			if g.server == server then
				return g
			end
		end
	end
	local function focus(win, pane, g, agent)
		if agent and g then
			local present = false
			for _, row in ipairs(g.frame.rows or {}) do
				if row.id == agent then
					present = true
				end
			end
			if not present then
				return ui.message(win, pane, "Agent no longer listed · reopen the picker")
			end
		end
		if g then
			table.sort(g.views, function(a, b)
				return a.used > b.used
			end)
			for _, v in ipairs(g.views) do
				if ui.focus(pane, v.pane, v.window) then
					return
				end
			end
		end
		ui.message(win, pane, "No live GUI view for this server")
	end
	function api.attention(win, pane)
		local best
		for _, g in ipairs(api.groups()) do
			if g.rank < 3 and (not best or g.rank < best.rank or (g.rank == best.rank and g.age > best.age)) then
				best = g
			end
		end
		if best then
			focus(win, pane, best)
		else
			ui.message(win, pane, "No pending requests or unread work")
		end
	end
	local function duration(s)
		if s < 60 then
			return s .. "s"
		end
		if s < 3600 then
			return math.floor(s / 60) .. "m"
		end
		return math.floor(s / 3600) .. "h"
	end
	api.duration = duration
	function api.show(win, pane, all)
		local rows, hidden = {}, 0
		for _, g in ipairs(api.groups()) do
			local x = g.frame
			if g.settled and not all then
				hidden = hidden + 1
			else
				local label = string.format(
					"%s%s   %s  %s   %d waiting   %d running   %d unread",
					g.pin and "* " or "",
					g.name,
					g.phase,
					g.rank < 4 and duration(g.age) or "",
					x.waiting,
					x.running,
					x.unread
				)
				rows[#rows + 1] = { label = label, server = g.server }
				for _, r in ipairs(x.rows or {}) do
					local phase = r.phase == "idle" and r.unread and "done" or r.phase
					rows[#rows + 1] = {
						server = g.server,
						agent = r.id,
						label = "    "
							.. g.name
							.. "    "
							.. r.kind
							.. "   "
							.. phase
							.. "  "
							.. (r.reason or "")
							.. "  "
							.. duration(r.age + ctx.now() - x.received),
					}
				end
				if x.rows and x.total > #x.rows then
					rows[#rows + 1] = { label = "    +" .. (x.total - #x.rows) .. " more in tmux", server = g.server }
				end
			end
		end
		if hidden > 0 then
			rows[#rows + 1] = { label = "Earlier (" .. hidden .. ")", earlier = true }
		end
		if #rows == 0 then
			ui.message(win, pane, "No fresh tmux feed · enable the host publisher")
			return
		end
		ui.pick(win, pane, "Connected servers · Enter focuses the terminal", rows, function(row)
			if row.earlier then
				api.show(win, pane, true)
			else
				focus(win, pane, find(row.server), row.agent)
			end
		end)
	end
	function api.rename(win, pane)
		local k = key(pane:pane_id()) .. "_name"
		ui.prompt(win, pane, "Local name for this view", function(s)
			store[k] = ctx.text.bounded(s, 40)
		end)
	end
	function api.toggle(win, pane, field)
		local x = api.get(pane:pane_id())
		local g = x and find(x.server)
		if not g then
			return ui.message(win, pane, "No active feed in this pane")
		end
		if field == "settled" and not state.can_settle(g.frame) then
			return ui.message(win, pane, "Only quiet or individually identified completed work can be settled")
		end
		for _, v in ipairs(g.views) do
			local frame = v.frame
			frame[field] = not g[field]
			store[key(v.id)] = frame
		end
	end
	function api.health_rows()
		local rows, now = {}, ctx.now()
		for _, group in ipairs(api.groups(true)) do
			for _, view in ipairs(group.views) do
				local frame = view.frame
				local status = frame.cleared and "Disconnected" or (feed.fresh(frame, now) and "Connected" or "Stale")
				local age = now - frame.received
				local last = age < 0 and "unknown" or duration(age) .. " ago"
				rows[#rows + 1] = { label = string.format("%s   %s   last heartbeat %s", view.name, status, last) }
			end
		end
		if #rows == 0 then
			rows[1] = { label = "No feed observed" }
		end
		return rows
	end
	function api.health(win, pane)
		ui.pick(win, pane, "Connection health · publisher feeds", api.health_rows())
	end
	function api.timeline(win, pane)
		local groups = api.groups(true)
		local events = state.timeline(groups)
		local now = ctx.now()
		for _, g in ipairs(groups) do
			local connected = false
			for _, view in ipairs(g.views) do
				if feed.fresh(view.frame, now) then
					connected = true
					break
				end
			end
			if not connected then
				table.insert(events, 1, { label = g.name .. "   Disconnected or expired" })
			end
		end
		while #events > 100 do
			table.remove(events)
		end
		ui.pick(win, pane, "Activity · latest first", events)
	end
	return api
end
return M
