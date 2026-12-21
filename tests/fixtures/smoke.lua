local w = require("wezterm")
local c = dofile(w.config_dir .. "/wezterm.lua")
c.status_update_interval = 200
c.check_for_updates = false
c.automatically_reload_config = false
c.exit_behavior = "Close"
local root = w.config_dir .. "/../.."
local ctx = { w = w, root = root, opts = {}, store = w.GLOBAL, text = dofile(root .. "/plugin/text.lua") }
ctx.ui = dofile(root .. "/plugin/ui.lua").new(ctx)
local ui = ctx.ui
local helper = dofile(root .. "/plugin/local.lua").new(ctx)
local function once(key, fn)
	if w.GLOBAL[key] then
		return
	end
	w.GLOBAL[key] = true
	fn()
end
local function invoke(win, pane, key)
	for _, entry in ipairs(c.keys) do
		if entry.key == key then
			return win:perform_action(entry.action, pane)
		end
	end
	error("missing binding " .. key)
end
w.on("update-status", function(win, pane)
	local id = pane:pane_id()
	local state = w.GLOBAL["agent_desk_v1_" .. id]
	if state and state.cleared then
		assert(state.received == w.GLOBAL.last_receipt and state.received > 0)
		w.log_info("DESK_CLEAR_OK")
	elseif state and state.seq == 1 then
		once("phase1", function()
			assert(#state.rows == 2)
			local info = helper.query(win, pane, "git", w.home_dir .. "/sample")
			assert(info and info.changed == 1 and info.branch == "main", "helper did not return expected sample")
			w.log_info("DESK_DIAGNOSTICS_FOCUSED " .. tostring(win:is_focused()))
			local found = helper.query(win, pane, "diagnostics", w.json_encode({ "/bin/sh", w.home_dir .. "/absent" }))
			assert(found and found[1] and found[2] == false)
			w.log_info("DESK_HELPER_OK")
			w.GLOBAL.source = id
			local target = ui.spawn(win, pane, w.home_dir, { "/bin/sleep", "5" }, "Extra")
			assert(target and target ~= id, "Cannot spawn second tab")
			w.GLOBAL.other = target
			w.log_info("DESK_SPAWN_OK")
		end)
		if w.GLOBAL.jumped and id == w.GLOBAL.source then
			w.log_info("DESK_FOCUS_OK")
			once("back", function()
				invoke(win, pane, "b")
			end)
		end
	elseif id == w.GLOBAL.other then
		if w.GLOBAL.back then
			once("went_back", function()
				w.log_info("DESK_BACK_OK")
				local function select_original(_, _, _, rows, choose)
					assert(#rows == 2)
					for _, row in ipairs(rows) do
						if row.id == w.GLOBAL.source then
							w.log_info("DESK_OVERVIEW_OK")
							choose(row)
							return
						end
					end
					error("missing original tab")
				end
				local nav = dofile(root .. "/plugin/navigation.lua").new({
					w = w,
					store = w.GLOBAL,
					text = ctx.text,
					ui = { pick = select_original, focus = ui.focus, message = ui.message, visit_tabs = ui.visit_tabs },
				})
				nav.overview(win, pane)
			end)
		else
			once("jumped", function()
				invoke(win, pane, "a")
			end)
		end
	elseif state and state.seq == 2 then
		assert(w.GLOBAL.went_back)
		w.GLOBAL.last_receipt = state.received
		assert(#state.events >= 3, "missing transition")
		w.log_info("DESK_TRANSITION_OK")
	end
end)
return c
