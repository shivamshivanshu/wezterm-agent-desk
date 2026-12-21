local w = require("wezterm")
local root = w.config_dir .. "/../.."
local config = w.config_builder()
config.leader = { key = "m", mods = "CTRL", timeout_milliseconds = 1000 }
config.keys = { { key = "t", mods = "LEADER", action = w.action.SpawnTab("CurrentPaneDomain") } }
dofile(root .. "/plugin/init.lua").apply_to_config(
	config,
	{ root = root, projects = { { name = "Test project", path = w.home_dir } } }
)
return config
