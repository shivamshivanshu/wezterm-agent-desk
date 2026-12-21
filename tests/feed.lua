local f = dofile("plugin/feed.lua")
local state = dofile("plugin/state.lua")
local server = "0123456789abcdef01234567"
local x = { v = 1, server = server, seq = 1, waiting = 1, oldest_waiting_s = 4, running = 0, unread = 0 }
local function parse()
	return x
end
local function decode()
	return f.decode("data", 50, parse)
end
local function invalid(field, value, object)
	local source = object or x
	local old = source[field]
	source[field] = value
	assert(not decode(), field)
	source[field] = old
end
local a = assert(decode())
assert(a.wait_age == 4 and f.fresh(a, 79) and not f.fresh(a, 80) and not f.fresh(a, 49))
a.cleared = true
assert(not f.fresh(a, 50))
a.cleared = nil
assert(not f.decode("bad", 0, function()
	error("invalid JSON")
end))
assert(not f.decode(string.rep("a", 2305), 0, parse))
invalid("server", "host")
invalid("server", server:upper())
invalid("seq", 0)
invalid("waiting", 100001)
invalid("seq", 9007199254740992)
invalid("v", 2)
invalid("waiting", -1)
invalid("oldest_waiting_s", nil)
invalid("oldest_waiting_s", 2147483648)
invalid("oldest_unread_s", 0)
invalid("oldest_running_s", 0)
invalid("total", 1)
invalid("omitted", 0)
assert(not state.settlement_key(a))
local saved = state.receive(nil, a, false)
assert(not state.receive(saved, decode(), true))
x = { version = 1, server = server, seq = 1, waiting = 0, running = 0, unread = 0 }
assert(not decode())
x = { v = 1, server = server, seq = 2, waiting = 0, running = 0, unread = 0, rows = {}, total = 0, omitted = 0 }
assert(state.settlement_key(decode()))
local row = { id = string.rep("a", 24), kind = "codex", phase = "idle", elapsed_s = 0, unread = true }
x.rows = { row }
x.total = 1
x.unread = 1
x.oldest_unread_s = 0
local newer = state.receive(saved, decode(), true)
assert(not state.settlement_key(newer) and #newer.events == 3 and newer.rows[1].age == 0)
invalid("notice_id", server:upper(), row)
row.notice_id = string.rep("b", 24)
local first = state.receive(nil, decode(), false)
first.settled = state.settlement_key(first)
assert(first.settled == row.notice_id)
x.seq = 3
local same = state.receive(first, decode(), true)
assert(same.settled and #same.events == #first.events)
local reconnect = state.receive(first, decode(), false)
local settled = { frame = same, id = 1, used = 1 }
local resumed = { frame = reconnect, id = 2, used = 2 }
assert(not state.groups({ settled, resumed }, 50)[1].settled)
assert(not state.groups({ resumed, settled }, 50)[1].settled)
local summary = { server = server, seq = 3, waiting = 0, running = 0, unread = 1, received = 50 }
assert(state.groups({ settled, { frame = summary, id = 3, used = 3 } }, 50)[1].settled)
x.server, x.seq = string.rep("9", 24), 1
local restarted = state.receive(same, decode(), true)
assert(restarted and not restarted.settled and restarted.seq == 1)
x.server, x.seq = server, 4
row.notice_id = string.rep("c", 24)
local replaced = state.receive(same, decode(), true)
assert(not replaced.settled and #replaced.events == #same.events + 1)
local grouped = state.groups({ { frame = same, id = 1, used = 1 }, { frame = replaced, id = 2, used = 2 } }, 50)
assert(not grouped[1].settled)
x.rows[2] = {
	id = string.rep("d", 24),
	kind = "claude",
	phase = "idle",
	elapsed_s = 0,
	unread = true,
	notice_id = row.notice_id,
}
x.total, x.unread = 2, 2
assert(not decode())
x.rows[2].notice_id = string.rep("e", 24)
assert(not state.settlement_key(decode()))
x.rows[2], x.unread, x.omitted = nil, 1, 1
assert(not state.settlement_key(decode()))
x.total, x.omitted, row.notice_id = 1, 0, nil
invalid("kind", "bad", row)
invalid("phase", "working", row)
invalid("id", "agent", row)
invalid("elapsed_s", -1, row)
invalid("omitted", nil)
invalid("total", 2)
invalid("oldest_unread_s", 1)
invalid("rows", nil)
x.rows = { row, row }
x.total = 2
assert(not decode())
x.rows = { row }
x.omitted = 1
x.waiting = 1
x.oldest_waiting_s = 2
assert(decode())
invalid("running", 1)
x.total = 3
x.omitted = 2
row.unread = false
invalid("running", 1)
row.unread = true
row.elapsed_s = 3
x.unread = 2
x.oldest_unread_s = 5
assert(decode())
invalid("oldest_unread_s", 2)
x.waiting, x.oldest_waiting_s = 0, nil
x.unread, x.oldest_unread_s = 0, nil
x.running = 1
row.phase, row.unread = "working", false
invalid("notice_id", server, row)
invalid("oldest_running_s", 2)
invalid("oldest_running_s", 4)
invalid("oldest_running_s", 2147483648)
local known = assert(decode())
assert(known.run_age == 3 and state.settlement_key(known))
x.server = string.rep("b", 24)
x.running = 2
local unknown = assert(decode())
assert(not unknown.run_age)
x.oldest_running_s = 5
assert(decode().run_age == 5)
invalid("oldest_running_s", 2)
x.oldest_running_s = nil
local groups = state.groups({ { frame = unknown, id = 1, used = 0 }, { frame = known, id = 2, used = 0 } }, 52)
assert(groups[1].age == 5 and groups[2].age == nil)
x.server = server
x.total, x.omitted = 1, 0
x.running = 0
x.waiting, x.oldest_waiting_s = 1, 2147483647
row.phase, row.elapsed_s = "waiting", 2147483647
for _, reason in ipairs({ "approval", "generic", "permission", "question" }) do
	row.reason = reason
	assert(decode().rows[1].reason == reason)
end
invalid("reason", "unknown", row)
invalid("oldest_waiting_s", 1)
invalid("id", string.rep("z", 24), row)
print("feed OK")
