local M = { variable = "TMUX_AGENT_DESK_V1", ttl = 30 }
local phases = { waiting = true, working = true, idle = true, suspended = true, unknown = true }
local reasons = { permission = true, question = true, trust = true, other = true }
local function token(value)
	return type(value) == "string" and #value <= 64 and value:match("^[a-zA-Z0-9_-]+$") ~= nil
end
local function uint(value, maximum)
	return type(value) == "number" and value >= 0 and value <= maximum and value % 1 == 0
end
local function age(value, count)
	if count == 0 and value == nil then
		return 0
	end
	assert(uint(value, 315360000))
	return value
end
local function decode(value, now, parse)
	assert(type(value) == "string" and #value <= 2304)
	local x = parse(value)
	assert(x.version == 1 and token(x.server) and uint(x.seq, 9007199254740991))
	for _, k in ipairs({ "waiting", "running", "unread" }) do
		assert(uint(x[k], 100000))
	end
	local result = {
		server = x.server,
		seq = x.seq,
		received = now,
		waiting = x.waiting,
		running = x.running,
		unread = x.unread,
		wait_age = age(x.wait_age, x.waiting),
		unread_age = age(x.unread_age, x.unread),
		run_age = age(x.run_age or 0, x.running),
	}
	if x.rows ~= nil then
		assert(type(x.rows) == "table" and #x.rows <= 12 and uint(x.total, 100000) and x.total >= #x.rows)
		local rows, seen = {}, {}
		for index, row in pairs(x.rows) do
			assert(uint(index, #x.rows) and index >= 1 and token(row.id) and not seen[row.id])
			assert(
				(row.kind == "claude" or row.kind == "codex") and phases[row.phase] and type(row.unread) == "boolean"
			)
			assert(row.reason == nil or reasons[row.reason])
			assert(row.completion == nil or token(row.completion))
			seen[row.id] = true
			rows[index] = {
				id = row.id,
				kind = row.kind,
				phase = row.phase,
				unread = row.unread,
				reason = row.reason,
				completion = row.completion,
				age = age(row.age, 1),
			}
		end
		result.rows = rows
		result.total = x.total
	end
	return result
end
function M.decode(value, now, parse)
	local ok, frame = pcall(decode, value, now, parse)
	if ok then
		return frame
	end
	return nil
end
function M.fresh(frame, now)
	return frame and not frame.cleared and now >= frame.received and now - frame.received < M.ttl
end
return M
