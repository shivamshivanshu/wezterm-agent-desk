local M = { variable = "TMUX_AGENT_DESK_V1", ttl = 30 }
local phases = { waiting = true, working = true, idle = true, suspended = true, unknown = true }
local reasons = { permission = true, question = true, approval = true, generic = true }
local phase_counts = { waiting = "waiting", working = "running" }
local max_age = 2147483647
local max_count = 100000

local function token(value)
	return type(value) == "string" and #value == 24 and value:match("^[0-9a-f]+$") ~= nil
end

local function uint(value, maximum)
	return type(value) == "number" and value >= 0 and value <= maximum and value % 1 == 0
end

local function oldest(value, count)
	if count == 0 then
		assert(value == nil)
	else
		assert(uint(value, max_age))
	end
end

local function detail(x, frame)
	assert(type(x.rows) == "table" and #x.rows <= 12 and uint(x.total, max_count))
	assert(uint(x.omitted, x.total) and x.total == #x.rows + x.omitted)
	local rows, seen, notices, visible = {}, {}, {}, 0
	local counts = { waiting = 0, running = 0, unread = 0 }
	local ages = {}
	for index, row in pairs(x.rows) do
		assert(uint(index, #x.rows) and index > 0 and token(row.id) and not seen[row.id])
		assert((row.kind == "claude" or row.kind == "codex") and phases[row.phase])
		assert(type(row.unread) == "boolean" and (not row.unread or row.phase == "idle"))
		assert(row.reason == nil or (row.phase == "waiting" and reasons[row.reason]))
		if row.notice_id ~= nil then
			assert((row.phase == "waiting" or row.unread) and token(row.notice_id) and not notices[row.notice_id])
			notices[row.notice_id] = true
		end
		assert(uint(row.elapsed_s, max_age))
		visible = visible + 1
		seen[row.id] = true
		rows[index] = {
			id = row.id,
			notice_id = row.notice_id,
			kind = row.kind,
			phase = row.phase,
			unread = row.unread,
			reason = row.reason,
			age = row.elapsed_s,
		}
		local mark = row.unread and "unread" or phase_counts[row.phase]
		if mark then
			counts[mark] = counts[mark] + 1
			ages[mark] = math.max(ages[mark] or 0, row.elapsed_s)
		end
	end
	assert(visible == #x.rows)
	local missing = 0
	for mark, count in pairs(counts) do
		assert(count <= x[mark])
		missing = missing + x[mark] - count
		local age = x["oldest_" .. mark .. "_s"]
		if count > 0 and age ~= nil then
			assert(ages[mark] <= age and (count < x[mark] or ages[mark] == age))
		end
	end
	assert(missing <= x.omitted)
	if counts.running == x.running then
		frame.run_age = ages.running
	end
	frame.rows, frame.total = rows, x.total
end

local function decode(value, now, parse)
	assert(type(value) == "string" and #value <= 2304)
	local x = parse(value)
	assert(x.v == 1 and token(x.server) and uint(x.seq, 9007199254740991) and x.seq > 0)
	for _, k in ipairs({ "waiting", "running", "unread" }) do
		assert(uint(x[k], max_count))
	end
	oldest(x.oldest_waiting_s, x.waiting)
	oldest(x.oldest_unread_s, x.unread)
	if x.oldest_running_s ~= nil then
		oldest(x.oldest_running_s, x.running)
	end
	local frame = {
		server = x.server,
		seq = x.seq,
		received = now,
		waiting = x.waiting,
		running = x.running,
		unread = x.unread,
		wait_age = x.oldest_waiting_s,
		run_age = x.oldest_running_s,
		unread_age = x.oldest_unread_s,
	}
	if x.rows ~= nil then
		detail(x, frame)
	else
		assert(x.total == nil and x.omitted == nil)
	end
	return frame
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
