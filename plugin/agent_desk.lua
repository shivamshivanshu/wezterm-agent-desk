local M = {}
function M.new(w, opts, root, load)
	local ctx = { w = w, opts = opts, root = root, now = os.time, store = w.GLOBAL }
	ctx.tools = {
		editor = opts.editor or { "nvim", "." },
		tmux = opts.tmux or "tmux",
		review = opts.tuicr or "tuicr",
	}
	ctx.text = load("text")
	ctx.ui = load("ui").new(ctx)
	ctx.navigation = load("navigation").new(ctx)
	ctx.projects = load("projects").new(ctx)
	ctx.helper = load("local").new(ctx)
	ctx.git = load("git").new(ctx)
	ctx.extra = load("extra").new(ctx)
	ctx.feed = load("feed")
	ctx.state = load("state")
	ctx.inbox = load("inbox").new(ctx)
	local render = load("render").new(ctx)
	local actions = load("actions").new(ctx)
	return {
		install = function(config)
			actions.install(config)
			w.on("user-var-changed", ctx.inbox.receive)
			w.on("update-status", render.update)
			if opts.tabs ~= false then
				w.on("format-tab-title", render.title)
			end
		end,
		actions = actions.actions,
		commands = actions.commands,
		tab_prefix = render.tab_prefix,
		right_summary = render.right_summary,
	}
end
return M
