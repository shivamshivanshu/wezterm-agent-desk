local M = {}
function M.new(ctx)
	local w, ui, opts, P, helper = ctx.w, ctx.ui, ctx.opts, ctx.projects, ctx.helper
	local G = {}
	local function review(win, pane, root)
		ui.spawn(win, pane, root.path, { ctx.tools.review, "--working-tree" }, root.name .. " review")
	end
	function G.stats(win, pane, root, refresh)
		local cache_key = "agent_desk_stats_" .. root.path
		local info = ctx.store[cache_key]
		if not info or refresh or ctx.now() - info.at > 30 then
			info = helper.query(win, pane, "git", root.path)
			if not info then
				return
			end
			info.at = ctx.now()
			ctx.store[cache_key] = info
		end
		local delta = info.added and string.format("+%d −%d", info.added, info.removed) or "no HEAD"
		local label = string.format("%s · %s · %d changed · %s", root.name, info.branch, info.changed, delta)
		if info.ahead ~= nil then
			label = label .. string.format(" · %d ahead · %d behind", info.ahead, info.behind)
		end
		ui.pick(
			win,
			pane,
			label,
			{ { label = "Review with tuicr" }, { label = "Refresh", refresh = true } },
			function(row)
				if row.refresh then
					G.stats(win, pane, root, true)
				else
					review(win, pane, root)
				end
			end
		)
	end
	local function remove(win, pane, root, tree)
		if ui.find(tree.path) then
			return ui.message(win, pane, "Close managed views for this worktree first")
		end
		ui.prompt(win, pane, "Remove " .. tree.path .. " · type branch " .. tree.branch .. " to confirm", function(s)
			if s ~= tree.branch then
				return ui.message(win, pane, "Confirmation did not match")
			end
			if ui.find(tree.path) then
				return ui.message(win, pane, "Worktree is now open")
			end
			local result = helper.query(
				win,
				pane,
				"remove",
				root.path,
				tree.path,
				tree.branch,
				tree.head,
				tree.identity,
				ctx.tools.tmux,
				w.json_encode(ui.managed_dirs())
			)
			if result then
				ui.message(win, pane, "Removed checkout · branch retained")
			end
		end)
	end
	function G.trees(win, pane, root)
		local trees = helper.query(win, pane, "worktrees", root.path)
		if not trees then
			return
		end
		local rows = { { label = "Create linked checkout from " .. (root.base or "main"), new = true } }
		for _, tree in ipairs(ui.ranked(trees)) do
			rows[#rows + 1] =
				{ label = (tree.branch ~= "" and tree.branch or "detached") .. "   " .. tree.path, tree = tree }
		end
		ui.pick(win, pane, root.name .. " · Worktrees", rows, function(row)
			if row.new then
				ui.prompt(win, pane, "New branch", function(name)
					local result = helper.query(
						win,
						pane,
						"create",
						root.path,
						name,
						root.base or "main",
						opts.worktree_root or ""
					)
					if result then
						P.open(win, pane, { path = result.path, name = root.name .. " · " .. result.branch })
					end
				end)
				return
			end
			local tree = row.tree
			local options = { { label = "Open project" }, { label = "Review changes", review = true } }
			if tree.removable then
				options[#options + 1] = { label = "Remove clean checkout…", remove = true }
			end
			ui.pick(win, pane, tree.path, options, function(choice)
				local project = { path = tree.path, name = root.name .. " · " .. tree.branch }
				if choice.remove then
					remove(win, pane, root, tree)
				elseif choice.review then
					G.stats(win, pane, project)
				else
					P.open(win, pane, project)
				end
			end)
		end)
	end
	function G.templates(win, pane, root)
		local rows = {}
		for _, spec in ipairs(root.templates or {}) do
			rows[#rows + 1] = { label = spec.name, spec = spec }
		end
		if #rows == 0 then
			return ui.message(win, pane, "No templates configured for this project")
		end
		ui.pick(win, pane, "tmux workspace", rows, function(row)
			local tmux = ctx.tools.tmux
			local open, owner = ui.find(root.path, row.spec.name)
			if open and ui.focus(pane, open, owner:window_id()) then
				return
			end
			local data = helper.query(win, pane, "template", root.path, w.json_encode(row.spec), tmux)
			if data then
				ui.spawn(
					win,
					pane,
					root.path,
					{ tmux, "attach-session", "-t", "=" .. data.session .. ":" },
					root.name,
					data.session
				)
			end
		end)
	end
	return G
end
return M
