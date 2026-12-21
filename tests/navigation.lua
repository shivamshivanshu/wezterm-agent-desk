local mock = require("tests.mock")
local roots = { { name = "Alpha", path = "/a" }, { name = "Beta", path = "/b" } }
local w, _, win, first = mock.load({ projects = roots, status = false })
local current, selected, owner = first, nil, 1
local second = {
	pane_id = function()
		return 2
	end,
}
for _, view in ipairs({ first, second }) do
	function view:get_title()
		return "view\27[31m " .. self:pane_id()
	end
	function view:activate()
		selected = self
	end
end
local function window(id, pane)
	local tab = {
		tab_id = function()
			return id + 10
		end,
		get_title = function()
			return ""
		end,
		panes = function()
			return { pane }
		end,
		active_pane = function()
			return pane
		end,
	}
	return {
		window_id = function()
			return id
		end,
		tabs = function()
			return { tab }
		end,
	}
end
local windows = { window(1, first), window(2, second) }
w.mux.all_windows = function()
	return windows
end
w.gui.gui_window_for_mux_window = function(id)
	return {
		focus = function()
			owner, current = id, selected
		end,
	}
end
win.active_pane = function()
	return current
end
win.mux_window = function()
	return windows[owner]
end
w.run("b")
assert(win.last.choices[1].label == "No previous view")
w.run("w")
assert(#win.last.choices == 2 and win.last.choices[2].label:find("view 2"))
w.select(2)
assert(owner == 2 and current == second)
w.run("b")
assert(current == first and owner == 1)
w.run("b")
assert(current == second)
local tick = w.handlers["update-status"]
tick(win, second)
tick(win, second)
tick(win, first)
local original = windows[1]
windows[1] = window(3, first)
w.run("w")
windows[1] = original
w.select(1)
assert(win.last.choices[1].label:find("unavailable") and current == second)
windows[1] = window(1, second)
w.run("b")
assert(win.last.choices[1].label:find("unavailable") and current == second)
windows[1] = original
w.GLOBAL.agent_desk_origin_1 = { cwd = "/b" }
w.run("b")
assert(current == first)
w.menu("Open project or connection")
assert(win.last.choices[1].label:find("Beta") and roots[1].name == "Alpha")
current = second
w.run("b")
assert(current == first)
local ctx = { w = w, store = w.GLOBAL }
local ui = dofile("plugin/ui.lua").new(ctx)
w.GLOBAL.agent_desk_origin_2 = { cwd = "/b", session = "dev" }
local match, owner_window = ui.find("/b", "dev")
assert(match == second and owner_window == windows[2])
assert(ui.find("/b") == first and not ui.find("/b", "absent"))
assert(#ui.managed_dirs() == 2)
for i = 1, 65 do
	w.GLOBAL.agent_desk_origin_2 = { cwd = "/tree" .. i }
	assert(ui.focus(first, second, 2))
end
assert(#w.GLOBAL.agent_desk_recent == 64 and w.GLOBAL.agent_desk_recent[64] == "/tree2")
local trees = { { path = "/tree1" }, { path = "/tree2" }, { path = "/tree65" }, { path = "/other" } }
local sorted = ui.ranked(trees)
assert(sorted[1] == trees[3] and sorted[2] == trees[2] and sorted[3] == trees[1] and sorted[4] == trees[4])
print("navigation OK")
