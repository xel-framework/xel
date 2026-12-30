-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_banking and the page "Transactions" of the game's own cash machine: the character's movements, never the save's.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    machine: " .. name) else failed += 1 HOST.print("FAIL  machine: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
function call() return nil end
local by, rows, sets = false, nil, 0
atm = { near = function(r) assert(r > 0 and r <= 10) return by and { x = 1, y = 1, z = 1, model = "b04dc47d9f146a23" } or nil end }
if not OLD then
	atm.movements = function(list)
		assert(#list <= 32, "too many")
		for _, r in list do assert(type(r.label) == "string" and #r.label < 96, "words") assert(r.amount % 1 == 0 and math.abs(r.amount) <= 1e9, "amount") end
		rows, sets = list, sets + 1
		return true
	end
end

LOAD()
emit("resource_started", "xel_banking")
local SHARED = { config = { interaction = "native", locale = "en", currency = "$" }, jobs = {}, gangs = {}, items = {}, groups = {} }
local function load(id)
	HOST.server("xel:client:load", { source = 7, citizenid = id, job = { name = "unemployed", onDuty = false }, items = {}, money = { bank = 100, cash = 0, dirty = 0 }, metadata = {} }, SHARED)
end
local function asks()
	local n = 0
	for _, s in HOST.sent do if s.name == "xel:cb:xel_banking" and (s.args or s)[2] == "statement" then n += 1 end end
	return n
end
local function answer(...)
	HOST.server("xel:cbr:xel_banking", HOST.last("xel:cb:xel_banking")[1], true, ...)
end

if OLD then
	case("a game that can't change the page: nothing asked, no error", function()
		by = true
		load("A1")
		HOST.wait(5)
		eq(asks(), 0)
	end)
	HOST.print(`\n{passed} passed, {failed} failed`)
	return
end

case("far from a machine: the save's rows are gone, and nothing is asked", function()
	load("A1")
	HOST.wait(5)
	eq(#rows, 0) eq(asks(), 0)
end)

case("at a machine: asked for once, words, date and amount in each row", function()
	by = true
	HOST.wait(1)
	eq(asks(), 1)
	answer({ { label = "Salary", date = "24/12 18:30", amount = 850 }, { label = ("é"):rep(80), date = "24/12 18:00", amount = -340 }, { label = "Much", date = "x", amount = 5e12 } })
	eq(#rows, 3) eq(rows[1].label, "Salary  24/12 18:30") eq(rows[1].amount, 850) eq(rows[2].amount, -340)
	assert(utf8.len(rows[2].label), "cut inside a letter")
	HOST.wait(10)
	eq(asks(), 1, "not again while nothing moves")
end)

case("after a movement: asked again, not more than every three seconds", function()
	HOST.server("xel:client:update", "money", { bank = 60, cash = 40, dirty = 0 })
	HOST.server("xel:client:update", "money", { bank = 50, cash = 50, dirty = 0 })
	HOST.wait(0.6)
	eq(asks(), 2)
	answer(nil)
	eq(#rows, 3, "no answer: what is there stays")
	HOST.wait(5)
	eq(asks(), 3, "and it is asked again")
	answer({})
	eq(#rows, 0, "no movement")
end)

case("another character never sees the last one's", function()
	HOST.server("xel:client:update", "money", { bank = 10, cash = 50, dirty = 0 })
	HOST.wait(4)
	local late = HOST.last("xel:cb:xel_banking")[1]
	load("B2")
	eq(#rows, 0)
	HOST.server("xel:cbr:xel_banking", late, true, { { label = "A1's", date = "x", amount = 1 } })
	eq(#rows, 0, "an answer for the one before")
	HOST.wait(5)
	answer({ { label = "B2's", date = "x", amount = 2 } })
	eq(rows[1].label, "B2's  x")
end)

HOST.print(`\n{passed} passed, {failed} failed`)
