-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.

-- xel_landmarks in the game: which of the game's shops are on the map, for whom, and in which colour.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    landmarks: " .. name) else failed += 1 HOST.print("FAIL  landmarks: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
local offered, answer = nil, nil
local core = nil -- its second list, when it has one
function call(to, name, owner, title, list)
	if name == "moreBlips" then
		assert(to == "xel_core" and owner == "xel_landmarks")
		return core and core(title)
	end
	assert(to == "xel_core" and name == "blipKinds" and owner == "xel_landmarks", name)
	offered = { title = title, list = list }
	return answer
end
if NEWER then peds.act = function() end end

LOAD()
emit("resource_started", "xel_landmarks")

local total, on = 0, 0
for _, kind in Config.kinds do
	total += #kind.at
	on += kind.on and #kind.at or 0
end
local function count(icon, colour)
	local n = 0
	for _, m in HOST.marks do
		if (not icon or m.icon == icon) and (not colour or m.colour == colour) then n += 1 end
	end
	return n
end
local FUEL, STORE, GUN, BANK = "blip_store_gas_station", "blip_store_convenience", "blip_store_gun", "blip_location_bank"
local choose = HOST.provided.blipsChosen
local function join(language)
	HOST.server("xel:client:load", { source = 7, citizenid = "A" .. language, fullname = "Ann Moss", money = {}, metadata = {}, items = {}, job = {}, gang = {} },
		{ jobs = {}, gangs = {}, items = {}, groups = {}, config = { currency = "$", locale = language } })
	HOST.wait(2.5)
end

case("nothing before a character is chosen; then the kinds that are on", function()
	HOST.pos = { x = 0, y = 0, z = 5 }
	HOST.wait(5)
	eq(HOST.marks, nil, "too early")
	join("en")
	eq(#HOST.marks, on)
	eq(count(BANK), 0, "banks are off until a player wants them")
	for _, m in HOST.marks do
		assert(m.kind == "place" and m.label ~= "" and utf8.len(m.label) <= 32 and m.colour and m.icon:match("^blip_"), m.label)
	end
end)

case("every kind is offered to the menu, in the server's language", function()
	local kinds = 0
	for _ in Config.kinds do kinds += 1 end
	eq(#offered.list, kinds) eq(offered.title, Config.text.en.title)
	local by = {}
	for _, k in offered.list do by[k.id] = k end
	eq(by.fuel.now, PINNED and "always" or "on") eq(by.stores.now, "on") eq(by.banks.now, "off") eq(by.stores.count, #Config.kinds.stores.at) eq(by.stores.label, "Stores")
	join("fr")
	eq(offered.title, Config.text.fr.title) eq(count(nil, nil), on)
	local names = {}
	for _, m in HOST.marks do names[m.label] = true end
	assert(names["Station-service"] and not names["Petrol station"], "the map's names")
	for language, own in Config.text do
		for id in Config.kinds do assert(type(own[id]) == "table" and #own[id] == 2, `{language}: {id}`) end
	end
	join("en")
end)

case("by default nothing stays at the edge of the small map, however far away", function()
	if PINNED then return end
	HOST.pos = { x = Config.kinds.guns.at[1][1] + 5, y = Config.kinds.guns.at[1][2], z = 5 }
	HOST.wait(2.5)
	eq(count(nil, "pink"), 0, "pink at the edge") eq(Config.always, 0)
	for id, kind in Config.kinds do eq(kind.always, nil, id) end
	eq(count(FUEL, Config.kinds.fuel.colour), #Config.kinds.fuel.at, "petrol stations in their own colour")
end)

case("a server that wants them there: all of some, the nearest of others, as they change on the way", function()
	if not PINNED then return end
	local near = Config.kinds.guns.at
	HOST.pos = { x = near[1][1] + 5, y = near[1][2], z = 5 }
	HOST.wait(2.5)
	eq(count(FUEL, "pink"), #Config.kinds.fuel.at, "petrol stations") eq(count(GUN, "pink"), 1) eq(count(STORE, "pink"), 1)
	local function pinned() for _, m in HOST.marks do if m.icon == GUN and m.colour == "pink" then return m.x end end end
	eq(pinned(), near[1][1])
	HOST.pos = { x = near[2][1] + 5, y = near[2][2], z = 5 }
	HOST.wait(2.5)
	eq(pinned(), near[2][1], "the one they are at")
	-- A few steps to and fro halfway between two don't swap them.
	local mid = { x = (near[1][1] + near[2][1]) / 2, y = (near[1][2] + near[2][2]) / 2 }
	HOST.pos = { x = mid.x, y = mid.y, z = 5 } HOST.wait(2.5)
	local first, swaps = pinned(), 0
	for i = 1, 8 do
		HOST.pos = { x = mid.x + (i % 2 == 0 and 8 or -8), y = mid.y, z = 5 } HOST.wait(2.5)
		if pinned() ~= first then swaps += 1 first = pinned() end
	end
	assert(swaps <= 1, swaps .. " swaps")
end)

case("what a player chooses shows at once, and is asked for again after a restart", function()
	choose({ kinds = { stores = "off" }, nearest = true }) eq(count(STORE), 0)
	choose({ kinds = { stores = "always" }, nearest = true }) eq(count(STORE, "pink"), #Config.kinds.stores.at)
	choose({ kinds = { banks = "on" }, nearest = false }) eq(count(BANK), #Config.kinds.banks.at) eq(count(BANK, "pink"), 0, "no nearest") eq(count(FUEL, "pink"), PINNED and #Config.kinds.fuel.at or 0)
	answer = { kinds = { guns = "off" }, nearest = true }
	HOST.wait(2.5)
	eq(count(GUN), 0, "what the core kept") eq(count(BANK), 0)
	answer = nil
	choose("rubbish") choose({})
	eq(#HOST.marks, on, "as the server has it")
end)

case("a shop put down with /place has the only blip there; the others stay, and it comes back when the place goes", function()
	local stores, fuel, customs = Config.kinds.stores.at, Config.kinds.fuel.at, Config.kinds.customs.at
	local function with(list) choose({ kinds = {}, nearest = true, places = list }) end
	with({ { x = stores[1][1] + 12, y = stores[1][2] - 9, icon = STORE }, { x = customs[1][1], y = customs[1][2], icon = "blip_store_mod_vehicle" },
		{ x = fuel[1][1], y = fuel[1][2], icon = BANK }, "rubbish", { x = 1 } })
	eq(count(STORE), #stores - 1) eq(count(Config.kinds.customs.icon), #customs - 1, "a workshop") eq(count(FUEL), #fuel, "another sort beside it")
	with({ { x = stores[1][1] + 40, y = stores[1][2], icon = STORE } }) eq(count(STORE), #stores, "too far to be it")
	with("rubbish") eq(#HOST.marks, on) choose({}) eq(#HOST.marks, on)
end)

case(if NEWER then "the big map is open: each kind in its own colour" else "an older platform build: pink also on the big map, where the others are squares", function()
	if not PINNED then choose({ kinds = { fuel = "always" }, nearest = true }) end
	local pink = count(nil, "pink")
	assert(pink > 0)
	HOST.map_open = true HOST.wait(2.5)
	eq(count(nil, "pink"), NEWER and 0 or pink) if NEWER then eq(count(FUEL, Config.kinds.fuel.colour), #Config.kinds.fuel.at) end
	HOST.map_open = false HOST.wait(0.5)
	eq(count(nil, "pink"), pink)
	choose({})
end)

-- Last: a game that was told no once asks for no more than that again.
case("more than the server allows: the nearest ones, without asking again and again", function()
	local every = {}
	for id in Config.kinds do every[id] = "on" end
	assert(total > 100, "nothing to cut")
	choose({ kinds = every, nearest = true }) eq(#HOST.marks, total, "a server that allows it")
	choose({}) HOST.marks_max = 100
	choose({ kinds = every, nearest = true }) eq(#HOST.marks, 100)
	local far, left = 0, math.huge
	local function away(x, y) return math.sqrt((x - HOST.pos.x) ^ 2 + (y - HOST.pos.y) ^ 2) end
	local has = {}
	for _, m in HOST.marks do far = math.max(far, away(m.x, m.y)) has[m.x .. " " .. m.y] = true end
	for _, kind in Config.kinds do for _, at in kind.at do if not has[at[1] .. " " .. at[2]] then left = math.min(left, away(at[1], at[2])) end end end
	assert(far <= left, "a nearer one was left out")
	local marks, sent = map.marks, 0
	map.marks = function(list) sent += 1 return marks(list) end
	HOST.wait(10)
	eq(sent, 0, "sent though nothing changed")
	-- A core that draws the rest: ours are those it leaves, asked for once.
	local asked = 0
	core = function(list)
		asked += 1
		eq(#list, total) assert(list[1]:match("^%-?[%d.]+|%-?[%d.]+|5|%d+|blip_[%w_]+|%a+|.+$"), list[1])
		local mine = {}
		for i = 1, 40 do mine[i] = i * 2 end
		return mine
	end
	HOST.wait(35)
	eq(#HOST.marks, 40, "those it leaves") assert(asked >= 1 and asked <= 2, asked)
	core = nil
	HOST.wait(35) eq(#HOST.marks, 100, "it has stopped")
	map.marks, HOST.marks_max = marks, nil
	choose({})
end)

HOST.print(`\n{passed} passed, {failed} failed`)
