local f = dofile("plugin/feed.lua")
local state = dofile("plugin/state.lua")
local x = { version = 1, server = "host", seq = 1, waiting = 1, wait_age = 4, running = 0, unread = 0 }
local function decode()
	return f.decode("data", 50, function()
		return x
	end)
end
local a = decode()
assert(a and f.fresh(a, 79) and not f.fresh(a, 80))
assert(not f.fresh(a, 49))
a.cleared = true
assert(not f.fresh(a, 50))
a.cleared = nil
assert(not f.decode("bad", 0, function()
	error("invalid JSON")
end))
assert(not f.decode(string.rep("a", 2305), 0, function()
	return x
end))
assert(not state.can_settle(a))
local saved = state.receive(nil, a, false)
assert(not state.receive(saved, decode(), true))
x.waiting = -1
assert(not decode())
x.waiting = 0
x.seq = 2
x.total = 1
x.rows = { { id = "a", kind = "codex", phase = "idle", age = 1, unread = true, completion = "z" } }
x.unread = 1
x.unread_age = 9
local newer = state.receive(saved, decode(), true)
assert(state.can_settle(newer) and #newer.events == 3)
newer.settled = true
for i = 3, 160 do
	x.seq = i
	x.rows[1].completion = "Z" .. i
	newer = state.receive(newer, decode(), true)
end
assert(not newer.settled and #newer.events == 100)
x.rows[1].kind = "bad"
assert(not decode())
x.rows = nil
x.server = "../bad"
assert(not decode())
print("feed OK")
