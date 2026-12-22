local M = {}
function M.new(ctx)
	local w, ui, opts = ctx.w, ctx.ui, ctx.opts
	local api = {}
	function api.args(verb, ...)
		return { opts.python or "python3", "-I", ctx.root .. "/bin/desk", verb, ... }
	end
	function api.request(win, pane, verb, ...)
		local argv = api.args(verb, ...)
		local key = "desk_request_" .. pane:pane_id()
		local gen = (ctx.store[key] or 0) + 1
		ctx.store[key] = gen
		local focused = verb == "diagnostics" and win:is_focused()
		local ok, success, out = pcall(w.run_child_process, argv)
		if ctx.store[key] ~= gen or (focused and not win:is_focused()) then
			return
		end
		local active = win:active_pane()
		if not active or active:pane_id() ~= pane:pane_id() then
			return
		end
		local parsed, reply = pcall(w.json_parse, ok and out or "")
		if not parsed or type(reply) ~= "table" or reply.version ~= 1 then
			return nil, "Local helper unavailable · check Python 3.14+ and plugin root"
		elseif not success or reply.error then
			return nil, reply.error or "Local operation failed"
		else
			return reply.result
		end
	end
	function api.query(win, pane, verb, ...)
		local result, message = api.request(win, pane, verb, ...)
		if message then
			ui.message(win, pane, message)
		end
		return result
	end
	function api.view(win, pane, verb, ...)
		ui.spawn(win, pane, w.home_dir, api.args(verb, ...))
	end
	return api
end
return M
