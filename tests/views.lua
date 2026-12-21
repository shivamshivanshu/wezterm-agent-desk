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
	w.payload = { version = 1, server = server, seq = 1, waiting = waiting, running = 0, unread = 0, wait_age = id }
	w.handlers["user-var-changed"](win, panes[id], "TMUX_AGENT_DESK_V1", "fixture")
end
receive(1, "mac", 0)
receive(2, "remote", 1)
receive(3, "remote", 1)
w.menu("Agent inbox · connected servers")
assert(#win.last.choices == 2 and win.last.choices[1].label:match("WAIT"))
local title = w.handlers["format-tab-title"]
local tabinfo = { tab_id = 9, active_pane = { pane_id = 2, title = "Terminal" } }
local function prefix()
	local result = title(tabinfo, nil, nil, nil, nil, 50)
	return type(result) == "table" and result[1].Background.Color
end
w.menu("Toggle Zen mode")
assert(prefix() == "#fb4934")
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
		version = 1,
		server = "mac",
		seq = seq,
		waiting = 0,
		running = rows[1] and rows[1].phase == "working" and 1 or 0,
		run_age = 4,
		unread = 0,
		total = #rows,
		rows = rows,
	}
	w.handlers["user-var-changed"](win, p, "TMUX_AGENT_DESK_V1", "fixture")
end
update(2, { { id = "agent", kind = "codex", phase = "idle", unread = false, age = 4 } })
w.menu("Agent inbox · connected servers")
assert(#win.last.choices == 2)
update(3, {})
w.select(2)
assert(not activated and win.last.choices[1].label:find("no longer"))
for seq = 4, 110 do
	update(
		seq,
		{ { id = "agent", kind = "codex", phase = seq % 2 == 0 and "idle" or "working", unread = false, age = 4 } }
	)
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
update(111, { { id = "a", kind = "codex", phase = "working", age = 0, unread = false } })
tabinfo.active_pane.pane_id = 1
assert(not prefix())
w.menu("Toggle Zen mode")
assert(prefix() == "#d79921")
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
w.payload = { version = 1, server = "remote", seq = 2, waiting = 1, wait_age = 4, running = 0, unread = 0 }
w.handlers["user-var-changed"](win, panes[2], "TMUX_AGENT_DESK_V1", "fixture")
receive(3, "other", 1)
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
print("views OK")
