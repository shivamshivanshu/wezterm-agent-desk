local w = require("wezterm")
local config = w.config_builder()
local root = w.config_dir .. "/.."
config.leader = { key = "m", mods = "CTRL", timeout_milliseconds = 1000 }
config.check_for_updates = false
config.color_scheme = "Gruvbox Dark (Gogh)"
local desk = dofile(root .. "/plugin/init.lua")
desk.apply_to_config(config, {
	root = root,
	projects = {
		{
			name = "Agent Desk",
			path = root,
			templates = {
				{ name = "desk-dev", windows = { { name = "editor", args = { "nvim", "." } }, { name = "shell" } } },
			},
		},
	},
})
return config
