local wezterm = require("wezterm")
local M = {}
local active

local function locate(root)
	if root then
		return root:gsub("/+$", "")
	end
	local found
	for _, plugin in ipairs(wezterm.plugin.list()) do
		local marker = io.open(plugin.plugin_dir .. "/plugin/agent_desk.lua", "r")
		if marker then
			marker:close()
			if found and found ~= plugin.plugin_dir then
				error("Found multiple Agent Desk checkouts. Set root to the checkout you want to use")
			end
			found = plugin.plugin_dir
		end
	end
	return assert(found, "Set agent desk root to the absolute path of the checkout")
end

function M.apply_to_config(config, opts)
	if active then
		return active
	end
	opts = opts or {}
	local root = locate(opts.root)
	local function load(name)
		return dofile(root .. "/plugin/" .. name .. ".lua")
	end
	local desk = load("agent_desk").new(wezterm, opts, root, load)
	desk.install(config)
	active = desk
	M.actions = desk.actions
	return desk
end

function M.commands(window, pane)
	return active.commands(window, pane)
end
function M.tab_prefix(tab)
	return active.tab_prefix(tab)
end
function M.right_summary(window)
	return active.right_summary(window)
end
return M
