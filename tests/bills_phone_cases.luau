-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_bills' app in the game's own phone: its words, the list and its pages, paying and cancelling from it.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    bills in the phone: " .. name) else failed += 1 HOST.print("FAIL  bills in the phone: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
function call() return nil end
local apps, texts, list, queue = {}, nil, nil, {}
local held = 2 -- times the picture of the last run is still there
if not OLD then
	phone = {
		available = function() return true end,
		app_add = function(name, words, _, screen) apps[name] = { words = words, screen = screen } return "0badcafe" end,
		app_remove = function(name) apps[name] = nil return true end,
		picture = function(_, b64) if held > 0 then held -= 1 error("the last one is still there") end assert(#b64 % 4 == 0 and b64:sub(1, 8) == "iVBORw0K", "not a PNG") return "00112233445566aa" end,
		app_icon = function(name, key) apps[name].own = key end,
		capture = function() return true end,
		hide = function() return true end,
		screen_rows = function() end,
		screen_texts = function(_, t) for _, w in t do assert(#w <= 256, "too long") end texts = t end,
		screen_list = function(_, rows) assert(#rows <= 11, "too many rows") for _, w in rows do assert(#w <= 256 and utf8.len(w), "a row") end list = rows end,
		events = function() local q = queue queue = {} return q end,
	}
end

LOAD()
emit("resource_started", "xel_bills")
local SHARED = { config = { interaction = "native", locale = "en", currency = "$" }, jobs = {}, gangs = {}, items = {}, groups = {} }
local function load(id, job)
	HOST.server("xel:client:load", { source = 7, citizenid = id, job = job or { name = "unemployed", onDuty = false, grade = { level = 0 } }, items = {}, money = { bank = 1000, cash = 40, dirty = 0 }, metadata = {} }, SHARED)
end
local CB = "xel:cb:xel_bills"
local function asks(name)
	local n = 0
	for _, s in HOST.sent do if s.name == CB and (s.args or s)[2] == name then n += 1 end end
	return n
end
local function answer(...) HOST.server("xel:cbr:xel_bills", HOST.last(CB)[1], true, ...) end
local function event(kind, index, inlist) table.insert(queue, { kind = kind, app = "0badcafe", index = index, list = inlist }) HOST.wait(0.1) end
local function choose(words)
	for i, w in list do if w:find(words, 1, true) then return event("select", i - 1, true) end end
	error(`no row "{words}" in: {table.concat(list, " | ")}`, 2)
end
local function has(words) for _, w in list do if w:find(words, 1, true) then return true end end return false end
local function owed(n, more)
	local out = {}
	for i = 1, n do out[i] = { id = `B{i}`, from = `Garage {i}`, to = "Bob Dale", what = "Tyres", amount = i * 100, age = "today" } end
	return out
end

if OLD then
	case("a game without phone apps: nothing, and no error", function()
		load("A1")
		HOST.wait(5)
		eq(asks("bills"), 0)
	end)
	HOST.print(`\n{passed} passed, {failed} failed`)
	return
end

case("the tile, and nothing to pay", function()
	load("A1")
	HOST.wait(2.1)
	eq(apps.bills.words, "Bills") eq(apps.bills.own, nil, "refused") HOST.wait(4.1) eq(apps.bills.own, "00112233445566aa", "its icon")
	eq(asks("bills"), 1)
	answer({ owe = {}, wrote = {}, boss = false })
	eq(texts["0C7108C0"], "$0") eq(texts["8C61189D"], "Nothing to pay") eq(list[1], "Nothing to pay") eq(#list, 1)
end)

case("a bill comes: asked for again, ready before the app opens", function()
	HOST.server("xel_bills:changed")
	eq(asks("bills"), 2)
	answer({ owe = owed(2), wrote = {}, boss = false })
	eq(texts["0C7108C0"], "$300") eq(texts["8C61189D"], "To pay: 2") eq(texts["BF03BCA5"], "Garage 1: $100")
	eq(#list, 2) eq(list[1], "$100  Garage 1: Tyres")
end)

case("one bill, step back, then paid by bank: only its number and the account are sent", function()
	choose("Garage 2")
	assert(has("Pay in cash ($40): not enough"), table.concat(list, " | "))
	choose("not enough") eq(asks("pay"), 0, "too little money pays nothing")
	choose("Back") eq(#list, 2)
	choose("Garage 2") choose("Pay by bank ($1,000)")
	eq(asks("pay"), 1)
	local sent = HOST.last(CB) eq(sent[3], "B2") eq(sent[4], "bank") eq(sent[5], nil)
	eq(#list, 1, "wait") event("select", 0, true) event("select", 1, true)
	eq(asks("pay"), 1, "chosen twice")
	answer({ owe = owed(1), wrote = {}, boss = false })
	eq(#list, 1) eq(list[1], "$100  Garage 1: Tyres") eq(texts["0C7108C0"], "$100")
end)

case("a change while one bill is open: it stays in front of them, the words follow", function()
	choose("Garage 1")
	HOST.server("xel_bills:changed")
	answer({ owe = owed(3), wrote = {}, boss = false })
	assert(has("Pay by bank"), "the bill went away") eq(texts["8C61189D"], "To pay: 3")
	event("back") eq(#list, 3, "back: the list as it is now")
end)

case("more than the list holds: pages, and the right bill on the second", function()
	HOST.server("xel_bills:changed")
	answer({ owe = owed(15), wrote = {}, boss = false })
	eq(#list, 11) eq(list[11], "More »")
	choose("More") eq(#list, 5) eq(list[1], "$1,100  Garage 11: Tyres")
	choose("Garage 13") choose("Pay by bank") -- 1300: more than they have
	eq(asks("pay"), 1)
	event("back")
	HOST.server("xel_bills:changed")
	answer({ owe = owed(11), wrote = {}, boss = false })
	eq(#list, 11) eq(list[11], "$1,100  Garage 11: Tyres", "as many as it holds: no page more")
end)

case("their job writes bills: the first row asks for the form, on duty only", function()
	local n = #HOST.sent
	event("select", 0, false)
	for i = n + 1, #HOST.sent do assert(HOST.sent[i].name ~= "xel_bills:write", "no job, and yet") end
	HOST.server("xel:client:update", "job", { name = "mechanic", onDuty = true, grade = { level = 1 } })
	eq(texts["BF03BCA5"], "Write a bill")
	event("select", 0, false)
	assert(HOST.last("xel_bills:write"), "not asked")
	HOST.server("xel:client:update", "job", { name = "mechanic", onDuty = false, grade = { level = 1 } })
	eq(texts["BF03BCA5"], "Garage 1: $100")
end)

case("the bills they wrote: opened, one cancelled", function()
	HOST.server("xel_bills:changed")
	answer({ owe = {}, wrote = owed(2), boss = true })
	eq(list[1], "Owed to the company: $300 »") eq(list[2], "Nothing to pay")
	choose("Owed to the company") eq(#list, 3)
	choose("$200") choose("Cancel this bill")
	eq(asks("cancel"), 1) eq(HOST.last(CB)[3], "B2")
	answer(nil) -- no: what was there
	eq(list[1], "Owed to the company: $300 »")
end)

case("one being paid can't be opened", function()
	HOST.server("xel_bills:changed")
	local some = owed(1) some[1].busy = true
	answer({ owe = some, wrote = {}, boss = false })
	eq(list[1], "Garage 1: Being paid")
	event("select", 0, true) eq(list[1], "Garage 1: Being paid")
end)

case("another character: nothing of the last one's stays", function()
	HOST.server("xel:client:unload")
	eq(next(apps), nil, "the tile")
	load("B2")
	HOST.wait(2.1)
	eq(texts["8C61189D"], "Nothing to pay") eq(list[1], "Nothing to pay")
	HOST.server("xel:client:unload")
	list = nil
	answer({ owe = owed(1), wrote = {}, boss = false })
	eq(list, nil, "an answer after they left")
end)

HOST.print(`\n{passed} passed, {failed} failed`)
