local mock = require("tests.mock")
local w, _, win, p = mock.load()
local activated, focused
local function source(id)
	return {
		pane_id = function()
			return id
		end,
		activate = function()
			activated = id
		end,
	}
end
local panes = { source(1), source(2), source(3) }
local tab = {
	panes = function()
		return panes
	end,
}
local mux = {
	tabs = function()
		return { tab }
	end,
	window_id = function()
		return 4
	end,
}
local scans = 0
w.mux.all_windows = function()
	scans = scans + 1
	return { mux }
end
w.gui.gui_window_for_mux_window = function(id)
	assert(id == 4)
	return {
		focus = function()
			focused = true
		end,
	}
end
local function receive(id, server, waiting)
	w.payload = {
		v = 1,
		server = server,
		seq = 1,
		waiting = waiting,
		running = 0,
		unread = 0,
		oldest_waiting_s = waiting > 0 and id or nil,
	}
	w.handlers["user-var-changed"](win, panes[id], "TMUX_AGENT_DESK_V1", "fixture")
end
receive(1, "111111111111111111111111", 0)
receive(2, "222222222222222222222222", 1)
receive(3, "222222222222222222222222", 1)
w.menu("Agent inbox · connected servers")
assert(#win.last.choices == 2 and win.last.choices[1].label:match("WAIT"))
local title = w.handlers["format-tab-title"]
local tabinfo = { tab_id = 9, active_pane = { pane_id = 2, title = "Terminal" } }
local function prefix()
	local result = title(tabinfo, nil, nil, nil, nil, 50)
	if type(result) == "table" then
		assert(result[2].Text == "▎" and result[3].Foreground.Color == "Default")
		return result[1].Foreground.Color
	end
end
w.menu("Toggle Zen mode")
assert(prefix() == "#e6ae68")
w.run("a")
assert(activated == 2 and focused)
panes[2].activate = function()
	error("closed during activation")
end
w.run("a")
assert(activated == 3)
local function timeline()
	scans = 0
	w.menu("Activity timeline")
	assert(scans == 1, "timeline rescanned the mux " .. scans .. " times")
	return win.last.choices
end
local function disconnect(id)
	w.handlers["user-var-changed"](win, panes[id], "TMUX_AGENT_DESK_V1", "")
end
disconnect(2)
local mixed = timeline()
assert(#mixed == 4 and not mixed[1].label:find("Disconnected"))
disconnect(1)
local expired = timeline()
assert(#expired == 5 and expired[1].label:find("Pane 1   Disconnected"))
w.select(1)
w.select(2)
w.menu("Agent inbox · connected servers")
panes = { panes[1] }
activated = nil
w.select(1)
assert(not activated)
assert(win.last.choices[1].label:match("No live"))
local function update(seq, rows)
	w.payload = {
		v = 1,
		server = "111111111111111111111111",
		seq = seq,
		waiting = 0,
		running = rows[1] and rows[1].phase == "working" and 1 or 0,
		omitted = 0,
		unread = 0,
		total = #rows,
		rows = rows,
	}
	w.handlers["user-var-changed"](win, p, "TMUX_AGENT_DESK_V1", "fixture")
end
update(2, { { id = "444444444444444444444444", kind = "codex", phase = "idle", unread = false, elapsed_s = 4 } })
w.menu("Agent inbox · connected servers")
assert(#win.last.choices == 2)
update(3, {})
w.select(2)
assert(not activated and win.last.choices[1].label:find("no longer"))
for seq = 4, 110 do
	update(seq, {
		{
			id = "444444444444444444444444",
			kind = "codex",
			phase = seq % 2 == 0 and "idle" or "working",
			unread = false,
			elapsed_s = 4,
		},
	})
end
disconnect(1)
assert(#timeline() == 100)
w.menu("Agent inbox · connected servers")
assert(win.last.choices[1].label:find("No fresh"))
local function health()
	w.menu("Connection health")
	return win.last.choices
end
local cleared = w.GLOBAL.agent_desk_v1_1
assert(cleared.cleared and cleared.received > 0 and health()[1].label:find("Disconnected"))
update(110, {})
assert(health()[1].label:find("Disconnected"))
update(111, { { id = "555555555555555555555555", kind = "codex", phase = "working", elapsed_s = 0, unread = false } })
tabinfo.active_pane.pane_id = 1
assert(not prefix())
w.menu("Toggle Zen mode")
assert(prefix() == "#83a598")
panes[2] = source(99)
assert(#health() == 1 and health()[1].label:find("Connected"))
w.GLOBAL.agent_desk_v1_1.received = os.time() - 30
assert(health()[1].label:find("Stale"))
panes = { source(99) }
assert(health()[1].label == "No feed observed")
tab.tab_id = function()
	return 9
end
win.mux_window = function()
	return mux
end
win.set_right_status = function() end
panes = { p, source(2), source(3) }
w.payload =
	{ v = 1, server = "222222222222222222222222", seq = 2, waiting = 1, oldest_waiting_s = 4, running = 0, unread = 0 }
w.handlers["user-var-changed"](win, panes[2], "TMUX_AGENT_DESK_V1", "fixture")
receive(3, "333333333333333333333333", 1)
local tick = w.handlers["update-status"]
tick(win, p)
local cached = w.GLOBAL.agent_desk_tab_9
assert(cached.id == 2)
tick(win, p)
assert(w.GLOBAL.agent_desk_tab_9 == cached, "unchanged tab was rewritten")
w.GLOBAL.agent_desk_v1_2.received = os.time() - 30
tick(win, p)
assert(w.GLOBAL.agent_desk_tab_9.id == 3)
panes = { p }
tick(win, p)
assert(w.GLOBAL.agent_desk_tab_9 == nil)
w.payload = { v = 1, server = string.rep("6", 24), seq = 1, waiting = 0, running = 1, unread = 0 }
w.handlers["user-var-changed"](win, p, "TMUX_AGENT_DESK_V1", "fixture")
assert(prefix() == "#83a598")
assert(not title(tabinfo, nil, nil, nil, nil, 50)[4].Text:match("%d"))
local status
win.set_right_status = function(_, value)
	status = value
end
tick(win, p)
assert(status:find("RUN") and not status:match("RUN%s+%d"))
w.menu("Agent inbox · connected servers")
assert(win.last.choices[1].label:find("RUN") and not win.last.choices[1].label:match("RUN%s+%d+s"))
w.menu("Settle or restore server")
assert(w.GLOBAL.agent_desk_v1_1.settled)
w.payload.seq = 2
w.payload.waiting = 1
w.payload.oldest_waiting_s = 0
w.handlers["user-var-changed"](win, p, "TMUX_AGENT_DESK_V1", "fixture")
assert(not w.GLOBAL.agent_desk_v1_1.settled)
w.payload.seq = 3
w.payload.total = 8
w.payload.waiting = 7
w.payload.omitted = 7
w.payload.rows = {
	{ id = string.rep("c", 24), kind = "codex", phase = "waiting", reason = "approval", elapsed_s = 0, unread = false },
}
w.handlers["user-var-changed"](win, p, "TMUX_AGENT_DESK_V1", "fixture")
w.menu("Agent inbox · connected servers")
local choices = win.last.choices
assert(#choices == 3 and choices[1].label:find("7 waiting   1 running"))
assert(choices[2].label:find("approval") and choices[3].label:find("+7 more in tmux", 1, true))
w.payload = { v = 1, server = string.rep("6", 24), seq = 4, waiting = 0, running = 0, unread = 1, oldest_unread_s = 0 }
w.handlers["user-var-changed"](win, p, "TMUX_AGENT_DESK_V1", "fixture")
assert(prefix() == "#8ec07c")
w.menu("Settle or restore server")
assert(win.last.choices[1].label:find("requires full detail") and not w.GLOBAL.agent_desk_v1_1.settled)
w.payload.seq, w.payload.total, w.payload.omitted = 5, 1, 0
w.payload.rows = {
	{
		id = string.rep("a", 24),
		kind = "codex",
		phase = "idle",
		elapsed_s = 0,
		unread = true,
		notice_id = string.rep("b", 24),
	},
}
w.handlers["user-var-changed"](win, p, "TMUX_AGENT_DESK_V1", "fixture")
w.menu("Settle or restore server")
assert(w.GLOBAL.agent_desk_v1_1.settled == w.payload.rows[1].notice_id)
w.payload.seq, w.payload.rows, w.payload.total, w.payload.omitted = 6, nil, nil, nil
w.handlers["user-var-changed"](win, p, "TMUX_AGENT_DESK_V1", "fixture")
assert(not w.GLOBAL.agent_desk_v1_1.settled)
print("views OK")
