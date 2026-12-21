local w = require("wezterm")
local root = w.config_dir .. "/../.."
local config = w.config_builder()
config.leader = { key = "m", mods = "CTRL", timeout_milliseconds = 1000 }
config.keys = { { key = "t", mods = "LEADER", action = w.action.SpawnTab("CurrentPaneDomain") } }
local desk = dofile(root .. "/plugin/init.lua")
local installed =
	desk.apply_to_config(config, { root = root, projects = { { name = "Test project", path = w.home_dir } } })
assert(type(desk.actions.inbox) == "function" and installed.actions == desk.actions)
assert(#desk.commands() == 22)
local monitor = os.getenv("MONITOR_ROOT")
if monitor and monitor ~= "" then
	local feed = dofile(root .. "/plugin/feed.lua")
	local state = dofile(root .. "/plugin/state.lua")
	local function read(prefix, mode)
		local file = assert(io.open(monitor .. "/docs/fixtures/" .. prefix .. "-" .. mode .. ".json"))
		local value = file:read("*a")
		file:close()
		local frame = assert(feed.decode(value, 50, w.json_parse))
		assert(
			frame.waiting == 2
				and frame.running == 1
				and frame.unread == 1
				and frame.wait_age == 3
				and frame.unread_age == 5
		)
		return frame
	end
	local summary, detail = read("wezterm", "summary"), read("wezterm", "detail")
	assert(not summary.rows and not summary.run_age and #detail.rows == 7 and detail.run_age == 1)
	assert(not detail.rows[1].reason and detail.rows[2].reason == "generic")
	assert(summary.server == detail.server and summary.seq == 3 and detail.seq == 3)
	assert(not state.receive(summary, detail, true))
	local groups = state.groups({ { frame = summary, id = 1, used = 0 }, { frame = detail, id = 2, used = 0 } }, 50)
	assert(#groups == 1 and groups[1].frame == detail and groups[1].phase == "WAIT")
	local current, rows = read("agent-feed", "summary"), read("agent-feed", "detail")
	assert(current.run_age == 1 and rows.run_age == 1 and not detail.rows[1].notice_id)
	assert(rows.rows[1].notice_id and rows.rows[3].notice_id and not rows.rows[4].notice_id)
	local summary_json = [[{"v":1,"server":"0123456789abcdef01234567","seq":1,"running":0,"waiting":0,"unread":0]]
	local function accepted(suffix)
		return feed.decode(summary_json .. suffix .. "}", 50, w.json_parse)
	end
	assert(accepted("") and accepted(',"oldest_waiting_s":null,"oldest_unread_s":null'))
	assert(not accepted(',"oldest_waiting_s":0'))
	assert(accepted(',"oldest_running_s":null') and not accepted(',"oldest_running_s":1'))
	assert(
		not accepted(
			[=[,"total":2,"omitted":0,"rows":[null,{"id":"0123456789abcdef01234567","kind":"codex","phase":"idle","unread":false,"elapsed_s":0}]]=]
		)
	)
	w.log_info("AGENT_FEED_V1_OK")
end
return config
