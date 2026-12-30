-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_banking's app in the game's own phone: the tile, its words, the movements, and nothing left for the next character.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    phone: " .. name) else failed += 1 HOST.print("FAIL  phone: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
function call() return nil end
local ready, apps, texts, list, hidden, queue, captured, pictures = false, {}, nil, nil, {}, {}, nil, 0
local held = 2 -- times the picture of the last run is still there
if not OLD then
	phone = {
		available = function() return ready end,
		app_add = function(name, words, icon, screen) apps[name] = { words = words, icon = icon, screen = screen } return "0badcafe" end,
		app_remove = function(name) local was = apps[name] ~= nil apps[name] = nil return was end,
		picture = function(name, b64) if held > 0 then held -= 1 error("the last one is still there") end assert(#b64 % 4 == 0 and b64:sub(1, 8) == "iVBORw0K", "not a PNG") pictures += 1 return "00112233445566aa" end,
		app_icon = function(name, key) assert(apps[name], "no such app") apps[name].own = key end,
		capture = function(id) captured = id return true end,
		hide = function(id) hidden[id] = true return true end,
		screen_rows = function() end,
		screen_texts = function(name, t) assert(apps[name], "no such app") for _, w in t do assert(#w <= 256, "too long") end texts = t end,
		screen_list = function(name, rows) assert(apps[name], "no such app") assert(#rows <= 11, "too many rows") list = rows end,
		events = function() local q = queue queue = {} return q end,
	}
end

LOAD()
emit("resource_started", "xel_banking")
local SHARED = { config = { interaction = "native", locale = "en", currency = "$" }, jobs = {}, gangs = {}, items = {}, groups = {} }
local function load(id, bank, cash)
	HOST.server("xel:client:load", { source = 7, citizenid = id, job = { name = "unemployed", onDuty = false }, items = {}, money = { bank = bank, cash = cash, dirty = 0 }, metadata = {} }, SHARED)
end
local function asks()
	local n = 0
	for _, s in HOST.sent do if s.name == "xel:cb:xel_banking" and (s.args or s)[2] == "movements" then n += 1 end end
	return n
end
local function answer(...)
	HOST.server("xel:cbr:xel_banking", HOST.last("xel:cb:xel_banking")[1], true, ...)
end

if OLD then
	case("a game without phone apps: nothing, and no error", function()
		load("A1", 100, 5)
		HOST.wait(5)
		eq(asks(), 0)
	end)
	HOST.print(`\n{passed} passed, {failed} failed`)
	return
end

case("no tile until the phone can be changed", function()
	load("A1", 1250, 40)
	HOST.wait(5)
	eq(next(apps), nil, "apps")
	ready = true
	HOST.wait(2.1)
	eq(apps.bank and apps.bank.words, "Bank") eq(apps.bank.own, nil, "refused") HOST.wait(4.1) eq(apps.bank.own, "00112233445566aa", "its own icon") eq(apps.bank.screen, "a4feb6f7") eq(captured, "0badcafe")
	eq(hidden.daaf4950, true, "Contacts, which crashes the game") eq(hidden["0c727881"], nil, "the game's own bank")
end)

case("the balance, the cash and their own identifier, ready before it opens", function()
	eq(texts["0C7108C0"], "$1,250") eq(texts["8C61189D"], "Cash on you: $40") eq(texts["BF03BCA5"], "Your ID: A1") eq(texts["26806143"], "Recent movements")
	HOST.server("xel:client:update", "money", { bank = 900, cash = 390, dirty = 0 })
	eq(texts["0C7108C0"], "$900") eq(texts["8C61189D"], "Cash on you: $390")
end)

case("their movements: asked for on the tile, not at every step, and each in one row", function()
	eq(asks(), 1, "once when it comes")
	answer({})
	eq(list[1], "Nothing yet")
	HOST.wait(4)
	table.insert(queue, { kind = "focus", app = "0badcafe" })
	table.insert(queue, { kind = "launch", app = "0badcafe" })
	HOST.wait(0.2)
	eq(asks(), 2, "the tile, then the app")
	answer({ { label = "Salary", description = "22/12 14:05", right = "+$250" }, { label = ("é"):rep(60), description = "22/12 13:00", right = "-$20" } })
	eq(#list, 2) eq(list[1], "+$250  Salary  22/12 14:05")
	assert(utf8.len(list[2]), "cut inside a letter") assert(utf8.len(list[2]) < 60, "not cut")
	HOST.wait(4)
	table.insert(queue, { kind = "focus", app = "a4feb6f7" })
	HOST.wait(0.2)
	eq(asks(), 2, "another app's tile")
	table.insert(queue, { kind = "focus", app = "0badcafe" })
	HOST.wait(0.2)
	answer(nil)
	eq(list[1], "+$250  Salary  22/12 14:05", "a refusal leaves what is there")
end)

case("another character: nothing of the last one's stays", function()
	HOST.server("xel:client:unload")
	eq(next(apps), nil, "the tile")
	load("B2", 7, 0)
	HOST.wait(2.1)
	eq(apps.bank.own, "00112233445566aa") eq(pictures, 1, "the picture is given to the game once")
	eq(texts["0C7108C0"], "$7") eq(texts["BF03BCA5"], "Your ID: B2") eq(list[1], "Nothing yet")
end)

case("an answer that comes after they left: dropped", function()
	HOST.wait(4)
	table.insert(queue, { kind = "focus", app = "0badcafe" })
	HOST.wait(0.2)
	HOST.server("xel:client:unload")
	list = nil
	answer({ { label = "Salary", description = "x", right = "+$1" } })
	eq(list, nil)
end)

HOST.print(`\n{passed} passed, {failed} failed`)
