local M = {}
function M.priority(x)
	if x.waiting > 0 then
		return 1, x.wait_age, "WAIT"
	end
	if x.unread > 0 then
		return 2, x.unread_age, "DONE"
	end
	if x.running > 0 then
		return 3, x.run_age, "RUN"
	end
	return 4, nil, "IDLE"
end
function M.agent_phase(row)
	return row.phase == "idle" and row.unread and "done" or row.phase
end
function M.settlement_key(x)
	if x.waiting > 0 then
		return nil
	end
	if x.unread == 0 then
		return true
	end
	if x.unread == 1 and x.rows and #x.rows == x.total then
		for _, row in ipairs(x.rows) do
			if row.unread then
				return row.notice_id
			end
		end
	end
end
local function changed(a, b)
	return a.waiting ~= b.waiting or a.unread ~= b.unread or a.running ~= b.running
end
local function row_changed(prior, row)
	return prior.phase ~= row.phase
		or prior.unread ~= row.unread
		or (prior.notice_id and row.notice_id and prior.notice_id ~= row.notice_id)
end
function M.receive(old, frame, fresh)
	if old and old.server == frame.server then
		if frame.seq <= old.seq then
			return nil
		end
		frame.pin = old.pin
		if fresh and old.settled and not changed(old, frame) and old.settled == M.settlement_key(frame) then
			frame.settled = old.settled
		end
		frame.events = {}
		for _, e in ipairs(old.events or {}) do
			table.insert(frame.events, { seq = e.seq, at = e.at, key = e.key, label = e.label })
		end
	else
		old = nil
		frame.events = {}
	end
	local function append(key, label)
		local history = frame.events
		history[#history + 1] = { seq = frame.seq, at = frame.received, key = key, label = label }
		if #history > 100 then
			table.remove(history, 1)
		end
	end
	if not fresh or not old then
		append("start", old and "Feed resumed after gap" or "Connected")
	end
	if not old or not fresh or changed(old, frame) then
		append("counts", string.format("%d waiting  %d running  %d unread", frame.waiting, frame.running, frame.unread))
	end
	if old and fresh and old.rows and frame.rows then
		local before = {}
		for _, row in ipairs(old.rows) do
			before[row.id] = row
		end
		for _, row in ipairs(frame.rows) do
			local prior = before[row.id]
			if (prior and row_changed(prior, row)) or (not prior and #old.rows == old.total) then
				append("agent-" .. row.id, row.kind .. " " .. M.agent_phase(row))
			end
		end
	end
	return frame
end
local function first(a, b)
	if a.rank ~= b.rank then
		return a.rank < b.rank
	end
	if a.pin ~= b.pin then
		return a.pin
	end
	if a.age ~= b.age then
		return (a.age or -1) > (b.age or -1)
	end
	return a.pane < b.pane
end
function M.groups(sources, now)
	local by_id, result = {}, {}
	for _, view in ipairs(sources) do
		local x = view.frame
		local g = by_id[x.server]
		if not g then
			g = { server = x.server, views = {}, pin = false }
			by_id[x.server] = g
			table.insert(result, g)
		end
		table.insert(g.views, view)
		if not g.frame or g.frame.seq < x.seq or (g.frame.seq == x.seq and x.rows and not g.frame.rows) then
			g.frame = x
		end
		if not g.pane or view.used > g.used or (view.used == g.used and view.id < g.pane) then
			g.pane, g.name, g.used = view.id, view.name, view.used
		end
		if x.pin then
			g.pin = true
		end
	end
	for _, g in ipairs(result) do
		local rank, age, phase = M.priority(g.frame)
		g.rank, g.phase = rank, phase
		g.age = age and (age + now - g.frame.received)
		local key = M.settlement_key(g.frame)
		g.settled = key ~= nil and g.frame.settled == key
		for _, view in ipairs(g.views) do
			local x = view.frame
			if x.seq == g.frame.seq and (x.rows or not g.frame.rows) then
				if x.settled ~= key or M.settlement_key(x) ~= key then
					g.settled = false
					break
				end
			end
		end
	end
	table.sort(result, first)
	return result
end
function M.timeline(groups)
	local entries, seen = {}, {}
	for _, g in ipairs(groups) do
		for _, v in ipairs(g.views) do
			for _, e in ipairs(v.frame.events or {}) do
				local id = table.concat({ g.server, e.seq, e.key }, ":")
				if not seen[id] then
					seen[id] = true
					entries[#entries + 1] = {
						id = id,
						at = e.at,
						label = os.date("%H:%M:%S", e.at) .. "  " .. g.name .. "   " .. e.label,
					}
				end
			end
		end
	end
	table.sort(entries, function(a, b)
		if a.at == b.at then
			return a.id > b.id
		end
		return a.at > b.at
	end)
	return entries
end
return M
