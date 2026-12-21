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
return config
