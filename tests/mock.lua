local M = {}
function M.load(opts, bindings)
	local w = {
		home_dir = "/home/test",
		handlers = {},
		GLOBAL = {},
		gui = {},
		mux = {
			all_windows = function()
				return {}
			end,
		},
	}
	function w.action_callback(fn)
		return fn
	end
	function w.on(name, fn)
		w.handlers[name] = fn
	end
	function w.log_warn() end
	function w.json_parse(x)
		return w.payload
	end
	w.action = setmetatable({}, {
		__index = function(_, name)
			return function(args)
				args.type = name
				return args
			end
		end,
	})
	w.format = function(x)
		return x[2].Text
	end
	w.truncate_right = string.sub
	package.loaded.wezterm = w
	local plugin = dofile("plugin/init.lua")
	local cfg = { leader = {}, keys = bindings or {} }
	opts = opts or {}
	opts.root = "."
	plugin.apply_to_config(cfg, opts)
	local win = {
		perform_action = function(self, a)
			self.last = a
		end,
	}
	local p = {
		pane_id = function()
			return 1
		end,
	}
	win.is_focused = function()
		return true
	end
	win.active_pane = function()
		return p
	end
	win.mux_window = function()
		return {
			spawn_tab = function(_, args)
				win.last = args
				return {}, {
					pane_id = function()
						return 12
					end,
				}
			end,
		}
	end
	function w.run(key)
		for _, bind in ipairs(cfg.keys) do
			if bind.key == key then
				bind.action(win, p)
				return
			end
		end
		error("binding missing " .. key)
	end
	function w.select(id)
		win.last.action(win, p, tostring(id))
	end
	return w, cfg, win, p
end
return M
