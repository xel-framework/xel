-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.

local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    " .. name) else failed += 1 HOST.print("FAIL  " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

local PLAYER = function()
	return {
		source = 7, citizenid = "ABCD2345", fullname = "Ann Moss", group = "user",
		job = { name = "police", label = "Police", onDuty = true, grade = { level = 1, label = "Officer" } },
		gang = { name = "none", label = "None", grade = { level = 0, label = "None" } },
		money = { cash = 10, bank = 20, dirty = 0 }, metadata = { hunger = 80.4, thirst = 50 }, items = {},
	}
end
local INIT = { locale = {}, currency = "$", keys = { inventory = "f2", interact = "e", hud = "z", cancel = "x" }, pad = { inventory = "rb+down", interact = "right" }, theme = {}, death = true, blips = { enabled = true, max = 3 } }

LOAD()
emit("resource_started", "xel_core")

case("says hello until it is answered, then stops", function()
	eq(HOST.count("xel:hello:player"), 1, "hellos")
	eq(HOST.last("xel:hello:player")[1], false, "story")
	HOST.wait(6.5)
	eq(HOST.count("xel:hello:player"), 3, "hellos")
	HOST.server("xel:client:init", INIT)
	HOST.server("xel:client:characters", { open = true, max = 3, list = {}, models = {} })
	HOST.wait(7)
	eq(HOST.count("xel:hello:player"), 3, "hellos after init")
	eq(HOST.persistent, true, "page kept")
end)

case("whether the game gives a weapon without drawing it: by what every resource sees, not only the platform's own", function()
	local was = weapon
	local function said(is, ways)
		weapon, weapon_ways = is, ways
		HOST.server("xel:client:again")
		return HOST.last("xel:hello:player")[2]
	end
	-- `weapon_ways` is for the platform's `weapons` resource: here there never is one, and it must not matter.
	local new, old, odd = said({ carried = function() end }, nil), said({}, nil), said({}, { "give", "select" })
	weapon, weapon_ways = was, nil
	HOST.server("xel:client:characters", { open = true, max = 3, list = {}, models = {} })
	eq(new, true, "a game that can") eq(old, false, "an older one") eq(odd, false, "by the list alone")
end)

case("what comes before the page is ready is shown once it is", function()
	HOST.server("xel:client:characters", { open = true, max = 3, list = {}, models = {} })
	eq(#HOST.page, 0, "messages too early")
	eq(HOST.focus, false, "focus too early")
	HOST.route("ready", {})
	eq(HOST.page[1].action, "init", "first message")
	eq(HOST.shown("characters").open, true)
	eq(HOST.focus, true, "focus")
	-- And, once a visit, asked to measure its own files.
	eq(HOST.shown("files").files["ui/main.js"] > 1000, true, "the page's files not measured")
end)

case("choosing a character: focus back to the game, HUD on, put in place", function()
	HOST.route("characterSelect", { citizenid = "ABCD2345" })
	eq(HOST.last("xel:char:select")[1], "ABCD2345")
	HOST.server("xel:client:load", PLAYER(), { jobs = {}, gangs = {}, items = {}, groups = {}, config = { currency = "$" } })
	HOST.server("xel:client:characters", { open = false })
	eq(HOST.focus, false, "focus")
	eq(HOST.shown("hud").cash, 10)
	HOST.server("xel:client:spawn", { position = { x = 100, y = 50, z = 10 }, model = "1daa0fb76a94fc2c" })
	eq(HOST.count("xel:spawned"), 0, "too early")
	HOST.wait(6)
	eq(HOST.count("xel:spawned"), 1)
	eq(HOST.pos.x, 100)
	eq(HOST.skin, "1daa0fb76a94fc2c")
	eq(HOST.held, true, "the game's respawn held")
end)

case("the HUD gets only what changed", function()
	local n = #HOST.page
	HOST.server("xel:client:update", "money", { cash = 15, bank = 20, dirty = 0 })
	eq(#HOST.page, n + 1, "messages")
	eq(HOST.page[#HOST.page].cash, 15)
	eq(HOST.page[#HOST.page].bank, nil, "bank again")
	HOST.server("xel:client:update", "metadata", { hunger = 80.2, thirst = 50 })
	eq(#HOST.page, n + 1, "a fraction of hunger")
	HOST.map_open = true HOST.frame()
	eq(HOST.shown("hud").visible, false, "over the map")
	-- Hunger going down while the map is up doesn't bring it back over it.
	HOST.server("xel:client:update", "metadata", { hunger = 70, thirst = 50 })
	HOST.wait(0.1)
	for i = #HOST.page, 1, -1 do
		if HOST.page[i].action == "hud" and HOST.page[i].visible ~= nil then eq(HOST.page[i].visible, false, "shown over the map") break end
	end
	HOST.map_open = false HOST.frame()
	eq(HOST.shown("hud").visible, true)
end)

case("the HUD key shows everything while it is held", function()
	HOST.held_keys = { z = true }
	HOST.frame()
	eq(HOST.page[#HOST.page].peek, true)
	local n = #HOST.page
	HOST.frame() HOST.frame()
	eq(#HOST.page, n, "said again every frame")
	HOST.held_keys = nil
	HOST.frame()
	eq(HOST.page[#HOST.page].peek, false)
end)

case("the game's own HUD comes: all of ours with it, and gone with it", function()
	hud = { visible = function() return HOST.theirs end }
	HOST.theirs = true
	HOST.frame()
	eq(HOST.page[#HOST.page].along, true)
	HOST.theirs = nil -- a game that can't say
	HOST.frame()
	eq(HOST.page[#HOST.page].along, false)
	hud = nil
end)

case("places: prompt in reach, for my job only, key sends it, marks on the map", function()
	HOST.server("xel:client:places", {
		{ id = 1, type = "bank", label = "Bank", prompt = "Open the bank", x = 100, y = 50, z = 10, radius = 2, blip = true },
		{ id = 2, type = "duty", label = "Desk", prompt = "Clinic", x = 100, y = 50.5, z = 10, radius = 5, blip = true, job = "ambulance" },
		{ id = 3, type = "x", label = "A very long label that has more than thirty-two letters", prompt = "Far", x = 900, y = 0, z = 0, radius = 2, blip = true },
		{ id = 4, type = "x", label = "Hidden", prompt = "Far", x = 800, y = 0, z = 0, radius = 2, blip = false },
		{ id = 5, type = "x", label = "Showroom", prompt = "Far", x = 700, y = 0, z = 0, radius = 2, blip = true, job = "ambulance", seen = "everyone" },
	})
	HOST.wait(2.5)
	eq(HOST.shown("prompt").text, "Open the bank")
	eq(#HOST.marks, 3, "marks: another job's icon for everyone too")
	eq(HOST.marks[1].kind, "after", "a point, not the flag of a race")
	eq(HOST.marks[1].listed, true, "in the list beside the map")
	assert(#HOST.marks[2].label <= 32, "label too long for the platform")
	-- The game's own map is open: no prompt over it, and its keys are its own.
	local map_before = IsTitleOverlayOpen
	IsTitleOverlayOpen = function() return true end
	HOST.press("e")
	HOST.wait(0.5)
	eq(HOST.shown("prompt").visible, false) eq(HOST.last("xel:place:use"), nil)
	IsTitleOverlayOpen = map_before
	HOST.wait(0.5)
	HOST.press("e")
	eq(HOST.last("xel:place:use")[1], 1)
	assert(HOST.blocked.INPUT_COVER, "the key also takes cover")
	HOST.pos = { x = 500, y = 50, z = 10 }
	HOST.wait(0.5)
	eq(HOST.shown("prompt").visible, false) eq(HOST.blocked.INPUT_COVER, nil)
	local n = HOST.count("xel:place:use")
	HOST.press("e")
	eq(HOST.count("xel:place:use"), n, "used from afar")
end)

case("coordinates without a height: the game looks for the ground there", function()
	local to, asked = teleport.to, nil
	teleport.to = function(...) asked = table.pack(...) end
	HOST.server("xel:body:ground", { x = 1200, y = -350, z = 0 })
	HOST.wait(0.2)
	assert(asked, "nowhere") eq(asked[1], 1200) eq(asked[2], -350) eq(asked[4], true, "the ground") eq(asked[5].direct, true)
	asked = nil
	HOST.server("xel:body:ground", "rubbish")
	HOST.wait(0.2)
	eq(asked, nil)
	teleport.to = to
end)

case("places: their icon takes the colour asked for, and what has no pin is never black", function()
	local settings = table.clone(INIT)
	settings.blips = { enabled = true, max = 9, style = "icon" }
	HOST.server("xel:client:init", settings)
	local function at(id, icon, colour)
		return { id = id, type = "x", label = "P" .. id, prompt = "x", x = 100 + id, y = 50, z = 10, radius = 1, blip = true, icon = icon, colour = colour }
	end
	HOST.server("xel:client:places", {
		at(1, "blip_store_gun", "red"), at(2, "blip_store_gun"), at(3, "blip_store_gun", "mauve"), at(4, "blip_ambient_atm", "green"),
		at(5, "blip_emoji_fire"), at(6, "blip_car", "black"), at(7, "blip_vehicle_stolen", "black"), at(8, nil, "red"),
	})
	HOST.wait(2.5)
	local got = {}
	for _, m in HOST.marks do
		got[m.label] = { m.colour or "-", m.icon_colour or "-" }
	end
	for label, want in { P1 = { "red", "-" }, P2 = { "-", "-" }, P3 = { "-", "-" }, P4 = { "-", "green" }, P5 = { "-", "white" }, P6 = { "-", "white" }, P7 = { "black", "-" }, P8 = { "-", "-" } } do
		eq(got[label][1], want[1], label .. " colour") eq(got[label][2], want[2], label .. " icon_colour")
	end
end)

case("places: up to blips.max on the map, nearest first, the 12 nearest listed; a build that takes 20 gets 20", function()
	local settings = table.clone(INIT)
	settings.blips = { enabled = true, max = 70, style = "icon", listed = true }
	HOST.server("xel:client:init", settings)
	HOST.pos = { x = 0, y = 0, z = 10 }
	local list = {}
	for id = 1, 90 do
		list[id] = { id = id, type = "fuel", label = "F" .. id, prompt = "x", x = 1000 - id * 10, y = 0, z = 10, radius = 1, blip = true }
	end
	HOST.server("xel:client:places", list)
	HOST.wait(2.5)
	eq(#HOST.marks, 70, "as many as blips.max")
	local listed, far = 0, 0
	for _, m in HOST.marks do
		listed += m.listed and 1 or 0
		far = math.max(far, m.x)
	end
	eq(listed, 12, "rows beside the map") eq(far, 790, "the nearest ones")
	eq(HOST.marks[1].label, "F90") eq(HOST.marks[1].listed, true)
	local marks = map.marks
	map.marks = function(l)
		if #l > 20 then error("at most 20 race marks") end
		HOST.marks = l
		return true
	end
	HOST.server("xel:client:places", table.move(list, 1, 89, 1, {}))
	HOST.wait(2.5)
	eq(#HOST.marks, 20, "an older build") eq(HOST.marks[1].kind, "place", "icons kept")
	map.marks = marks
	HOST.server("xel:client:init", INIT)
	HOST.server("xel:client:places", {})
	HOST.wait(2.5)
end)

case("places: the list beside the map has the nearest of each kind first, then the nearest of the rest", function()
	local settings = table.clone(INIT)
	settings.blips = { enabled = true, max = 70, style = "icon", listed = true }
	HOST.server("xel:client:init", settings)
	HOST.pos = { x = 0, y = 0, z = 10 }
	local list = {}
	local function at(x, label)
		table.insert(list, { id = #list + 1, type = "x", label = label, prompt = "x", x = x, y = 0, z = 10, radius = 1, blip = true })
	end
	for n = 1, 20 do at(n * 10, "Clothes") end
	at(900, "Police") at(500, "Bank") at(700, "Bank")
	local function rows()
		HOST.server("xel:client:places", list) HOST.wait(2.5)
		local got = {}
		for _, m in HOST.marks do
			if m.listed then table.insert(got, m.label .. m.x) end
		end
		table.sort(got)
		return got
	end
	local got = rows()
	eq(#got, 12, "rows")
	assert(table.find(got, "Police900"), "the only one of its kind, far away")
	assert(table.find(got, "Bank500") and not table.find(got, "Bank700"), "the nearest bank alone")
	assert(table.find(got, "Clothes100") and not table.find(got, "Clothes110"), "the rest go to the nearest")
	HOST.pos = { x = 1000, y = 0, z = 10 }
	HOST.wait(2.5)
	local there = {}
	for _, m in HOST.marks do
		if m.listed then there[m.label .. m.x] = true end
	end
	assert(there.Police900 and there.Clothes200 and not there.Clothes10, "the rows follow the player")
	HOST.pos = { x = 0, y = 0, z = 10 }
	for n = 1, 15 do at(20 + n * 10 + 1, "Kind" .. n) end
	got = rows()
	eq(#got, 12, "more kinds than rows")
	assert(table.find(got, "Clothes10") and not table.find(got, "Clothes20"), "one of each")
	assert(table.find(got, "Kind11131") and not table.find(got, "Kind12141") and not table.find(got, "Police900"), "the nearest kinds")
	HOST.server("xel:client:init", INIT) HOST.server("xel:client:places", {}) HOST.wait(2.5)
end)

case("places all over a big map: as many as the server allows, and the nearest 100 where it doesn't", function()
	local settings = table.clone(INIT)
	settings.blips = { enabled = true, max = 300, style = "icon" }
	HOST.server("xel:client:init", settings)
	HOST.pos = { x = 0, y = 0, z = 10 }
	local list = {}
	for id = 1, 212 do
		list[id] = { id = id, type = "fuel", label = "F" .. id, prompt = "x", x = id * 10, y = 0, z = 10, radius = 1, blip = true }
	end
	HOST.server("xel:client:places", list) HOST.wait(2.5)
	eq(#HOST.marks, 212, "all of them")
	HOST.marks_max = 100
	HOST.server("xel:client:places", list) HOST.wait(2.5)
	eq(#HOST.marks, 100, "what it takes") eq(HOST.marks[100].label, "F100", "the nearest")
	local marks, sent = map.marks, 0
	map.marks = function(l) sent += 1 return marks(l) end
	HOST.server("xel:client:places", list) HOST.wait(6)
	eq(sent, 1, "asked for too many again")
	map.marks, HOST.marks_max = marks, nil
	HOST.server("xel:client:init", INIT) HOST.server("xel:client:places", {}) HOST.wait(2.5)
end)

case("areas: discs on a platform that has them, said again or forgotten; nothing lost on one that hasn't", function()
	local zone = { { x = 10, y = 20, z = 3, radius = 80, label = "Witness", flashing = true } }
	eq(HOST.provided.areas("my_police", zone), nil, "no second list at all")
	HOST.blips = nil
	map.blips = function(l)
		if TINT and l and l[1] and l[1].radius == 0 then error("a blip's radius is 1 to 5000 metres") end
		HOST.blips = l
		return true
	end
	local done = HOST.provided.areas("my_police", zone)
	if not TINT then
		eq(done, nil, "no areas there") eq(HOST.blips, nil, "the try is taken off")
	else
		eq(done, true) eq(#HOST.blips, 1) eq(HOST.blips[1].radius, 80) eq(HOST.blips[1].style, "1c86eeff")
		zone[1].flashing = false
		HOST.provided.areas("my_police", zone) eq(HOST.blips[1].style, "6d6be4b8", "still")
		eq(HOST.provided.areas("my_police", { "rubbish" }), nil) eq(#HOST.blips, 1)
		HOST.provided.areas("my_police", {}) eq(HOST.blips, nil, "taken off")
	end
	map.blips = nil
end)

case("more than the first list takes: the rest on the second one, with their icon and colour", function()
	-- TINT: a platform whose second list has every colour refuses one that is no hash.
	map.blips = function(l)
		if TINT and l and l[1].tint == "none" then error("not a hash") end
		HOST.blips = l
		return true
	end
	local settings = table.clone(INIT)
	settings.blips = { enabled = true, max = 400, style = "icon", listed = true }
	HOST.server("xel:client:init", settings)
	HOST.pos = { x = 0, y = 0, z = 10 }
	local list = {}
	for id = 1, 450 do
		list[id] = { id = id, type = "fuel", label = "F" .. id, prompt = "x", x = id * 10, y = 0, z = 10, radius = 1, blip = true,
			icon = if id % 2 == 0 then "blip_store_gun" else "0x7FEC961B", colour = id % 2 == 0 and "red" or nil }
	end
	HOST.server("xel:client:places", list) HOST.wait(2.5)
	eq(#HOST.marks, 100, "the first list") eq(HOST.marks[1].label, "F1") eq(HOST.marks[1].at, nil)
	if not TINT then
		eq(HOST.blips, nil, "no colours there: the first list alone") eq(HOST.provided.moreBlips("my_shops", {}), nil)
	else
	eq(#HOST.blips, 300, "the second")
	local by = {}
	for _, b in HOST.blips do by[b.label] = b end
	eq(by.F202.tint, "93efb87c") eq(by.F202.sprite, "66db6f9d") eq(by.F202.style, "b10e6543") eq(by.F201.tint, nil) eq(by.F201.sprite, "7fec961b")
	eq(by.F1, nil, "nothing twice")
	-- Another resource's share goes on the same list, and it draws the others itself.
	local theirs = {}
	for i = 1, 150 do theirs[i] = { x = i, y = 5, z = 5, label = "T" .. i, icon = "blip_store_gun", colour = i > 120 and "yellow" or "white", far = i } end
	local mine = HOST.provided.moreBlips("my_shops", theirs)
	eq(#mine, 100) eq(#HOST.blips, 350, "both") eq(mine[1], 1)
	eq(HOST.provided.moreBlips("my_shops", { "rubbish" }), nil)
	local rows = {}
	for i, m in theirs do rows[i] = `{m.x}|{m.y}|{m.z}|{m.far}|{m.icon}|{m.colour}|{m.label}` end
	eq(#HOST.provided.moreBlips("my_shops", rows), 100, "as texts") eq(#HOST.blips, 350)
	HOST.provided.moreBlips("my_shops", table.move(theirs, 1, 100, 1, {})) eq(#HOST.blips, 300, "taken back")
	HOST.provided.moreBlips("my_shops", theirs) HOST.wait(75) eq(#HOST.blips, 300, "one that has stopped is forgotten")
	end
	HOST.server("xel:client:places", table.move(list, 1, 50, 1, {})) HOST.wait(2.5)
	eq(#HOST.marks, 50) eq(HOST.blips, nil, "taken off")
	map.blips = function() return false end
	HOST.server("xel:client:places", list) HOST.wait(4.5)
	eq(#HOST.marks, 100, "refused: the first alone, as many as it took before") eq(HOST.blips, nil)
	map.blips = nil
	HOST.server("xel:client:init", INIT) HOST.server("xel:client:places", {}) HOST.wait(2.5)
end)

case("the game's own icons: off the map with blips.game = false alone, kept off, and back when it changes", function()
	local asked = {}
	local function init(game)
		local settings = table.clone(INIT)
		settings.blips = { enabled = true, max = 70, style = "icon", listed = true, game = game }
		HOST.server("xel:client:init", settings)
		HOST.wait(2.5)
	end
	init(false) -- a platform without it: nothing to ask, nothing breaks
	map.hide_game_icons = function(on_) assert(type(on_) == "boolean") table.insert(asked, on_) end
	init(true) eq(#asked, 0, "asked though the server keeps them")
	init(nil) eq(#asked, 0, "asked by a config from before")
	init(false) eq(asked[1], true, "still on the map")
	HOST.wait(4.5) eq(#asked >= 3, true, "not asked again: another resource may have let go")
	table.clear(asked)
	init(true) eq(asked[#asked], false, "not given back")
	local n = #asked
	HOST.wait(6) eq(#asked, n, "given back again and again")
	map.hide_game_icons = nil
	HOST.server("xel:client:init", INIT) HOST.wait(2.5)
end)

case("the world: a place may have no mark on the ground, or one of its own", function()
	Page.settings.markers = { enabled = true, distance = 25, kind = "cylinder", colour = "blue", scale = 0.5 }
	HOST.pos = { x = 100, y = 50, z = 10 }
	HOST.server("xel:client:places", {
		{ id = 1, type = "bank", label = "Bank", prompt = "x", x = 104, y = 50, z = 10, radius = 2, marker = false },
		{ id = 2, type = "bank", label = "Own", prompt = "x", x = 106, y = 50, z = 10, radius = 2, marker = { kind = "chevron", colour = "red", size = 0.6 } },
		{ id = 3, type = "bank", label = "Usual", prompt = "x", x = 108, y = 50, z = 10, radius = 2 },
	})
	HOST.wait(2)
	assert(not HOST.marker.place1, "a mark where an admin turned it off")
	eq(HOST.marker.place2.kind, "chevron") eq(HOST.marker.place2.colour, "red") eq(HOST.marker.place2.scale, 0.3)
	eq(HOST.marker.place3.kind, "cylinder") eq(HOST.marker.place3.colour, "blue") eq(HOST.marker.place3.scale, 0.5)
	HOST.server("xel:client:places", {})
	HOST.wait(2)
end)

case("what lies on the ground: a prompt next to it, and nothing in the world", function()
	HOST.server("xel:client:places", {})
	HOST.wait(1.2)
	local marks, labels = 0, 0
	for _ in HOST.marker do marks += 1 end
	for _ in HOST.labels or {} do labels += 1 end
	HOST.pos = { x = 100, y = 50, z = 10 }
	HOST.server("xel:client:drops", {
		{ id = 4, x = 101, y = 50, z = 10, prompt = "Pick up: Water ×2" },
		{ id = 5, x = 103, y = 50, z = 10, prompt = "Look through 3 things" },
	})
	HOST.wait(0.6)
	eq(HOST.shown("prompt").text, "Pick up: Water ×2")
	for _ in HOST.marker do marks -= 1 end
	for _ in HOST.labels or {} do labels -= 1 end
	eq(marks, 0, "a mark") eq(labels, 0, "a text")
	HOST.press("e")
	eq(HOST.last("xel:drop:take")[1], 4)
	HOST.server("xel:client:drops", { { id = 5, x = 103, y = 50, z = 10, prompt = "Look through 2 things" } })
	HOST.wait(0.6)
	eq(HOST.shown("prompt").visible, false, "from too far")
	HOST.pos = { x = 102, y = 50, z = 10 } HOST.wait(0.6)
	eq(HOST.shown("prompt").text, "Look through 2 things")
	HOST.car = { model = "aa" } HOST.wait(0.6) eq(HOST.shown("prompt").visible, false, "from the seat of a car")
	HOST.car = nil HOST.wait(0.6) eq(HOST.shown("prompt").text, "Look through 2 things", "out of it again")
	HOST.server("xel:client:drops", "x") HOST.wait(0.6) eq(HOST.shown("prompt").visible, false)
end)

case("a prompt about somebody leaves the place to the button on them, another one doesn't", function()
	local ask, spot = HOST.provided.prompt, Places.spot
	HOST.pos = { x = 100, y = 50, z = 10 }
	local function say(about) -- as its script does: again and again
		for _ = 1, 4 do ask("bags", "Pull", about) HOST.wait(0.3) end
		return HOST.shown("prompt").text
	end
	eq(say(true), "Pull", "nobody with a button: down, or without the button")
	local there = { id = 9, x = 101, y = 50, z = 10, radius = 2, prompt = "Interact" }
	Places.spot = function(kind, what, run) spot(kind, if kind == "person" then there else what, run) end
	HOST.wait(0.3)
	eq(say(true), "Interact")
	eq(say(nil), "Pull")
	Places.spot = spot
	ask("bags", false) HOST.wait(0.6)
	eq(HOST.shown("prompt").visible, false)
end)

case("blips of the staff: on the map wherever they are, never a prompt or a mark on the ground", function()
	local settings = table.clone(INIT)
	settings.blips = { enabled = true, max = 2, style = "icon" }
	HOST.server("xel:client:init", settings)
	Page.settings.markers = { enabled = true, distance = 25, kind = "cylinder", colour = "blue", scale = 1 }
	HOST.pos = { x = 100, y = 50, z = 10 }
	local list = {
		-- One where the player stands: a place would prompt there.
		{ id = 100, type = "blip", label = "Here", prompt = "x", x = 100, y = 50, z = 10, radius = 2, blip = true, mapOnly = true, icon = "blip_store_gun", pin = true, colour = "red" },
		-- The server knows it has no pin, though its name can't say.
		{ id = 101, type = "blip", label = "Unnamed", prompt = "x", x = 9000, y = 0, z = 0, radius = 2, blip = true, mapOnly = true, icon = "0xABCDEF01", pin = false, colour = "green" },
		{ id = 102, type = "blip", label = "Medics", prompt = "x", x = 9000, y = 9, z = 0, radius = 2, blip = true, mapOnly = true, job = "ambulance" },
		{ id = 1, type = "bank", label = "Bank", prompt = "Open", x = 110, y = 50, z = 10, radius = 2, blip = true },
		{ id = 2, type = "bank", label = "Bank 2", prompt = "Open", x = 111, y = 50, z = 10, radius = 2, blip = true },
		{ id = 3, type = "bank", label = "Bank 3", prompt = "Open", x = 112, y = 50, z = 10, radius = 2, blip = true },
	}
	for i = 1, 25 do
		table.insert(list, { id = 200 + i, type = "blip", label = "Far " .. i, prompt = "x", x = 5000 + i * 100, y = 0, z = 0, radius = 2, blip = true, mapOnly = true })
	end
	HOST.server("xel:client:places", list)
	HOST.wait(2.5)
	local shown = HOST.shown("prompt")
	assert(not shown or shown.visible ~= true, "a prompt at a blip")
	local n = HOST.count("xel:place:use")
	HOST.press("e")
	eq(HOST.count("xel:place:use"), n, "a blip used")
	assert(HOST.marker.place1 and not HOST.marker.place100, "a mark on the ground at a blip")
	local got = {}
	for _, m in HOST.marks do
		got[m.label] = m
	end
	eq(#HOST.marks, 27 + 2, "every blip of mine, and the 2 nearest places")
	assert(got.Here and got.Unnamed and got["Far 25"] and got.Bank and got["Bank 2"], "which ones")
	eq(got.Medics, nil, "a blip of another job")
	eq(got["Bank 3"], nil, "more places than blips.max")
	eq(got.Here.colour, "red") eq(got.Unnamed.icon_colour, "green") eq(got.Unnamed.colour, nil)
	-- A game from before build 195 takes 20: the nearest blips go in.
	HOST.marks_max = 20
	HOST.server("xel:client:places", list)
	HOST.wait(4.5)
	eq(#HOST.marks, 20, "an older game's limit")
	eq(HOST.marks[1].label, "Here", "the nearest first")
	HOST.marks_max = nil
	HOST.server("xel:client:places", {})
	HOST.server("xel:client:init", INIT)
	HOST.wait(2.5)
end)

case("a place with a picture of somebody's own: drawn by the resource that has it, else the game's icon of its type", function()
	local settings = table.clone(INIT)
	settings.blips = { enabled = true, max = 9, style = "icon", listed = true }
	HOST.server("xel:client:init", settings)
	HOST.pos = { x = 100, y = 50, z = 10 }
	HOST.server("xel:client:places", {
		{ id = 1, type = "shop", label = "Pets", prompt = "Buy", x = 110, y = 50, z = 10, radius = 2, blip = true, icon = "blip_store_food", pin = true, colour = "teal", own = "paw", ownColour = "green" },
		{ id = 2, type = "shop", label = "Guns", prompt = "Buy", x = 120, y = 50, z = 10, radius = 2, blip = true, icon = "blip_store_gun", pin = true, colour = "red" },
	})
	HOST.wait(2.5)
	eq(#HOST.marks, 2, "nobody has the picture") eq(HOST.marks[1].icon, "blip_store_food") eq(HOST.marks[1].colour, "teal")
	local ask = HOST.provided.iconMarks
	eq(ask(7, {}), nil) eq(ask("art", "x"), nil) eq(#ask("art", { "paw", 3 }), 0)
	HOST.wait(2.5)
	eq(#HOST.marks, 1, "one mark, not two") eq(HOST.marks[1].label, "Guns")
	eq(#ask("other", { "paw" }), 0, "the first who has it keeps it")
	local lent = ask("art", { "paw" })
	eq(#lent, 1) eq(lent[1].icon, "paw") eq(lent[1].colour, "green") eq(lent[1].label, "Pets") eq(lent[1].x, 110) eq(lent[1].listed, true)
	-- It can't draw it after all, or it stopped: ours again.
	ask("art", {}) HOST.wait(2.5) eq(#HOST.marks, 2) eq(#ask("art", {}), 0)
	ask("art", { "paw" }) HOST.wait(2.5) eq(#HOST.marks, 1) HOST.wait(8) eq(#HOST.marks, 2, "nobody said it any more")
	-- Not where the owner wants plain points.
	settings.blips.style = "dot" HOST.server("xel:client:init", settings) ask("art", { "paw" }) HOST.wait(2.5) eq(#ask("art", { "paw" }), 0)
	HOST.server("xel:client:init", INIT)
	HOST.server("xel:client:places", {})
	HOST.wait(2.5)
end)

case("the Map tab: every kind of blip, what is chosen shows at once, is kept when saved and taken back when not", function()
	HOST.server("xel:client:init", table.clone(INIT)) -- what is saved here stays out of the others'
	HOST.pos = { x = 100, y = 50, z = 10 }
	local long = string.rep("é", 40)
	HOST.server("xel:client:places", {
		{ id = 1, type = "garage", label = "Garage", prompt = "Open", x = 110, y = 50, z = 10, radius = 2, blip = true, icon = "blip_garage", colour = "teal" },
		{ id = 2, type = "garage", label = "Garage", prompt = "Open", x = 120, y = 50, z = 10, radius = 2, blip = true },
		{ id = 3, type = "bank", label = "Bank", prompt = "Open", x = 130, y = 50, z = 10, radius = 2, blip = true },
		{ id = 4, type = "duty", label = "Clinic desk", prompt = "Open", x = 130, y = 50, z = 10, radius = 2, blip = true, job = "ambulance" },
		{ id = 5, type = "atm", label = "No blip", prompt = "Open", x = 130, y = 50, z = 10, radius = 2, blip = false },
		{ id = 6, type = "blip", label = long, prompt = "x", x = 140, y = 50, z = 10, radius = 2, blip = true, mapOnly = true },
	})
	HOST.wait(2.5)
	local function names()
		local t = {}
		for _, m in HOST.marks do table.insert(t, m.label == long:sub(1, 64) and "long" or m.label) end
		table.sort(t)
		return table.concat(t, ",")
	end
	eq(names(), "Bank,Garage,Garage,long")
	-- Another resource's kinds come with them, and it hears what was chosen.
	local heard
	local call_before = call
	call = function(resource, name, c) eq(name, "blipsChosen") heard = { resource = resource, c = c } end
	local offer = { { id = "stores", label = "Stores", icon = "blip_store_food", colour = "teal", count = 9, now = "always" }, { id = "bad id", label = "x" }, { label = "y" } }
	local first = HOST.provided.blipKinds("city", "Around the city", offer)
	eq(next(first.kinds), nil, "nothing chosen yet") eq(first.nearest, true)
	eq(#first.places, 4, "ours on the map now") eq(type(first.places[1].x), "number")
	eq(HOST.provided.blipKinds("bad owner", "x", offer), nil) eq(HOST.provided.blipKinds("city", "x", "rubbish"), nil)
	HOST.server("xel:client:edit", "map")
	local tab = HOST.shown("edit")
	eq(tab.scene, "map") eq(#tab.map, 2, "groups")
	eq(tab.map[1].title, "Around the city") eq(#tab.map[1].kinds, 1, "only what makes sense") eq(tab.map[1].kinds[1].key, "city.stores") eq(tab.map[1].kinds[1].now, "always")
	eq(tab.map[2].own, true) eq(#tab.map[2].kinds, 3, "no other job's, none without a blip")
	eq(tab.map[2].kinds[1].label, "Bank") eq(tab.map[2].kinds[2].count, 2, "two garages, one kind") eq(tab.map[2].kinds[2].icon, "blip_garage")
	local key = tab.map[2].kinds[3].key
	eq(utf8.len(key), #"place." + 32, "a long name cut in whole letters")
	-- At once, without saving.
	HOST.route("editMap", { map = { kinds = { ["place.Garage"] = "off", [key] = "off", ["city.stores"] = "off" }, nearest = false } })
	eq(names(), "Bank") eq(heard.resource, "city") eq(heard.c.kinds.stores, "off") eq(heard.c.nearest, false)
	-- Given up: as it was.
	HOST.route("editClose", {})
	eq(names(), "Bank,Garage,Garage,long") eq(heard.c.kinds.stores, nil)
	-- Saved: it stays, and goes to the server.
	HOST.server("xel:client:edit", "map")
	HOST.route("editMap", { map = { kinds = { ["place.Bank"] = "off" } } })
	HOST.route("editSave", { ui = { map = { kinds = { ["place.Bank"] = "off" } } } })
	HOST.route("editClose", {})
	HOST.wait(4.5)
	eq(names(), "Garage,Garage,long") eq(HOST.last("xel:ui:save")[1].map.kinds["place.Bank"], "off")
	-- A resource that went says nothing more, and its kinds go.
	HOST.wait(12)
	HOST.server("xel:client:edit", "map") eq(#HOST.shown("edit").map, 1)
	HOST.route("editMap", { map = "rubbish" }) HOST.route("editMap", {})
	HOST.route("editClose", {})
	call = call_before
	HOST.server("xel:client:places", {})
	HOST.server("xel:client:init", INIT)
	HOST.wait(2.5)
end)

case("blips of the staff keep the icon they were given, whatever the style of the places", function()
	local settings = table.clone(INIT)
	HOST.pos = { x = 100, y = 50, z = 10 }
	for style, kind in { race = "start", dot = "after" } do
		settings.blips = { enabled = true, max = 9, style = style }
		HOST.server("xel:client:init", settings)
		HOST.server("xel:client:places", {
			{ id = 100, type = "blip", label = "Beach", prompt = "x", x = 900, y = 50, z = 10, radius = 2, blip = true, mapOnly = true, icon = "blip_store_gun", pin = true, colour = "red" },
			{ id = 1, type = "bank", label = "Bank", prompt = "Open", x = 150, y = 50, z = 10, radius = 2, blip = true, icon = "blip_location_bank", colour = "green" },
		})
		HOST.wait(2.5)
		local got = {}
		for _, m in HOST.marks do
			got[m.label] = m
		end
		eq(got.Beach.kind, "place", style .. ": a staff blip") eq(got.Beach.icon, "blip_store_gun", style .. ": its icon") eq(got.Beach.colour, "red", style .. ": its colour")
		eq(got.Bank.kind, kind, style .. ": a place") eq(got.Bank.icon, nil, style .. ": a place with an icon")
	end
	HOST.server("xel:client:places", {})
	HOST.server("xel:client:init", INIT)
	HOST.wait(2.5)
end)

case("the world: a mark at places near, someone where a place has one, for my job only", function()
	Page.settings.markers = { enabled = true, distance = 25, kind = "cylinder", colour = "blue", scale = 1 }
	HOST.pos = { x = 100, y = 50, z = 10 }
	local list = {
		{ id = 1, type = "bank", label = "Bank", prompt = "x", x = 104, y = 50, z = 10, radius = 2 },
		{ id = 2, type = "shop", label = "Shop", prompt = "x", x = 108, y = 50, z = 10, radius = 2, heading = -90, ped = "0c612b03bf8bde40" },
		{ id = 3, type = "duty", label = "Desk", prompt = "x", x = 102, y = 50, z = 10, radius = 2, job = "ambulance" },
		{ id = 4, type = "bank", label = "Far", prompt = "x", x = 160, y = 50, z = 10, radius = 2 },
	}
	HOST.server("xel:client:places", list)
	HOST.wait(2)
	assert(HOST.marker.place1 and not HOST.marker.place2 and not HOST.marker.place3 and not HOST.marker.place4, "which marks")
	assert(HOST.marker.place1.z < 10, "a mark floats at the height of the player")
	eq(#HOST.people, 1) eq(HOST.people[1].heading, 270) eq(HOST.people[1].model, "0c612b03bf8bde40")
	local asked = HOST.people_asked
	HOST.pos = { x = 150, y = 50, z = 10 }
	HOST.wait(4)
	assert(not HOST.marker.place1 and HOST.marker.place4, "the marks follow the player")
	eq(HOST.people_asked, asked, "people made again while walking")
	HOST.server("xel:client:places", {})
	HOST.wait(3)
	eq(next(HOST.marker), nil) eq(#HOST.people, 0)
	-- Where the player stands nobody appears; who is there already stays when they come close.
	HOST.pos = { x = 108, y = 50, z = 10 }
	HOST.server("xel:client:places", list)
	HOST.wait(3)
	eq(#HOST.people, 0, "somebody appeared in the player")
	HOST.pos = { x = 110, y = 50, z = 10 }
	HOST.wait(3)
	eq(#HOST.people, 1, "nobody came once they stepped aside")
	HOST.pos = { x = 108.5, y = 50, z = 10 }
	HOST.wait(3)
	eq(#HOST.people, 1, "they went when the player came close")
	HOST.server("xel:client:places", {})
	HOST.wait(3)
end)

case("the world: someone may stand beside the point, and the point keeps its mark then", function()
	Page.settings.markers = { enabled = true, distance = 25, kind = "cylinder", colour = "blue", scale = 1 }
	HOST.pos = { x = 100, y = 50, z = 10 }
	HOST.server("xel:client:places", {
		{ id = 7, type = "shop", label = "Shop", prompt = "x", x = 104, y = 50, z = 10, radius = 2, heading = 0, ped = "0c612b03bf8bde40", pedAt = { x = 106, y = 52, z = 10.5, heading = 180 } },
		{ id = 8, type = "shop", label = "Two", prompt = "x", x = 108, y = 50, z = 10, radius = 2, heading = 90, ped = "0c612b03bf8bde40", pedAt = { x = "bad" } },
	})
	HOST.wait(3)
	eq(#HOST.people, 2)
	eq(HOST.people[1].x, 106) eq(HOST.people[1].y, 52) eq(HOST.people[1].z, 10.5) eq(HOST.people[1].heading, 180)
	eq(HOST.people[2].x, 108) eq(HOST.people[2].heading, 90, "a bad spot: on the point")
	assert(HOST.marker.place7, "the point has its mark when its person stands aside")
	assert(not HOST.marker.place8, "who stands on the point is its mark")
	HOST.server("xel:client:places", {})
	HOST.wait(3)
end)

if peds.near then
	case("the world: the game's own person behind a shop's counter stays, and ours isn't shown there", function()
		Page.settings.markers = { enabled = true, distance = 25, kind = "cylinder", colour = "blue", scale = 1 }
		HOST.pos = { x = 150, y = 50, z = 10 }
		HOST.server("xel:client:places", {
			{ id = 21, type = "shop", label = "Shop", prompt = "x", x = 104, y = 50, z = 10, radius = 2, heading = 0, ped = "0c612b03bf8bde40", counter = true },
			{ id = 22, type = "garage", label = "Garage", prompt = "x", x = 104, y = 60, z = 10, radius = 2, heading = 0, ped = "0c612b03bf8bde40" },
		})
		HOST.wait(3)
		eq(#HOST.people, 2, "none of the game's yet")
		local clerk = { model = "f3bfd1424bb6885d", x = 104.2, y = 50, z = 10, heading = 0, dead = false }
		local walker = { model = "0000000000000001", x = 104, y = 61, z = 10, heading = 0, dead = false }
		HOST.passers = { walker }
		HOST.pos = { x = 120, y = 50, z = 10 }
		HOST.wait(4)
		eq(#HOST.people, 2, "a garage isn't a counter")
		-- Somebody who walks past the counter isn't its clerk.
		for i = 1, 8 do
			HOST.passers = { { model = "0000000000000001", x = 103 + i * 0.35, y = 50, z = 10, heading = 0, dead = false } }
			HOST.wait(0.6)
		end
		eq(#HOST.people, 2, "someone walked past")
		HOST.passers = { clerk }
		HOST.wait(4)
		eq(#HOST.people, 1) eq(HOST.people[1].y, 60, "the garage's stays")
		eq(World.theirs(21).x, 104.2) eq(World.theirs(22), nil)
		-- Robbed, they run: nobody of ours takes their place in front of the player.
		HOST.passers = {}
		HOST.wait(4)
		eq(#HOST.people, 1, "ours came while the player was there")
		HOST.pos = { x = 180, y = 50, z = 10 }
		HOST.wait(4)
		eq(#HOST.people, 2, "far away: ours again, until the game has one")
		HOST.server("xel:client:places", {})
		HOST.pos = { x = 0, y = 0, z = 0 }
		HOST.wait(3)
	end)
end

case("the world: the person of a place raises their hands as asked, and the server hears who is aimed at", function()
	Page.settings.markers = { enabled = true, distance = 25, kind = "cylinder", colour = "blue", scale = 1 }
	HOST.pos = { x = 100, y = 50, z = 10 }
	local function list(pose)
		return {
			{ id = 11, type = "shop", label = "Shop", prompt = "x", x = 104, y = 50, z = 10, radius = 2, heading = 0, ped = "0c612b03bf8bde40" },
			{ id = 12, type = "robbery", label = "Jeweller", prompt = false, x = 108, y = 50, z = 10, radius = 2, heading = 0, ped = "0c612b03bf8bde40", pose = pose, marker = false },
		}
	end
	HOST.server("xel:client:places", list(nil))
	HOST.wait(3)
	eq(#HOST.people, 2)
	eq(HOST.acts[1], nil, "nobody asked") eq(HOST.acts[2], nil, "nobody asked")
	HOST.server("xel:client:places", list("hands_up"))
	HOST.wait(2)
	eq(HOST.acts[2], "hands_up") eq(HOST.acts[1], nil, "the other one")
	HOST.server("xel:client:places", list(nil))
	HOST.wait(2)
	eq(HOST.acts[2], "stand", "standing again")
	-- Aiming at the second: the server is told its place, once, and again after a while.
	local sent = HOST.count("xel:place:aimed")
	HOST.aimed = 2
	HOST.wait(1)
	eq(HOST.count("xel:place:aimed"), sent + 1) eq(HOST.last("xel:place:aimed")[1], 12)
	HOST.wait(3.5)
	eq(HOST.count("xel:place:aimed"), sent + 2, "told again")
	HOST.aimed = nil
	HOST.wait(4)
	eq(HOST.count("xel:place:aimed"), sent + 2, "told without an aim")
	-- No key at a quiet place, however near.
	HOST.pos = { x = 108.5, y = 51, z = 10 }
	HOST.wait(1)
	assert(not HOST.marker.place12, "a mark at a quiet place")
	HOST.server("xel:client:places", {})
	HOST.wait(3)
end)

case("weapons that left the pockets are taken back, once out of the car", function()
	HOST.in_car = true
	HOST.server("xel:body:disarm", { "13a8dc79" })
	HOST.wait(1)
	eq(#HOST.removed, 0)
	HOST.in_car = false
	HOST.wait(4)
	eq(HOST.removed[1], "13a8dc79") eq(#HOST.removed, 1)
	HOST.server("xel:body:disarm", "nonsense")
end)

case("the game's own pickup and hand-over are switched off where the platform can, and given back when the server says so", function()
	local held, calls = {}, 0
	interaction = { block = function(name, on, opts)
		calls += 1
		assert(opts and opts.claim == "xel", "no claim of its own")
		if name == "nonsense" then error("unknown interaction") end
		held[name] = on or nil
		return true
	end }
	local settings = table.clone(INIT)
	settings.gameActions = { "pickup", "hand_over_weapon", "nonsense" }
	HOST.server("xel:client:init", settings)
	eq(held.pickup, true, "pickup") eq(held.hand_over_weapon, true, "hand over")
	local before = calls
	HOST.server("xel:client:init", settings)
	eq(calls, before + 1, "asked again for what it already holds") -- only the one refused is tried again
	settings.gameActions = { "pickup" }
	HOST.server("xel:client:init", settings)
	eq(held.hand_over_weapon, nil, "given back") eq(held.pickup, true, "pickup kept")
	settings.gameActions = {}
	HOST.server("xel:client:init", settings)
	eq(next(held), nil, "everything given back")
	-- Build 196: no `interaction` at all, and nothing breaks.
	interaction = nil
	settings.gameActions = { "pickup" }
	HOST.server("xel:client:init", settings)
	HOST.server("xel:client:init", INIT)
end)

case("one action of a preset given back to a script, for as long as one needs it", function()
	local held = {}
	interaction = {
		list = function() return { pickup = { "35bf351f", "cbea2bf0" }, rob = { "aaaaaaaa" } } end,
		block = function(name, on, opts) assert(opts.claim == "xel") held[name] = on return true end,
	}
	local free = HOST.provided.freeAction
	local settings = table.clone(INIT)
	settings.gameActions = { "pickup" }
	HOST.server("xel:client:init", settings)
	eq(held.pickup, true)
	eq(free("a", "cbea2bf0", true), true) eq(held.cbea2bf0, false, "given back")
	free("b", "cbea2bf0", true)
	free("a", "cbea2bf0", false)
	eq(held.cbea2bf0, false, "another still needs it")
	emit("resource_stopped", "b")
	eq(held.cbea2bf0, true, "off again: the last one stopped")
	free("a", "aaaaaaaa", true)
	eq(held.aaaaaaaa, nil, "not one the server switched off")
	free("a", "aaaaaaaa", false)
	eq(free("a", "pickup", true), false, "one action, never a whole preset") eq(free(nil, "cbea2bf0", true), false)
	-- A bat somebody threw lies near: the one that picks a weapon up, until the server says it is over.
	HOST.server("xel:body:pickup", true) eq(held["35bf351f"], false, "the game's own pickup, for the bat")
	HOST.server("xel:body:pickup", false) eq(held["35bf351f"], true, "off again")
	HOST.server("xel:client:init", INIT)
	interaction = nil
end)

case("a bat thrown: its place is told once it lies still, and the game's own one is hidden on the server's word", function()
	local model, x, hid = "1b2f3b04d7780028", 5, nil
	local was = ped
	ped = setmetatable({ weapon_model = function() return model end, weapon = function() return "29e48687" end }, { __index = was })
	objects = {
		nearest = function(list, radius) eq(list[1], "1b2f3b04d7780028") return x, 2, 3 end,
		hide = function(list) hid = list return true end,
	}
	HOST.wait(0.6)
	model = nil
	local n = HOST.count("xel:body:lies")
	HOST.server("xel:body:slipped", 7, "29e48687")
	HOST.wait(0.6) x = 9 HOST.wait(0.5)
	eq(HOST.count("xel:body:lies"), n, "still in the air")
	HOST.wait(0.6)
	eq(HOST.count("xel:body:lies"), n, "it may roll on yet")
	x = 9.02 HOST.wait(0.5) x = 9.05 HOST.wait(1)
	eq(HOST.count("xel:body:lies"), n, "slowly, but it rolls")
	x = 9 HOST.wait(2.1)
	eq(HOST.count("xel:body:lies"), n + 1)
	local e = HOST.last("xel:body:lies")
	eq(e and e[1], 7) eq(e and e[2], 9) eq(hid, nil, "not before the server's word")
	HOST.server("xel:body:hidden", 7)
	eq(hid and hid[1].x, 9) eq(hid and hid[1].model, "1b2f3b04d7780028")
	HOST.server("xel:body:hidden", 8) eq(#hid, 1, "one nobody told of")
	HOST.wait(3) eq(HOST.count("xel:body:lies"), n + 1, "told once")
	-- Thrown again: the first one, out of sight, is still what their game finds until they come nearer to the new one.
	HOST.server("xel:body:slipped", 9, "29e48687")
	HOST.wait(5) eq(HOST.count("xel:body:lies"), n + 1, "not the one thrown before")
	x = 20 HOST.wait(2.6) eq(HOST.count("xel:body:lies"), n + 2) eq(HOST.last("xel:body:lies")[2], 20)
	HOST.server("xel:body:hidden", 9) eq(#hid, 2) HOST.wait(1)
	-- Right on one thrown before: never found, so the server is told that, once.
	HOST.server("xel:body:slipped", 10, "29e48687")
	HOST.wait(29) eq(HOST.count("xel:body:lies"), n + 2)
	HOST.wait(5) eq(HOST.count("xel:body:lies"), n + 3) eq(HOST.last("xel:body:lies")[1], 10) eq(HOST.last("xel:body:lies")[2], nil)
	objects = nil
	ped = was
end)

case("a bat thrown, where the platform has the two calls under `prop`", function()
	local model, hid = "1b2f3b04d7780028", {}
	local was, had = ped, prop
	ped = setmetatable({ weapon_model = function() return model end, weapon = function() return "29e48687" end }, { __index = was })
	prop = {
		nearest = function(m, radius) eq(m, "1b2f3b04d7780028") return { model = m, x = 500, y = 2, z = 3 } end,
		hide = function(id, spec) hid[id] = spec return true end,
	}
	HOST.wait(0.6)
	model = nil
	HOST.server("xel:body:slipped", 21, "29e48687")
	HOST.wait(3)
	local e = HOST.last("xel:body:lies")
	eq(e[1], 21) eq(e[2], 500) eq(next(hid), nil, "not before the server's word")
	HOST.server("xel:body:hidden", 21)
	local found
	for _, o in hid do found = found or o.x == 500 and o end
	eq(found and found.radius, 0.3) eq(found.model, "1b2f3b04d7780028")
	ped, prop = was, had
end)

case("the game's buttons the server hides: asked of the platform where it can, nothing elsewhere", function()
	local asked
	interaction = { hide_prompts = function(list) asked = list return true end }
	local settings = table.clone(INIT)
	settings.hidePrompts = { "5e35092a", "e87f1d88" }
	HOST.server("xel:client:init", settings)
	eq(table.concat(asked, " "), "5e35092a e87f1d88", "the list")
	settings.hidePrompts = {}
	HOST.server("xel:client:init", settings)
	eq(#asked, 0, "none any more")
	-- A build that refuses a list with kinds of hints: the buttons and the places are still asked.
	interaction = { hide_prompts = function(list)
		for _, one in list do assert(type(one) ~= "string" or #one == 8, "each is a label") end
		asked = list return true
	end }
	settings.hidePrompts = { "06389a90", "type:e7298c29", { x = 1, y = 2, z = 3, r = 4 } }
	HOST.server("xel:client:init", settings)
	eq(#asked, 2, "without the hints") eq(asked[1], "06389a90") eq(asked[2].r, 4)
	interaction = {}
	HOST.server("xel:client:init", settings) -- an older build
	interaction = nil
	HOST.server("xel:client:init", INIT)
end)

case("/dv with a radius: the game's own cars go too, and the server hears how many", function()
	HOST.server("xel:body:clearStreet", { x = 1, y = 2, z = 3 }, 300, "q1")
	HOST.wait(1.5)
	eq(HOST.last("xel:street:cleared")[1], "q1") eq(HOST.last("xel:street:cleared")[2], 40)
	local n = HOST.count("xel:street:cleared")
	HOST.server("xel:body:clearStreet", { x = 1, y = 2, z = 3 }, 10)
	HOST.wait(1)
	eq(HOST.count("xel:street:cleared"), n, "only who asked answers")
end)

local function cuffed(v)
	local metadata = table.clone(XEL.player.metadata) metadata.cuffed = v
	HOST.server("xel:client:update", "metadata", metadata)
end
local function held(): boolean
	return HOST.blocked.INPUT_MOVE_UD == true and HOST.blocked.INPUT_MOVE_LR == true and HOST.blocked.INPUT_MOVE_UP_ONLY == true
		and HOST.blocked.jump == true and HOST.blocked.enter == true and HOST.blocked.attack == true and HOST.blocked.aim == true
end

case("handcuffs: held still as by /freeze, no fighting; on the ground too", function()
	cuffed(true)
	assert(held(), "cuffed and free to move")
	HOST.server("xel:client:death", { visible = true, seconds = 5 })
	HOST.server("xel:body:lift")
	HOST.wait(3)
	assert(held(), "down")
	HOST.server("xel:client:death", { visible = false })
	assert(held(), "up again, still cuffed")
	cuffed(nil)
	eq(next(HOST.blocked), nil)
	cuffed("rope")
	assert(held(), "tied up: the same")
	cuffed(false)
	eq(next(HOST.blocked), nil)
end)

case("handcuffs in a vehicle: the hold takes nobody out of a seat, nor moves them", function()
	local left, moved = 0, false
	local was_seat, was_to = seat, teleport.to
	seat = { put = function() return true end, leave = function() left += 1 return true end }
	teleport.to = function() moved = true end
	HOST.car = { model = "3d45e1e69ec09232" }
	cuffed(true)
	HOST.wait(5)
	assert(held(), "cuffed in a car and free")
	eq(left, 0, "taken out of the seat") eq(moved, false, "moved")
	cuffed(false)
	HOST.car, seat, teleport.to = nil, was_seat, was_to
end)

case("handcuffs and /freeze: neither lets go of the other", function()
	cuffed(true)
	HOST.server("xel:body:freeze", true)
	HOST.server("xel:body:freeze", false)
	assert(held(), "unfrozen, and the handcuffs no longer hold")
	HOST.server("xel:body:freeze", true)
	cuffed(false)
	assert(HOST.blocked.INPUT_MOVE_UD and HOST.blocked.attack, "uncuffed, and no longer frozen")
	HOST.server("xel:body:freeze", false)
	eq(next(HOST.blocked), nil)
end)


case("menus: one at a time, the newest wins, no blink between two", function()
	HOST.server("xel:ui:menu", "a", { title = "One", hold = true, items = { { label = "x" } } })
	eq(HOST.focus, true)
	HOST.server("xel:ui:menu", "b", { title = "Two", hold = true, items = { { label = "y" } } })
	eq(HOST.last("xel:ui:result")[1], "a") eq(HOST.last("xel:ui:result")[2], false)
	HOST.route("menuSelect", { id = "b", index = 1 })
	eq(HOST.last("xel:ui:result")[1], "b") eq(HOST.last("xel:ui:result")[2], 1)
	local n = HOST.count("xel:ui:result")
	HOST.route("menuSelect", { id = "b", index = 1 })
	HOST.route("menuSelect", { id = "zzz", index = 1 })
	eq(HOST.count("xel:ui:result"), n, "answered twice")
	HOST.wait(0.1)
	eq(HOST.focus, true, "focus kept for the next question")
	HOST.server("xel:ui:dialog", "c", { title = "Amount", fields = { { name = "n", type = "number" } } })
	HOST.wait(1)
	eq(HOST.focus, true)
	eq(HOST.shown("dialog").id, "c")
	HOST.route("dialogSubmit", { id = "c", values = { n = 5 } })
	eq(HOST.last("xel:ui:result")[2].n, 5)
	HOST.wait(0.5)
	eq(HOST.focus, false, "focus given back")
	HOST.server("xel:ui:menu", "d", { title = "Late", hold = true, items = { { label = "x" } } })
	HOST.server("xel:ui:close", "d")
	eq(HOST.focus, false, "closed by the server")
end)

case("other resources can ask whether a menu or a page of XEL is on the screen (menuOpen)", function()
	local open = HOST.provided.menuOpen
	eq(open(), false, "nothing open")
	HOST.server("xel:ui:menu", "m1", { title = "Free", items = { { label = "x" } } })
	eq(open(), true, "a menu that leaves the player free")
	HOST.route("menuClose", { id = "m1" })
	HOST.wait(0.5)
	eq(open(), false, "closed")
	HOST.server("xel:ui:dialog", "m2", { title = "Amount", fields = { { name = "n", type = "number" } } })
	eq(open(), true, "a form")
	HOST.server("xel:ui:close", "m2")
	eq(open(), false, "closed by the server")
end)

local FREE = { title = "Standing", back = true, items = { { label = "One" }, { label = "Two" } } }
local function handed(): string
	for i = #HOST.page, 1, -1 do
		local m = HOST.page[i]
		if m.action == "typed" and m.free == true and #m.keys > 0 then return table.concat(m.keys, " ") end
	end
	return ""
end

case("a menu leaves the player free: no focus, no mouse, only its own keys", function()
	HOST.server("xel:ui:menu", "w1", FREE)
	eq(HOST.focus, false, "the page took the keyboard") eq(HOST.captured, false, "the player is held")
	eq(HOST.typing, false, "the chat and other keys are held")
	eq(HOST.shown("menu").free, true) eq(HOST.shown("menu").back, true)
	for _, button in { "up", "down", "left", "right", "a", "b" } do eq(HOST.hidden[button], true, button .. " reaches the game") end
	assert(HOST.blocked.INPUT_FRONTEND_PAUSE and HOST.blocked.INPUT_FRONTEND_PAUSE_ALTERNATE, "Escape opens the game's menu")
	assert(HOST.blocked.INPUT_PHONE and HOST.blocked.INPUT_DUCK, "up is the phone, B crouches")
	eq(HOST.blocked.INPUT_MOVE_UD, nil, "can't walk") eq(HOST.hidden.x, nil)
	-- Keys that stand for the same button still work: running, reloading.
	HOST.held_keys = { shift = true } HOST.frame()
	eq(HOST.hidden.a, nil, "can't run") eq(HOST.hidden.b, true)
	HOST.held_keys = nil HOST.frame()
	eq(HOST.hidden.a, true)
	HOST.press("down") eq(handed(), "down")
	HOST.press("enter") eq(handed(), "accept")
	HOST.press("backspace") eq(handed(), "back")
	HOST.press("escape") eq(handed(), "close")
	local n = #HOST.page
	HOST.press("w") HOST.press("t")
	eq(#HOST.page, n, "keys that aren't the menu's")
	HOST.press("up")
	HOST.pad = "b" HOST.frame() HOST.pad = nil
	eq(handed(), "back", "B") eq(HOST.page[#HOST.page].pad, true)
	-- An arrow held down goes on by itself.
	n = #HOST.page
	HOST.held_keys = { down = true }
	HOST.press("down") HOST.wait(0.3)
	eq(#HOST.page, n + 1, "too soon")
	HOST.wait(0.5)
	assert(#HOST.page > n + 3, "doesn't go on")
	HOST.held_keys = nil
	-- What is asked over it takes the keys, and gives back what the menu had.
	HOST.server("xel:ui:dialog", "w2", { title = "Amount", fields = {} })
	eq(HOST.last("xel:ui:result")[1], "w1") eq(HOST.focus, true) eq(HOST.captured, true)
	HOST.wait(0.5)
	eq(next(HOST.hidden), nil)
	assert(HOST.blocked.INPUT_DUCK and HOST.blocked.INPUT_PHONE, "B says no, and they crouch")
	HOST.server("xel:ui:close", "w2") eq(HOST.blocked.INPUT_DUCK, true, "B is still down") HOST.wait(0.5) eq(HOST.blocked.INPUT_DUCK, nil)
	HOST.server("xel:ui:menu", "w3", FREE)
	eq(HOST.focus, false) eq(HOST.captured, false) eq(HOST.hidden.a, true)
	-- The key that closes it is the game's again only once it is up.
	HOST.held_keys = { enter = true, escape = true }
	HOST.route("menuClose", { id = "w3" })
	eq(HOST.last("xel:ui:result")[1], "w3") eq(HOST.last("xel:ui:result")[2], false)
	HOST.wait(1)
	eq(HOST.hidden.a, true, "Enter reaches the game") assert(HOST.blocked.INPUT_FRONTEND_PAUSE, "Escape reaches the game")
	eq(HOST.hidden.up, nil, "the phone's button kept")
	HOST.held_keys = nil HOST.frame()
	eq(next(HOST.hidden), nil) eq(HOST.blocked.INPUT_FRONTEND_PAUSE, nil) eq(HOST.blocked.INPUT_PHONE, nil) eq(HOST.blocked.INPUT_DUCK, nil)
end)

case("Escape closes what is open and never opens the game's menu, whoever opened it, and is given back every time", function()
	local function kept() return HOST.blocked.INPUT_FRONTEND_PAUSE == true and HOST.blocked.INPUT_FRONTEND_PAUSE_ALTERNATE == true end
	local function free(how) HOST.wait(0.6) eq(HOST.blocked.INPUT_FRONTEND_PAUSE, nil, how) eq(HOST.blocked.INPUT_FRONTEND_PAUSE_ALTERNATE, nil, how) end
	HOST.press("w") free("nothing open")
	-- Another resource's page or its own keys: the platform says so, and the script does nothing for it.
	HOST.busy = true HOST.frame() assert(kept(), "a page of another resource")
	HOST.busy = false HOST.frame() assert(kept(), "the key that closed it is still going up")
	free("its page went, closed or crashed")
	-- Held down: not until it is up, however long, and not for ever should the key be stuck.
	HOST.busy = true HOST.frame()
	HOST.held_keys = { escape = true } HOST.busy = false HOST.wait(5) assert(kept(), "held for five seconds")
	HOST.held_keys = nil HOST.frame() eq(HOST.blocked.INPUT_FRONTEND_PAUSE, nil, "up")
	HOST.busy = true HOST.frame() HOST.held_keys = { escape = true } HOST.busy = false HOST.wait(11) free("a stuck key") HOST.held_keys = nil
	-- One that leaves the player their keys says so, again and again; forgotten once it stops saying it.
	local keep = HOST.provided.keepEscape
	eq(keep("my_page", true), true) HOST.frame() assert(kept(), "said so")
	keep("my_page", false) free("took it back")
	keep("my_page", true) HOST.wait(2) assert(kept()) HOST.wait(1.2) free("its resource stopped")
	eq(keep(5, true), false) eq(keep("", true), false) eq(keep(string.rep("x", 65), true), false) free("a bad name")
	-- The game's menu is up all the same: its keys are its own.
	HOST.busy = true HOST.frame() HOST.map_open = true HOST.frame() eq(HOST.blocked.INPUT_FRONTEND_PAUSE, nil, "can't be left")
	HOST.map_open, HOST.busy = false, false free("after the game's menu")
	-- A controller's Menu button is the same action, and closes nothing here.
	HOST.pad = "a" HOST.frame() HOST.pad = nil HOST.busy = true HOST.frame() eq(HOST.blocked.INPUT_FRONTEND_PAUSE, nil, "Menu on a controller")
	HOST.busy = false HOST.press("w")
	-- Every way a menu of ours goes.
	HOST.server("xel:ui:menu", "e1", { title = "Held", hold = true, items = { { label = "x" } } }) HOST.frame() assert(kept())
	HOST.route("menuClose", { id = "e1" }) free("closed")
	HOST.server("xel:ui:dialog", "e2", { title = "Amount", fields = {} }) HOST.frame() assert(kept())
	HOST.server("xel:ui:close", "e2") free("closed by the server")
	-- The page itself fails with a form open: no key reaches it, so the game's menu is there; then it comes back, and the form with it.
	HOST.server("xel:ui:dialog", "e3", { title = "Amount", fields = {} }) HOST.frame() assert(kept())
	HOST.persistent = nil
	emit("nui_unloaded") free("nobody hears Escape, and it is kept")
	eq(HOST.focus, false) HOST.wait(1) eq(HOST.persistent, true, "not loaded again")
	HOST.route("ready", {}) HOST.frame() eq(HOST.focus, true, "the form is lost") assert(kept())
	HOST.server("xel:ui:close", "e3") free("closed after that")
end)

case("a step back: the script is told, and the menu stays up until the one before comes", function()
	HOST.server("xel:ui:menu", "b1", FREE)
	HOST.route("menuBack", { id = "b1" })
	eq(HOST.last("xel:ui:result")[1], "b1") eq(HOST.last("xel:ui:result")[2], "back")
	HOST.wait(0.1)
	eq(HOST.shown("menu").open, true, "blinks")
	HOST.server("xel:ui:menu", "b2", { title = "First", items = { { label = "x" } } })
	HOST.wait(0.5)
	eq(HOST.shown("menu").id, "b2") eq(HOST.hidden.a, true)
	HOST.route("menuBack", { id = "b2" })
	HOST.wait(0.5)
	eq(HOST.shown("menu").open, false) HOST.wait(0.5) eq(next(HOST.hidden), nil)
end)

case("a menu closes far from its place, and when the game's map opens", function()
	HOST.pos = { x = 100, y = 50, z = 10 }
	HOST.server("xel:ui:menu", "n1", { title = "Shop", near = { x = 100, y = 50, z = 10 }, reach = 5, items = { { label = "x" } } })
	HOST.pos = { x = 104, y = 50, z = 10 } HOST.wait(0.5)
	eq(HOST.shown("menu").open, true, "closed too close")
	HOST.pos = { x = 106, y = 50, z = 10 } HOST.wait(0.5)
	eq(HOST.shown("menu").open, false) eq(HOST.last("xel:ui:result")[1], "n1") eq(HOST.last("xel:ui:result")[2], false)
	HOST.server("xel:ui:menu", "n2", FREE)
	HOST.map_open = true HOST.wait(0.5) HOST.map_open = false
	eq(HOST.shown("menu").open, false) eq(HOST.last("xel:ui:result")[1], "n2")
	HOST.wait(1)
end)

case("where the platform can't keep keys from the game, a menu holds the player", function()
	local hide = input.hide_pad
	input.hide_pad = nil
	HOST.server("xel:ui:menu", "o1", FREE)
	eq(HOST.focus, true) eq(HOST.captured, true) eq(HOST.shown("menu").free, false)
	HOST.route("menuClose", { id = "o1" })
	eq(HOST.focus, false)
	input.hide_pad = hide
	HOST.wait(0.5)
end)

case("progress bars end by themselves, without taking the mouse", function()
	HOST.server("xel:ui:progress", "p", { label = "Searching", ms = 2000 })
	eq(HOST.focus, false)
	HOST.wait(1)
	assert(HOST.last("xel:ui:result")[1] ~= "p", "too early")
	HOST.wait(1.2)
	eq(HOST.last("xel:ui:result")[1], "p") eq(HOST.last("xel:ui:result")[2], true)
end)

case("a progress bar right after a choice: the menu goes and the mouse is given back", function()
	HOST.server("xel:ui:menu", "fill", { title = "Pump", items = { { label = "Fill up" } } })
	HOST.route("menuSelect", { id = "fill", index = 1 })
	HOST.server("xel:ui:progress", "filling", { label = "Filling", ms = 1000 })
	HOST.wait(0.5)
	eq(HOST.focus, false, "the mouse stayed with the page")
	HOST.wait(1)
	eq(HOST.last("xel:ui:result")[1], "filling")
end)

case("a progress bar is stopped with a key, if it may be", function()
	HOST.server("xel:ui:progress", "q", { label = "Searching", ms = 3000, cancel = true })
	HOST.wait(0.5)
	HOST.press("x")
	eq(HOST.last("xel:ui:result")[1], "q") eq(HOST.last("xel:ui:result")[2], false)
	HOST.server("xel:ui:progress", "r", { label = "Cuffing", ms = 1000, cancel = false })
	HOST.wait(0.3)
	HOST.press("x")
	eq(HOST.last("xel:ui:result")[1], "q", "stopped one that can't be")
	HOST.wait(1)
	eq(HOST.last("xel:ui:result")[1], "r") eq(HOST.last("xel:ui:result")[2], true)
end)

case("the HUD follows the player's own safe zone", function()
	HOST.server("xel:client:update", "metadata", { hunger = 80.2, thirst = 50, hudZone = 0.4 })
	eq(HOST.shown("init").safeZone, 0.4)
end)

case("inventory: key, messages, close", function()
	HOST.pad = "rb+down" HOST.frame() HOST.pad = nil
	eq(HOST.count("xel:inv:open"), 1, "with the controller")
	HOST.server("xel:client:inventory", { open = true, player = { items = {} }, nearby = {} })
	eq(HOST.focus, true)
	HOST.press("f2")
	eq(HOST.count("xel:inv:open"), 1, "asked again while open")
	HOST.route("inventoryMove", { from = "player", fromSlot = 1, to = "player", toSlot = 2, count = 3 })
	local a = HOST.last("xel:inv:move")
	eq(a[1], "player") eq(a[2], 1) eq(a[4], 2) eq(a[5], 3)
	HOST.route("inventoryClose", {})
	eq(HOST.focus, false) eq(HOST.count("xel:inv:close"), 1)
end)

case("an item with a bar, used from the inventory: the inventory goes, once", function()
	local closed = HOST.count("xel:inv:close")
	HOST.server("xel:client:inventory", { open = true, player = { items = {} }, nearby = {} })
	eq(HOST.focus, true)
	HOST.server("xel:ui:progress", "kit", { label = "Repairing", ms = 1000 })
	eq(HOST.focus, false, "the mouse") eq(HOST.count("xel:inv:close"), closed + 1)
	HOST.wait(1.2)
	eq(HOST.last("xel:ui:result")[1], "kit") eq(HOST.last("xel:ui:result")[2], true)
	HOST.server("xel:ui:progress", "bare", { label = "Repairing", ms = 500 })
	HOST.wait(1)
	eq(HOST.count("xel:inv:close"), closed + 1, "nothing was open")
end)

case("focus waits for the platform's console to close", function()
	HOST.busy = true
	HOST.server("xel:ui:menu", "e", { title = "x", hold = true, items = { { label = "x" } } })
	eq(HOST.focus, false)
	HOST.busy = false
	HOST.wait(1)
	eq(HOST.focus, true)
	HOST.route("menuClose", { id = "e" })
	HOST.wait(0.5)
end)

case("going down: everything closes, the key works only when the time is up", function()
	HOST.server("xel:ui:menu", "f", { title = "x", items = { { label = "x" } } })
	HOST.server("xel:client:death", { visible = true, seconds = 5, fee = 500, canRespawn = true })
	eq(HOST.focus, false) eq(HOST.last("xel:ui:result")[1], "f")
	HOST.press("e") HOST.press("f2")
	eq(HOST.count("xel:respawn"), 0)
	eq(HOST.count("xel:inv:open"), 1, "pockets while down")
	HOST.wait(5.2)
	HOST.press("e")
	eq(HOST.count("xel:respawn"), 1)
	HOST.server("xel:body:revive", { x = 1, y = 2, z = 3 })
	eq(HOST.revived, 1)
	HOST.server("xel:client:death", { visible = false })
	eq(HOST.shown("death").visible, false)
end)

case("on the ground: lifted before the game does it, held there, and up when the server says so", function()
	HOST.server("xel:client:anims", { down = { dict = "lying@{sex}_a", clip = "base" }, eat = { dict = "eat", clip = "bite", ms = 3500 } })
	HOST.server("xel:body:anim", "eat")
	eq(HOST.anim.clip, "bite") eq(HOST.anim.how.cancel_on_move, true)
	HOST.revived = nil
	HOST.server("xel:client:death", { visible = true, seconds = 30, fee = 0, canRespawn = true })
	HOST.server("xel:body:lift")
	HOST.wait(0.5)
	eq(HOST.revived, nil, "too early")
	HOST.wait(2)
	eq(HOST.revived, true, "lifted")
	eq(HOST.anim.dict, "lying@male_a") eq(HOST.captured, true, "can walk away")
	HOST.busy = true HOST.wait(0.5) eq(HOST.blocked.INPUT_FRONTEND_PAUSE, nil, "no pause menu for minutes, with nothing to close") HOST.busy = false
	HOST.server("xel:body:anim", "eat")
	eq(HOST.anim.clip, "base", "eats while down")
	-- A form that closes meanwhile doesn't give the keys back.
	HOST.server("xel:ui:dialog", "q", { title = "x", fields = {} })
	HOST.route("dialogClose", { id = "q" })
	HOST.wait(0.5)
	eq(HOST.captured, true, "free after a form")
	-- Something ended the pose: it comes back.
	HOST.anim = nil
	HOST.wait(2.5)
	eq(HOST.anim and HOST.anim.clip, "base")
	HOST.server("xel:client:death", { visible = false })
	HOST.server("xel:body:revive")
	eq(HOST.captured, false, "held after getting up") eq(HOST.anim, nil)
end)
case("a gesture leaves somebody the game has seated where they are", function()
	local was_world, was_anim, plays, height = world, anim, 0, 0.53
	local z = player(me().id).pos.z
	world = setmetatable({ ground = function() return z - height end }, { __index = was_world })
	anim = setmetatable({ play = function() plays += 1 return true end }, { __index = was_anim })
	HOST.server("xel:client:anims", { eat = { dict = "d", clip = "c", ms = 100 } })
	HOST.server("xel:body:anim", "eat") eq(plays, 0, "seated")
	height = 1
	HOST.server("xel:body:anim", "eat") eq(plays, 1, "standing, or crouched")
	world.ground = function() return nil end
	HOST.server("xel:body:anim", "eat") eq(plays, 2, "no ground known")
	world, anim = was_world, was_anim
end)

case("frozen by the staff: no walking or fighting, the chat and voice untouched; then free again", function()
	HOST.server("xel:body:freeze", true)
	assert(HOST.blocked.INPUT_MOVE_UD and HOST.blocked.INPUT_MOVE_LR and HOST.blocked.INPUT_MOVE_UP_ONLY, "can walk")
	assert(HOST.blocked.attack and HOST.blocked.jump, "can fight")
	assert(HOST.captured ~= true, "the keyboard held: no chat, no voice")
	HOST.server("xel:body:freeze", "yes")
	assert(not HOST.blocked.INPUT_MOVE_UD, "frozen by something that isn't true")
	HOST.server("xel:body:freeze", true)
	HOST.server("xel:body:freeze", false)
	assert(not HOST.blocked.INPUT_MOVE_UD and not HOST.blocked.attack, "still frozen")
end)

case("a staff tool chosen in /admin runs as typed; only a command's name gets there", function()
	local n = #HOST.executed
	HOST.server("xel:client:run", "reports")
	eq(HOST.executed[#HOST.executed], "reports")
	for _, bad in { "ban 1", "kick;x", "", string.rep("a", 40), 12, { "reports" } } do
		HOST.server("xel:client:run", bad)
	end
	eq(#HOST.executed, n + 1, "something else run")
end)

-- The vehicle goes at `speed` metres a second for a while, frame by frame.
local function go_at(speed, seconds)
	for _ = 1, math.floor(seconds / 0.05 + 0.5) do
		HOST.pos = { x = HOST.pos.x + speed * 0.05, y = HOST.pos.y, z = HOST.pos.z }
		HOST.wait(0.05)
	end
end
local function with_drive(drive)
	local init = table.clone(INIT)
	init.drive = drive
	return init
end
local function dash(key)
	for i = #HOST.page, 1, -1 do
		local m = HOST.page[i]
		if m.action == "drive" and m[key] ~= nil then return m[key] end
	end
	return nil
end

case("at the wheel: the speed as the player goes, and nothing on foot", function()
	HOST.server("xel:client:init", with_drive({ enabled = true, full = { car = 260 } }))
	go_at(5, 1)
	eq(dash("open"), nil, "on foot")
	HOST.car = { model = "3D45E1E69EC09232", body = 0.5, lights = { headlights = true, indicators = "left" } }
	go_at(20, 1)
	eq(dash("open"), true) eq(dash("kind"), "car") eq(dash("body"), 50)
	eq(dash("headlights"), true) eq(dash("indicators"), "left") eq(dash("locked"), false)
	assert(math.abs(dash("speed") - 72) <= 3, "72 km/h, not " .. dash("speed"))
	eq(dash("rpm"), false, "revs nobody said") eq(dash("gear"), false, "a gear nobody said")
	-- At the same speed nothing is sent.
	go_at(20, 1)
	local before = #HOST.page
	go_at(20, 1)
	assert(#HOST.page - before <= 2, "sent at a steady speed: " .. #HOST.page - before)
	-- Speeding up: ten messages a second at most.
	before = #HOST.page
	for i = 1, 10 do go_at(20 + i * 3, 0.1) end
	assert(#HOST.page - before <= 12, "messages in a second: " .. #HOST.page - before)
	go_at(0, 1)
	eq(dash("speed"), 0)
end)

case("at the wheel, where the platform reads the speed: the game's own number", function()
	local was, own = HOST.car, 0
	HOST.car = { model = "3d45e1e69ec09232" }
	car.speed = function() return own, true end
	HOST.wait(1)
	own = 20 HOST.wait(0.5) eq(dash("speed"), 72)
	own = -5 HOST.wait(0.5) eq(dash("speed"), 18, "backwards")
	own = 0 HOST.wait(0.5) eq(dash("speed"), 0)
	car.speed, HOST.car = nil, was
	HOST.wait(1)
end)

case("at the wheel: being moved is no speed", function()
	HOST.pos = { x = HOST.pos.x + 3000, y = 0, z = 10 }
	local before = #HOST.page
	HOST.wait(1)
	for i = before + 1, #HOST.page do
		assert((HOST.page[i].speed or 0) < 5, "speed after a teleport: " .. tostring(HOST.page[i].speed))
	end
end)

case("at the wheel: what other scripts know, and only what we know of", function()
	HOST.server("xel:client:vehicle", { fuel = 62, odometer = 12.3, money = 5, belt = "no" })
	HOST.wait(0.5)
	eq(dash("fuel"), 62) eq(dash("odometer"), 12.3) eq(dash("money"), nil) eq(dash("belt"), true)
	HOST.provided.vehicleHud({ rpm = 0.5, gear = 3, engine = false })
	HOST.wait(0.5)
	eq(dash("rpm"), 0.5) eq(dash("gear"), 3) eq(dash("engine"), false)
	HOST.provided.vehicleHud({ rpm = false, gear = false, engine = true, fuel = false })
	HOST.wait(0.5)
	eq(dash("rpm"), false) eq(dash("engine"), true) eq(dash("fuel"), false)
end)

case("at the wheel: the game's own gauge, unless a script says the fuel", function()
	local function reads(share, percent)
		HOST.car.fuel = share
		HOST.wait(0.5)
		eq(dash("fuel"), percent, tostring(share))
	end
	reads(0.5, false) -- a script said there is none
	HOST.server("xel:client:vehicle", { fuel = "game" })
	reads(0.415, 42) reads(1, 100) reads(0.0004, 0) reads(0 / 0, false) reads(nil, false)
	HOST.server("xel:client:vehicle", { fuel = 62 })
	reads(0.3, 62)
	HOST.server("xel:client:vehicle", { fuel = "game" })
	reads(0.3, 30)
	HOST.car.fuel = nil
end)

case("another resource draws the inventory: it is shown there, acted on from there, and back here when it stops", function()
	local screen, act, open = HOST.provided.inventoryScreen, HOST.provided.inventoryAct, HOST.provided.menuOpen
	local calls, takes, real = {}, true, call
	call = function(to, name, ...)
		if to == "my_inventory" then
			table.insert(calls, name)
			return if name == "showInventory" then takes else true
		end
		return real(to, name, ...)
	end
	local view = { open = true, player = { label = "Pockets", slots = 5, weight = 0, maxWeight = 10, items = {} }, nearby = {} }
	local function ours() local m = HOST.shown("inventory") return m ~= nil and m.open == true end
	eq(screen(7), false) eq(screen(""), false)
	eq(act("my_inventory", "open"), false, "before it said anything")
	eq(screen("my_inventory"), true) eq(screen("another"), false, "one at a time")
	eq(act("another", "open"), false) eq(act("my_inventory", "move", "player", 1, "player", 2, 1), false, "nothing open")
	HOST.server("xel:client:inventory", view)
	eq(calls[1], "showInventory") eq(open(), true, "counts as a page of XEL") eq(HOST.focus, false, "the focus is its own")
	eq(act("my_inventory", "move", "player", 1, "player", 2, 1), true) eq(HOST.last("xel:inv:move")[4], 2)
	eq(act("my_inventory", "open"), false, "open already") eq(act("my_inventory", "open:"), false) eq(act("my_inventory", nil), false)
	-- A form needs the player.
	local closed = HOST.count("xel:inv:close")
	HOST.server("xel:ui:dialog", "p1", { title = "Amount", fields = { { name = "n", type = "number" } } })
	eq(calls[#calls], "closeInventory") eq(HOST.count("xel:inv:close"), closed + 1)
	HOST.server("xel:ui:close", "p1") HOST.wait(0.5) eq(open(), false)
	-- It closes by itself.
	screen("my_inventory") HOST.server("xel:client:inventory", view)
	eq(act("my_inventory", "close"), true) eq(open(), false)
	-- Behind the map nothing opens and nothing is used, as with our own key.
	local opened, used = HOST.count("xel:inv:open"), HOST.count("xel:inv:use")
	HOST.map_open = true
	eq(act("my_inventory", "open"), false, "open behind the map") eq(act("my_inventory", "use", 3), false, "use behind the map")
	HOST.map_open = false
	eq(HOST.count("xel:inv:open"), opened) eq(HOST.count("xel:inv:use"), used)
	eq(act("my_inventory", "use", 3), true, "a key of its own") eq(HOST.last("xel:inv:use")[1], 3) eq(HOST.count("xel:inv:close"), closed + 2)
	eq(act("my_inventory", "hand"), true, "the last weapon") eq(HOST.count("xel:inv:hand"), 1)
	-- Our key while it is there: that page may have a use for it, else it closes.
	local keeps, before = true, call
	call = function(to, name, ...) if name == "inventoryKey" then table.insert(calls, name) return keeps end return before(to, name, ...) end
	local function key() HOST.keys.f2 = true HOST.frame() HOST.keys.f2 = nil HOST.wait(0.3) end
	local asks = HOST.count("xel:inv:open")
	screen("my_inventory") HOST.server("xel:client:inventory", view)
	key() eq(calls[#calls], "inventoryKey") eq(open(), true, "it had a use for it")
	keeps = false key() eq(calls[#calls], "closeInventory") eq(open(), false, "closed") eq(HOST.count("xel:inv:open"), asks, "opened again by the same press")
	key() eq(HOST.count("xel:inv:open"), asks + 1, "the next press")
	call = before
	-- What the server had sent before it heard of the closing opens nothing: on that page, nor on ours. The next opening does.
	local shown = #calls view.n = 7
	screen("my_inventory") HOST.server("xel:client:inventory", view) eq(open(), true) act("my_inventory", "use", 3) act("my_inventory", "close")
	HOST.server("xel:client:inventory", view) eq(open(), false, "open again by itself") eq(#calls, shown + 1)
	view.n = 8 HOST.server("xel:client:inventory", view) eq(open(), true, "the next one") act("my_inventory", "close") view.n = nil
	-- The server closes it.
	HOST.server("xel:client:inventory", view) HOST.server("xel:client:inventory", { open = false })
	eq(calls[#calls], "closeInventory") eq(open(), false)
	-- What is in the boot of a vehicle holds them where they stand, whoever closes it.
	local function held() return HOST.blocked.INPUT_MOVE_UD == true and HOST.blocked.jump == true end
	HOST.server("xel:client:inventory", view) eq(held(), false, "held by the pockets")
	view.still = true HOST.server("xel:client:inventory", view) eq(held(), true, "walks away from the boot")
	HOST.server("xel:client:inventory", { open = false }) eq(HOST.blocked.INPUT_MOVE_UD, nil, "the server closed it")
	HOST.server("xel:client:inventory", view) act("my_inventory", "close") eq(HOST.blocked.INPUT_MOVE_UD, nil, "they closed it") eq(HOST.blocked.jump, nil)
	view.still = nil
	-- It can't show it: ours does.
	takes = false HOST.server("xel:client:inventory", view)
	eq(ours(), true, "ours") HOST.server("xel:client:inventory", { open = false })
	-- It stops with the inventory open: closed, and ours the next time.
	takes = true screen("my_inventory") HOST.server("xel:client:inventory", view) eq(open(), true)
	HOST.wait(4) eq(open(), false, "stuck open")
	HOST.server("xel:client:inventory", view) eq(ours(), true, "back to ours")
	HOST.server("xel:client:inventory", { open = false }) HOST.wait(0.5)
	call = real
end)

case("a screen of another resource: the HUD and the prompts go, and come back by themselves", function()
	local clear = HOST.provided.clearScreen
	local function hud() for i = #HOST.page, 1, -1 do local m = HOST.page[i] if m.action == "hud" and m.visible ~= nil then return m.visible end end return nil end
	local function prompt() for i = #HOST.page, 1, -1 do local m = HOST.page[i] if m.action == "prompt" then return m.visible end end return nil end
	HOST.server("xel:client:places", { { id = 91, type = "shop", x = HOST.pos.x, y = HOST.pos.y, z = HOST.pos.z, radius = 3, label = "Shop", prompt = "Shop" } })
	HOST.wait(0.5)
	eq(hud(), true, "hud") eq(prompt(), true, "prompt")
	eq(clear("a", true), true) eq(clear(7, true), false) eq(clear("", true), false)
	HOST.wait(0.5)
	eq(hud(), false, "hud away") eq(prompt(), false, "prompt away")
	-- Its key does nothing either.
	local before = HOST.count("xel:place:use")
	HOST.keys.e = true HOST.wait(0.1) HOST.keys.e = false
	eq(HOST.count("xel:place:use"), before, "used")
	-- Said again, it stays; two resources, and it takes both to let go.
	HOST.wait(2) clear("a", true) clear("b", true) HOST.wait(2) eq(hud(), false, "still away")
	clear("a", false) HOST.wait(0.4) eq(hud(), false, "b has it")
	-- b was stopped: nobody says it any more.
	HOST.wait(2) eq(hud(), true, "hud back") eq(prompt(), true, "prompt back")
	clear("a", true) HOST.wait(0.4) eq(hud(), false) clear("a", false) eq(hud(), true, "at once")
	HOST.server("xel:client:places", {}) HOST.wait(0.5)
end)

case("a sound that goes on: one resource at a time, and it stops by itself", function()
	local sound = HOST.provided.sound
	local function plays() for i = #HOST.page, 1, -1 do local m = HOST.page[i] if m.action == "sound" then return m.name, m.volume end end return nil end
	eq(sound(7, "ring", 1), false) eq(sound("", "ring", 1), false)
	eq(sound("a", "ring", 4), true) eq(plays(), "ring") eq(select(2, plays()), 1, "how loud")
	eq(sound("b", "tone", 0.2), false, "a has it") eq(sound("b", false), false, "b can't stop a's") eq(plays(), "ring")
	-- Said again it stays, and turns into the other at once.
	HOST.wait(2) eq(sound("a", "tone", 0.2), true) eq(plays(), "tone") HOST.wait(2) eq(plays(), "tone", "said again")
	-- a was stopped: nobody says it any more. Then b's turn.
	HOST.wait(2) eq(plays(), nil, "quiet by itself")
	eq(sound("b", "ring", 0.5), true) eq(plays(), "ring") eq(sound("b", false), true) eq(plays(), nil, "at once")
	eq(sound("b", "../x", 1), true) eq(plays(), nil, "only ours")
end)

case("at the wheel: a bicycle has a speed and nothing else; an aircraft its height", function()
	HOST.server("xel:client:vehicle", { fuel = 62 })
	HOST.car = { model = "70d54e4d43616bcb", lights = {} }
	HOST.wait(0.5)
	eq(dash("kind"), "pedal") eq(dash("fuel"), false) eq(dash("body"), false) eq(dash("odometer"), false)
	HOST.car = { model = "719e595bd68e4625", lights = { headlights = true } }
	HOST.pos = { x = HOST.pos.x, y = 0, z = 310 }
	HOST.wait(1)
	eq(dash("kind"), "air") eq(dash("height"), 310) eq(dash("fuel"), 62) eq(dash("headlights"), false)
end)

case("at the wheel: the page comes back with it, passengers by the setting, and out", function()
	HOST.car = { model = "3d45e1e69ec09232" } -- not the driver: no lights to read
	HOST.wait(0.5)
	eq(dash("open"), true, "a passenger")
	emit("nui_unloaded")
	HOST.wait(0.5)
	table.clear(HOST.page)
	HOST.route("ready", {})
	HOST.wait(0.5)
	eq(dash("open"), true, "after the page came back") eq(dash("fuel"), 62)
	HOST.server("xel:client:init", with_drive({ enabled = true, passengers = false }))
	HOST.wait(0.5)
	eq(dash("open"), false, "a passenger, when only the driver may")
	HOST.car.lights = {}
	HOST.wait(0.5)
	eq(dash("open"), true, "the driver")
	HOST.car = nil
	HOST.wait(0.5)
	eq(dash("open"), false, "out of it")
	HOST.server("xel:client:init", with_drive({ enabled = false }))
	HOST.car = { model = "3d45e1e69ec09232", lights = {} }
	HOST.wait(0.5)
	eq(dash("open"), false, "switched off")
	HOST.car = nil
	HOST.wait(0.5)
end)

case("names over the world: the camera's projection", function()
	local function near(a, b, what) if math.abs((a or 99) - b) > 1e-6 then error(`{what or "value"}: {tostring(a)} instead of {b}`, 2) end end
	local P = WorldLabels.project
	local cam = { x = 0, y = 0, z = 0, pitch = 0, heading = 0, fov = 90 }
	local x, y, d = P(cam, { x = 0, y = 10, z = 0 })
	near(x, 0, "ahead, x") near(y, 0, "ahead, y") near(d, 10, "ahead, distance")
	x, y = P(cam, { x = 10, y = 10, z = 0 })
	near(x, 1, "east while facing north: right, at the edge of a 90 degree height") near(y, 0)
	x, y = P(cam, { x = 0, y = 10, z = 5 })
	near(x, 0) near(y, 0.5, "up")
	eq(P(cam, { x = 0, y = -10, z = 0 }), nil, "behind")
	cam.heading = 90 -- west
	x, y, d = P(cam, { x = -10, y = 0, z = 0 })
	near(x, 0, "west ahead") near(d, 10)
	near(P(cam, { x = -10, y = 10, z = 0 }), 1, "north is on the right when facing west")
	cam.heading, cam.pitch = 0, 45
	x, y = P(cam, { x = 0, y = 10, z = 0 })
	near(y, -1, "looking up, what is level is lower")
	cam.pitch, cam.fov = 0, 60
	x = P(cam, { x = 10, y = 10, z = 0 })
	near(x, 1 / math.tan(math.rad(30)), "narrower")
	near(WorldLabels.alpha(10, 20), 1) near(WorldLabels.alpha(17.5, 20), 0.5, "fading") eq(WorldLabels.alpha(21, 20), 0, "too far")
end)

case("names over the world: given by another resource, placed each frame, gone when not said again", function()
	local at = HOST.pos
	eq(HOST.provided.worldLabels("job", { { x = at.x, y = at.y + 10, z = at.z, text = "Rock" } }), false, "no camera on this game: label.set then")
	camera = { get = function() return HOST.camera end }
	HOST.camera = { x = at.x, y = at.y, z = at.z, pitch = 0, heading = 0, fov = 90 }
	eq(HOST.provided.worldLabels("job", { { x = at.x, y = at.y + 10, z = at.z, text = "Rock" }, { x = at.x + 10, y = at.y + 10, z = at.z, text = "Furnace", range = 40 } }), true)
	HOST.wait(0.1)
	local list = HOST.shown("worldLabels").list
	eq(#list, 2) eq(list[1], "Furnace") eq(list[2], "Rock")
	local p = HOST.shown("worldLabelsAt").at
	eq(p[1], 1, "furnace x") eq(p[2], 0) eq(p[3], 1, "furnace seen")
	eq(p[4], 0, "rock x") eq(p[6], 1, "rock seen")
	local n = #HOST.page
	HOST.frame() HOST.frame()
	eq(#HOST.page, n, "nothing moved: nothing sent")
	HOST.camera.heading = 180
	HOST.wait(0.1)
	p = HOST.shown("worldLabelsAt").at
	eq(p[3], 0, "behind") eq(p[6], 0, "behind")
	HOST.camera.heading = 0
	HOST.map_open = true
	HOST.wait(0.1)
	eq(HOST.shown("worldLabelsAt").at[3], 0, "over the map")
	HOST.map_open = false
	HOST.wait(0.1)
	eq(HOST.shown("worldLabelsAt").at[3], 1)
	HOST.wait(3.5)
	eq(#HOST.shown("worldLabels").list, 0, "not said again")
	HOST.provided.worldLabels("job", { { x = at.x, y = at.y + 10, z = at.z, text = "Rock" } })
	HOST.wait(0.1)
	eq(#HOST.shown("worldLabels").list, 1)
	HOST.provided.worldLabels("job", false)
	HOST.wait(0.1)
	eq(#HOST.shown("worldLabels").list, 0, "taken away")
	camera = nil
end)

case("the browser restarts: everything on screen comes back", function()
	HOST.server("xel:ui:menu", "lost", { title = "Lost", items = { { label = "x" } } })
	emit("nui_unloaded")
	HOST.press("escape")
	eq(HOST.last("xel:ui:result")[1], "lost", "stuck with a menu nobody sees")
	HOST.route("ready", {})
	HOST.server("xel:ui:menu", "g", { title = "Still here", items = { { label = "x" } } })
	emit("nui_unloaded")
	table.clear(HOST.page)
	HOST.route("ready", {})
	eq(HOST.page[1].action, "init")
	eq(HOST.shown("hud").cash, 15)
	eq(HOST.shown("menu").id, "g")
	HOST.route("menuClose", { id = "g" })
	HOST.wait(0.5)
end)

case("back to the characters: HUD off, hold let go, nothing left open", function()
	HOST.server("xel:ui:menu", "h", { title = "x", items = { { label = "x" } } })
	HOST.server("xel:client:unload")
	eq(XEL.player, nil) eq(HOST.held, false) eq(HOST.shown("hud").visible, false) eq(HOST.focus, false)
	HOST.wait(4)
	eq(HOST.held, false, "held again")
end)

case("a character saved in handcuffs is held as soon as it is played again, and let go at the list of characters", function()
	local again = PLAYER()
	again.metadata.cuffed = true
	HOST.server("xel:client:load", again, { jobs = {}, gangs = {}, items = {}, groups = {}, config = { currency = "$" } })
	assert(held(), "back in handcuffs, and free to move")
	HOST.server("xel:client:unload")
	eq(next(HOST.blocked), nil, "held at the list of characters")
end)

case("a loading screen of another resource: the mouse is left to it while it says so, and it is told when the game is ready", function()
	local screen = HOST.provided.loadingScreen
	assert(screen, "nothing provided")
	local settings = table.clone(INIT)
	settings.language = "fr"
	settings.theme = { accent = "#ff93b2" }
	HOST.server("xel:client:init", settings)
	HOST.server("xel:ui:dialog", "q", { title = "x", fields = {} })
	HOST.wait(0.8)
	eq(HOST.focus, true, "a form takes the mouse")
	-- The screen takes it; while it says it is up, the core doesn't take it back.
	HOST.focus = false
	local answer = screen(true)
	eq(answer.language, "fr") eq(answer.accent, "#ff93b2") eq(type(answer.joined), "boolean", "joined")
	HOST.wait(1.5)
	eq(HOST.focus, false, "taken back from the screen")
	screen(true)
	HOST.wait(1.5)
	eq(HOST.focus, false, "taken back from the screen, said again")
	-- Gone: back at once. A screen that stops saying so: back within a few seconds.
	screen(false)
	eq(HOST.focus, true, "not taken back when the screen went")
	-- The platform still says "busy" for the frame in which the screen let go: the very next one takes them, not the next look
	-- 0.7 seconds later.
	HOST.focus = false
	screen(true)
	HOST.busy = true
	screen(false)
	eq(HOST.focus, false, "taken while the platform says something else has the keys")
	HOST.busy = false
	HOST.frame()
	eq(HOST.focus, true, "not taken on the next frame")
	eq(HOST.typing, true, "the keys are not read on this side")
	HOST.focus = false
	screen(true)
	HOST.wait(4)
	eq(HOST.focus, true, "held for a screen that went quiet")
	screen(nil)
	eq(HOST.focus, true, "a question alone changed something")
	HOST.route("dialogClose", { id = "q" })
	HOST.server("xel:client:init", INIT)
	-- The game was seen ready once: from then on, it is.
	HOST.server("xel:client:death", { visible = false })
	eq(screen(nil).joined, true, "after the world was shown")
end)

case("the browser has the keyboard and the page not: the focus is let go of and taken again, and Enter alone still comes", function()
	HOST.server("xel:ui:dialog", "k", { title = "x", fields = {} })
	HOST.wait(1)
	eq(HOST.focus, true, "a form takes the keys")
	HOST.route("unfocused", { pressed = true })
	eq(HOST.focus, false, "not let go of")
	eq(HOST.typing, true, "the keys go to the game meanwhile")
	HOST.wait(0.05) HOST.frame()
	eq(HOST.focus, false, "taken again before the browser saw it go")
	HOST.wait(0.1) HOST.frame()
	eq(HOST.focus, true, "not taken again")
	-- Not over and over.
	HOST.route("unfocused", { pressed = true })
	eq(HOST.focus, true, "twice within a second")
	-- Closed in between: not taken again.
	HOST.wait(1.5)
	HOST.route("unfocused", { pressed = true })
	HOST.route("dialogClose", { id = "k" })
	HOST.wait(1) HOST.frame()
	eq(HOST.focus, false, "taken for a form that is gone")
	-- Enter as a key alone is handed over once, and once too when it comes as text as well.
	HOST.server("xel:ui:dialog", "k2", { title = "x", fields = {} })
	HOST.wait(1)
	local function enters(before, after)
		local from = #HOST.page
		HOST.typed = before HOST.press("enter") HOST.typed = after HOST.frame()
		HOST.wait(0.2) HOST.frame() HOST.wait(0.2) HOST.frame()
		local n = 0
		for i = from + 1, #HOST.page do
			local m = HOST.page[i]
			if m.action == "typed" then n += select(2, string.gsub(m.text, "\r", "")) end
		end
		return n
	end
	eq(enters("", ""), 1, "the key alone")
	eq(enters("\r", ""), 1, "with its text")
	HOST.wait(0.3)
	eq(enters("", "\r"), 1, "its text a frame later")
	HOST.route("dialogClose", { id = "k2" })
	HOST.wait(0.5)
end)

case("a loading screen asks for quiet: the camera high above its place meanwhile, back down before it goes", function()
	local screen, cam = HOST.provided.loadingScreen, { held = false, sets = 0, clears = 0 }
	camera = {
		set = function(at, look, fov, ms) cam.at, cam.look, cam.fov, cam.ms, cam.held = at, look, fov, ms, true cam.sets += 1 return true end,
		clear = function() cam.held, cam.at = false, nil cam.clears += 1 return true end,
		held = function() return cam.held end,
		get = function() return cam.at end,
	}
	local z = HOST.pos.z
	screen(true)
	HOST.wait(1)
	eq(cam.sets, 0, "moved for a screen that asked nothing")
	-- Nothing placed yet: above the player.
	screen(true, 300)
	eq(cam.at.x, HOST.pos.x) eq(cam.at.z, z + 300, "height") eq(cam.look.z, z + 300, "looks level")
	screen(true, 300)
	eq(cam.sets, 1, "set again for nothing")
	cam.held = false -- the game took the view back
	screen(true, 300)
	eq(cam.sets, 2, "not set again")
	-- The list's scene comes: its camera, as high; and down where it belongs for the picture.
	local scene = { at = { x = HOST.pos.x, y = HOST.pos.y, z = z }, heading = 0, camera = { distance = 3, side = 0, height = 1, fov = 40 } }
	HOST.server("xel:client:characters", { open = true, max = 3, list = {}, models = {}, scene = scene })
	for _ = 1, 12 do screen(true, 300) HOST.wait(1) end
	eq(cam.fov, 40, "not the scene's camera") eq(cam.at.z, z + 301, "the scene's camera not raised")
	screen(true, 0)
	eq(cam.fov, 40) eq(cam.at.z, z + 1, "still up when the picture shows")
	local sets = cam.sets
	screen(false)
	HOST.wait(2)
	eq(cam.sets, sets, "moved after the screen went") eq(cam.held, true, "the scene lost its camera")
	-- A screen that goes quiet itself, or asks for rubbish.
	screen(true, 300)
	eq(cam.at.z, z + 301)
	HOST.wait(4)
	eq(cam.at.z, z + 1, "left up there by a screen that died")
	for _, bad in { "high", 0 / 0, {}, -50 } do
		screen(true, bad)
		eq(cam.at.z, z + 1, "raised by rubbish")
	end
	screen(true, 1e9)
	eq(cam.at.z, z + 1001, "no limit")
	-- Going in one shot: from above, looking down at them, then down to the scene's camera; the
	-- list only once it is there.
	local function list_hidden() local l = HOST.shown("loading") return l ~= nil and l.on == true and l.clear == true end
	screen(true, 0, 5000)
	eq(cam.at.z, z + 111, "where the shot starts") eq(cam.look.z, z + 0.3, "not looking down at them") eq(cam.ms, nil, "the start is a cut")
	eq(list_hidden(), true, "the list over the shot")
	HOST.wait(0.3)
	eq(cam.at.z, z + 1, "not on its way down") eq(cam.fov, 40) eq(cam.ms, 4900, "how long")
	local shots = cam.sets
	for _ = 1, 4 do screen(true, 0, 5000) HOST.wait(1) end
	eq(cam.sets, shots, "the shot started over") eq(list_hidden(), true, "the list before the camera is there")
	HOST.wait(1.2)
	eq(list_hidden(), false, "no list once there")
	screen(false)
	-- Again, cut short: there at once, and what is left of the first shot changes nothing.
	screen(true, 300) screen(true, 0, 5000)
	HOST.wait(1)
	screen(false)
	eq(list_hidden(), false, "still hidden after it was cut short") eq(cam.at.z, z + 1) eq(cam.ms, 400, "a jump")
	shots = cam.sets
	HOST.wait(6)
	eq(cam.sets, shots, "moved by the shot cut short")
	for _, bad in { "slow", 0 / 0, -1, {} } do screen(true, 0, bad) end
	eq(cam.sets, shots, "a shot from rubbish") eq(list_hidden(), false)
	screen(false)
	HOST.server("xel:client:characters", { open = false })
	camera = nil
end)

case("the list's scene: a first move refused, the next given up in the sky, the camera taken back as the move ends: set again, their own player hidden", function()
	-- The scene of the case before is left first.
	HOST.server("xel:client:spawn", {})
	HOST.wait(2)
	local cam = { held = false, sets = 0, lost = false }
	camera = {
		set = function(at, look, fov) cam.at, cam.held, cam.lost = at, true, false cam.sets += 1 return true end,
		clear = function() cam.held, cam.at = false, nil return true end,
		held = function() return cam.held end,
		-- What the player sees: our camera, unless the game took the view back (behind their player).
		get = function()
			if cam.held and not cam.lost then return cam.at end
			return { x = HOST.pos.x, y = HOST.pos.y + 3, z = HOST.pos.z + 1 }
		end,
	}
	local hidden = {}
	ped = { hide = function(v) table.insert(hidden, v) end, face = function() return true end }
	local to, busy, from = teleport.to, teleport.busy, HOST.pos
	local asked, move, active = 0, nil, true
	teleport.to = function(x, y, z)
		asked += 1
		if asked == 1 then
			return -- refused: right after joining the game takes no move yet
		end
		-- Held high above the place while its ground loads. The first that goes ends up there,
		-- given up; the next comes down, and the platform hands the game its own view back as it ends.
		HOST.pos = { x = x, y = y, z = z + 600 }
		move = { ground = { x = x, y = y, z = z }, down = asked >= 3 and now() + 3 or nil, ends = now() + (asked >= 3 and 6 or 2) }
	end
	teleport.busy = function() return move ~= nil end
	on("tick", function()
		if not active or not move then return end
		if move.down and now() >= move.down then
			HOST.pos, move.down = move.ground, nil
		end
		if now() >= move.ends then
			move = nil
			cam.lost = true
		end
	end)
	local scene = { at = { x = 5000, y = 3000, z = 6 }, heading = 0, sky = true, camera = { distance = 4, side = 0, height = 0, fov = 40 } }
	HOST.server("xel:client:characters", { open = true, max = 3, list = {}, models = {}, scene = scene })
	HOST.wait(25)
	eq(asked, 3, "moves asked") eq(HOST.pos.z, 6, "left in the sky")
	eq(HOST.pos.y, 3006, "not waiting behind the camera")
	eq(cam.held, true, "the scene's camera let go") eq(cam.lost, false, "the game's own view left on the screen")
	eq(cam.at.y, 3004, "the camera not the scene's")
	eq(hidden[#hidden], true, "their own player in sight while people are shown")
	local lines = {}
	for _, s in HOST.sent do
		if s.name == "xel:body:trace" then table.insert(lines, s.args[1]) end
	end
	local all = table.concat(lines, "\n")
	assert(all:find("scene ready: people shown, waiting out of the picture, the camera on them", 1, true), all)
	assert(all:find("the camera was taken from it; set again", 1, true), all)
	-- Another resource's camera (the creator's) is left to it.
	local sets = cam.sets
	cam.held, cam.lost = false, true
	HOST.wait(3)
	eq(cam.sets, sets, "another resource's camera taken")
	cam.held, cam.lost = true, false
	-- Play: seen again before anything else, and the camera back to the game.
	active, move = false, nil
	teleport.to, teleport.busy = to, busy
	HOST.server("xel:client:spawn", { id = 1, position = { x = 5000, y = 3000, z = 6 } })
	eq(hidden[#hidden], false, "still hidden when they play")
	HOST.wait(6)
	eq(cam.held, false, "the scene's camera kept")
	HOST.server("xel:client:characters", { open = false })
	HOST.pos, camera, ped = from, nil, nil
end)

case("the player's own screen: what the server kept reaches the page, the edit mode opens and saves", function()
	local settings = table.clone(INIT)
	settings.inventoryLayout, settings.customize, settings.ui = "belt", true, { layout = "sides" }
	HOST.server("xel:client:load", PLAYER(), { jobs = {}, gangs = {}, items = {}, groups = {}, config = { currency = "$" } })
	HOST.server("xel:client:init", settings)
	local init = HOST.shown("init")
	eq(init.inventoryLayout, "belt", "the server's layout") eq(init.customize, true) eq(init.ui.layout, "sides", "theirs")
	HOST.server("xel:client:edit")
	eq(HOST.shown("edit").open, true, "open") eq(HOST.shown("edit").scene, "hud") eq(HOST.focus, true, "the mouse")
	local sent = HOST.count("xel:ui:save")
	HOST.route("editSave", { ui = "rubbish" })
	eq(HOST.count("xel:ui:save"), sent, "rubbish sent")
	HOST.route("editSave", { ui = { layout = "stacked" } })
	eq(HOST.count("xel:ui:save"), sent + 1) eq(HOST.last("xel:ui:save")[1].layout, "stacked")
	eq(HOST.shown("init").ui.layout, "stacked", "a page loaded again has the old one")
	HOST.route("editClose", {})
	eq(HOST.shown("edit").open, false, "closed") eq(HOST.focus, false, "focus back")
	-- The gear of the pockets, which stay open behind it.
	HOST.route("editOpen", { scene = "inventory" })
	eq(HOST.shown("edit").scene, "inventory") eq(HOST.focus, true)
	Page.dismiss() -- they went down
	eq(HOST.shown("edit").open, false, "still open when they went down") eq(HOST.focus, false)
	settings.customize = false
	HOST.server("xel:client:init", settings)
	local n = #HOST.page
	HOST.server("xel:client:edit") HOST.route("editOpen", { scene = "inventory" })
	for i = n + 1, #HOST.page do assert(HOST.page[i].action ~= "edit", "opened though switched off") end
	HOST.server("xel:client:init", INIT)
end)

case("health for the HUD: from the resource that can read it, a number from 0 to 100", function()
	for _, pair in { { 73.6, 74 }, { 140, 100 }, { -5, 0 } } do
		HOST.provided.vitals({ health = pair[1] })
		eq(HOST.shown("hud").health, pair[2])
	end
	local n = #HOST.page
	for _, bad in { {}, { health = "x" }, { health = 0 / 0 }, 5 } do HOST.provided.vitals(bad) end
	eq(#HOST.page, n, "rubbish reached the page")
end)

case("the job menu's key: only the press is sent, and not over a menu, the map, or someone down", function()
	local init = table.clone(INIT)
	init.keys = table.clone(INIT.keys) init.keys.jobmenu = "f5"
	init.pad = table.clone(INIT.pad) init.pad.jobmenu = "lb+left"
	HOST.server("xel:client:init", init) HOST.wait(0.1)
	local n = HOST.count("xel:jobmenu")
	HOST.press("f5")
	eq(HOST.count("xel:jobmenu"), n + 1, "pressed")
	eq(#HOST.last("xel:jobmenu"), 0, "nothing but the press: no player, no line")
	HOST.pad = "lb+left" HOST.frame() HOST.pad = nil
	eq(HOST.count("xel:jobmenu"), n + 2, "on a controller")
	HOST.map_open = true HOST.frame() HOST.press("f5") HOST.map_open = false HOST.frame()
	eq(HOST.count("xel:jobmenu"), n + 2, "over the map")
	HOST.server("xel:ui:menu", "jm", { title = "Police", items = { { label = "Handcuff" } } }) HOST.wait(0.1)
	HOST.press("f5")
	eq(HOST.count("xel:jobmenu"), n + 2, "over a menu")
	HOST.server("xel:ui:close", "jm") HOST.wait(0.5)
	HOST.server("xel:client:death", { visible = true, seconds = 5, fee = 500, canRespawn = true })
	HOST.press("f5")
	eq(HOST.count("xel:jobmenu"), n + 2, "while down")
	HOST.server("xel:body:revive", { x = 1, y = 2, z = 3 }) HOST.server("xel:client:death", { visible = false }) HOST.wait(0.5)
	HOST.press("f5")
	eq(HOST.count("xel:jobmenu"), n + 3, "up again")
	HOST.server("xel:client:init", INIT) HOST.wait(0.1)
	HOST.press("f5")
	eq(HOST.count("xel:jobmenu"), n + 3, "no key set")
end)

case("the actions menu's key: its own press, and one press for both on the same key", function()
	local init = table.clone(INIT)
	init.keys = table.clone(INIT.keys) init.keys.actions = "f5" init.keys.jobmenu = "f6"
	HOST.server("xel:client:init", init) HOST.wait(0.1)
	local a, j = HOST.count("xel:actions"), HOST.count("xel:jobmenu")
	HOST.press("f5")
	eq(HOST.count("xel:actions"), a + 1, "F5")
	eq(#HOST.last("xel:actions"), 0, "nothing but the press")
	eq(HOST.count("xel:jobmenu"), j, "no job menu from F5")
	HOST.press("f6")
	eq(HOST.count("xel:jobmenu"), j + 1, "F6")
	eq(HOST.count("xel:actions"), a + 1, "no actions menu from F6")
	HOST.server("xel:ui:menu", "am", { title = "Actions", items = { { label = "Take the bag" } } }) HOST.wait(0.1)
	HOST.press("f5")
	eq(HOST.count("xel:actions"), a + 1, "over a menu")
	HOST.server("xel:ui:close", "am") HOST.wait(0.5)
	-- An older config: both on F5. One press, the job menu's, which then has both.
	init.keys.jobmenu = "f5"
	HOST.server("xel:client:init", init) HOST.wait(0.1)
	HOST.press("f5")
	eq(HOST.count("xel:jobmenu"), j + 2, "one key: the job menu's press")
	eq(HOST.count("xel:actions"), a + 1, "one key: not two menus")
	init.keys.actions = "" init.keys.jobmenu = ""
	HOST.server("xel:client:init", init) HOST.wait(0.1)
	HOST.press("f5") HOST.press("f6")
	eq(HOST.count("xel:actions") + HOST.count("xel:jobmenu"), a + j + 3, "both off")
	HOST.server("xel:client:init", INIT) HOST.wait(0.1)
end)

case("the view stays still while the inventory is open", function()
	local cam = { sets = 0, clears = 0, held = false }
	camera = {
		set = function(at, look, fov) cam.at, cam.look, cam.fov, cam.held = at, look, fov, true cam.sets += 1 return true end,
		clear = function() cam.held = false cam.clears += 1 return true end,
		held = function() return cam.held end,
		get = function() return { x = 10, y = 20, z = 30, heading = cam.heading or 90, pitch = 0, fov = 55 } end,
	}
	-- The file reads what the platform offers when it starts: once more, with a camera.
	VIEW()
	HOST.server("xel:client:load", PLAYER(), { jobs = {}, gangs = {}, items = {}, groups = {}, config = { currency = "$" } })
	HOST.server("xel:client:init", INIT)
	HOST.server("xel:client:spawn", { position = { x = 100, y = 50, z = 10 }, model = "1daa0fb76a94fc2c" })
	HOST.wait(8) cam.sets, cam.clears, cam.held = 0, 0, false
	HOST.wait(0.2) eq(cam.sets, 0, "held with nothing open")
	local pockets = { open = true, player = { slots = 1, items = {} }, nearby = {} }
	HOST.server("xel:client:inventory", pockets) HOST.wait(0.2)
	eq(cam.sets, 1, "not held, or again and again") eq(cam.at.x, 10) eq(cam.at.z, 30) eq(cam.fov, 55)
	eq(math.round(cam.look.x), -10, "90 degrees is west") eq(math.round(cam.look.y), 20) eq(math.round(cam.look.z), 30)
	cam.heading = 200 HOST.server("xel:client:inventory", pockets) HOST.wait(0.2) eq(cam.sets, 1, "follows the mouse")
	HOST.route("editOpen", { scene = "inventory" }) HOST.wait(0.1) eq(cam.clears, 0, "let go for the edit mode") HOST.route("editClose", {})
	HOST.server("xel:client:inventory", { open = false }) HOST.wait(0.1) eq(cam.held, false, "still held when it closed")
	HOST.server("xel:client:inventory", pockets) HOST.wait(0.1) eq(cam.held, true)
	local x = HOST.pos.x HOST.pos.x = x + 5 HOST.wait(0.1) eq(cam.held, false, "they were carried off") HOST.pos.x = x
	HOST.server("xel:client:inventory", { open = false }) HOST.wait(0.1)
	local drives, sets = car.health, cam.sets
	car.health = function() return 1000 end
	HOST.server("xel:client:inventory", pockets) HOST.wait(0.1) eq(cam.sets, sets, "held in a car")
	HOST.server("xel:client:inventory", { open = false }) car.health = drives
	local settings = table.clone(INIT) settings.stillView = false
	HOST.server("xel:client:init", settings) HOST.server("xel:client:inventory", pockets) HOST.wait(0.1) eq(cam.sets, sets, "held though switched off")
	HOST.server("xel:client:inventory", { open = false }) HOST.server("xel:client:init", INIT)
	-- Another resource draws it: they may be walking, and the view comes along.
	local real = call
	call = function(to, name, ...) if to == "my_inventory" then return true end return real(to, name, ...) end
	HOST.provided.inventoryScreen("my_inventory")
	HOST.server("xel:client:inventory", pockets) HOST.wait(0.1)
	eq(HOST.provided.menuOpen(), true, "drawn elsewhere") eq(cam.sets, sets + 1, "not held for another resource's page")
	x = HOST.pos.x HOST.pos.x = x + 5 HOST.wait(0.1) eq(cam.held, true, "left behind") eq(cam.sets > sets + 1, true, "stays where it was") HOST.pos.x = x HOST.wait(0.1)
	HOST.server("xel:client:inventory", { open = false }) HOST.wait(4) call = real
	camera = nil
end)

case("a page that never answers: said in F9 and once to the server, the player told in their language", function()
	HOST.wait(21) -- the waits of the cases before are over
	local notes = #HOST.notices
	emit("nui_unloaded") -- as good as a page that never loaded: no "ready"
	local settings = table.clone(INIT)
	settings.locale = { page_failed = "L'interface XEL ne s'est pas ouverte." }
	HOST.server("xel:client:init", settings)
	Page.show("characters", { open = true }, true)
	HOST.wait(19)
	eq(HOST.count("xel:page:failed"), 0, "too soon")
	HOST.wait(2)
	eq(HOST.count("xel:page:failed"), 1, "the server not told")
	local f9, told = nil, nil
	for i = notes + 1, #HOST.notices do
		local n = HOST.notices[i]
		f9 = f9 or (string.find(n, "print: XEL's page did not load", 1, true) and string.find(n, "resources/xel_core/ui/", 1, true) and n)
		told = told or (n == "L'interface XEL ne s'est pas ouverte." and n)
	end
	assert(f9, "nothing in the F9 console") assert(told, "the player not told, in French")
	HOST.server("xel:client:init", settings)
	HOST.wait(21)
	eq(HOST.count("xel:page:failed"), 1, "told twice")
	Page.hide("characters")
	HOST.route("ready", {})
	HOST.server("xel:client:init", INIT)
	HOST.wait(21)
end)

case("the page measures its files once, and the short ones are said in F9 and to the server", function()
	table.clear(HOST.page)
	HOST.route("ready", {})
	eq(HOST.shown("files"), nil, "asked again")
	local notes = #HOST.notices
	HOST.route("files", { bad = { { file = "ui/blips.webp", size = 1000 }, { file = "../secret", size = 1 }, "rubbish", { file = "ui/main.js" } } })
	local list = HOST.last("xel:page:files")[1]
	eq(#list, 2, "rubbish passed on") eq(list[1].file, "ui/blips.webp") eq(list[1].size, 1000) eq(list[2].size, -1, "a missing one")
	local f9 = false
	for i = notes + 1, #HOST.notices do
		f9 = f9 or string.find(HOST.notices[i], "resources/xel_core/ui/blips.webp reached this game with 1000 bytes", 1, true) ~= nil
	end
	assert(f9, "nothing in the F9 console")
	HOST.route("files", { bad = { { file = "ui/main.css", size = 1 } } })
	eq(HOST.count("xel:page:files"), 1, "said twice")
end)

case("walking with the inventory open: the page has the pointer, the game its keys, and a click is no blow", function()
	local cam = { held = false }
	camera = {
		set = function(at, look) cam.at, cam.look, cam.held = at, look, true return true end,
		clear = function() cam.held = false return true end, held = function() return cam.held end,
		get = function() return { x = HOST.pos.x - 4, y = HOST.pos.y, z = HOST.pos.z + 1, heading = 270, pitch = 0, fov = 55 } end,
	}
	VIEW()
	local settings = table.clone(INIT) settings.walk = true
	HOST.server("xel:client:load", PLAYER(), { jobs = {}, gangs = {}, items = {}, groups = {}, config = { currency = "$" } })
	HOST.server("xel:client:init", settings) HOST.wait(1)
	local pockets = function() return { open = true, player = { slots = 1, items = {} }, nearby = {} } end
	local opened, closed = HOST.count("xel:inv:open"), HOST.count("xel:inv:close")
	HOST.press("f2") eq(HOST.count("xel:inv:open"), opened + 1)
	HOST.server("xel:client:inventory", pockets()) HOST.wait(0.1)
	eq(HOST.shown("inventory").free, true, "the page isn't told") eq(HOST.focus, true, "no pointer") eq(HOST.keyboard, false, "the page has the keyboard")
	eq(HOST.captured, false, "the keys are held from the game") eq(HOST.blocked.attack, true, "a click is a blow") eq(HOST.blocked.INPUT_MOVE_UD, nil, "can't walk") eq(HOST.blocked.jump, nil, "can't jump") eq(HOST.blocked.INPUT_LOOK_LR, true, "the mouse turns the view") eq(HOST.blocked.INPUT_LOOK_UD, true)
	local x = HOST.pos.x eq(cam.at.x, x - 4)
	for i = 1, 20 do HOST.pos.x = x + i * 0.3 HOST.frame() end
	eq(math.round(cam.at.x * 10), math.round((x + 6 - 4) * 10), "the view stays behind") eq(math.round(cam.look.x - cam.at.x), 20, "and turns")
	-- An amount is typed: the keyboard is the page's, until it is done.
	HOST.route("inventoryKeys", { on = true }) eq(HOST.keyboard, true) eq(HOST.captured, true) eq(HOST.blocked.attack, nil)
	HOST.route("inventoryKeys", { on = false }) eq(HOST.keyboard, false) eq(HOST.captured, false)
	HOST.server("xel:client:inventory", pockets()) HOST.wait(0.1) eq(HOST.keyboard, false, "a change takes the keys")
	-- The edit mode over it wants the keyboard.
	HOST.route("editOpen", { scene = "inventory" }) eq(HOST.keyboard, true) HOST.route("editClose", {}) eq(HOST.keyboard, false)
	HOST.press("f2") eq(HOST.focus, false, "its key doesn't close it") eq(HOST.count("xel:inv:close"), closed + 1) eq(HOST.count("xel:inv:open"), opened + 1, "opened again at once")
	eq(HOST.blocked.attack, nil, "still can't hit") eq(HOST.blocked.INPUT_LOOK_LR, nil, "still can't look round") HOST.wait(0.1) eq(cam.held, false)
	HOST.server("xel:client:inventory", pockets()) HOST.press("escape") eq(HOST.focus, false, "Escape doesn't close it")
	-- Stands still: in a car, with a controller, or switched off.
	local function held(what) HOST.server("xel:client:inventory", pockets()) HOST.wait(0.1) eq(HOST.keyboard, true, what) eq(HOST.captured, true, what) eq(HOST.shown("inventory").free, false, what) HOST.route("inventoryClose", {}) end
	HOST.car = { model = "x" } held("in a car") HOST.car = nil
	Page.onPad = true held("with a controller") Page.onPad = false
	HOST.server("xel:client:init", INIT) held("switched off")
	HOST.pos.x = x camera = nil
end)

case("starving: xel_vitals takes the health, and not from who is down", function()
	local asked = {}
	call = function(...) table.insert(asked, table.concat({ ... }, " ")) return true end
	HOST.server("xel:body:hurt", 5, 30) eq(asked[1], "xel_vitals hurt 5 30")
	Body.down = true HOST.server("xel:body:hurt", 5, 30) eq(#asked, 1) Body.down = false
	call = nil HOST.server("xel:body:hurt", 5, 30)
end)

case("starving, where the platform reads the health: taken here, down to what is allowed, and the dead stay dead", function()
	local has, asked = 200, 0
	call = function() asked += 1 end
	health.get = function() return has, 200 end
	local set = health.set
	health.set = function(n) has = n return n end
	for _ = 1, 14 do HOST.server("xel:body:hurt", 5, 30) end eq(has, 60)
	has = 41 HOST.server("xel:body:hurt", 5, 30) eq(has, 41, "healed by hunger")
	has = 5 HOST.server("xel:body:hurt", 5, 0) eq(has, 0, "not to the end")
	health.set = function() error("the dead") end HOST.server("xel:body:hurt", 5, 0)
	eq(asked, 0, "xel_vitals asked too")
	health.get, health.set, call = nil, set, nil
end)


-- /noclip: the platform's noclip, as a stand-in. `NC.moves`: whether a held key moves them (false: the fault of a long
-- flight, after which the game moves nothing and noclip still says on).
local NC = { on = false, speeds = nil, moves = true }
-- The still view of an open inventory (view.luau) lets go of its camera once they fly: a camera to let go of.
camera = { held = function() return false end, clear = function() end, set = function() return true end, get = function() return nil end }
local function fake_noclip(with_speeds)
	noclip = {
		set = function(v) NC.on = v == true end,
		on = function() return NC.on end,
		set_speeds = with_speeds and function(t) NC.speeds = t return t end or nil,
	}
end
local NOCLIP_WORDS = { on = "Noclip on", off = "Noclip off", none = "No noclip here", refused = "Refused", stuck = "Noclip stopped moving you" }
local function stops(from)
	local list = {}
	for i = from + 1, #HOST.sent do
		if HOST.sent[i].name == "xel:body:noclipStopped" then table.insert(list, HOST.sent[i].args[1]) end
	end
	return table.concat(list, ",")
end
local function told(text)
	for i = #HOST.page, 1, -1 do
		local m = HOST.page[i]
		if m.action == "notify" and tostring(m.text):find(text, 1, true) then return true end
	end
	for _, n in HOST.notices do
		if tostring(n):find(text, 1, true) then return true end
	end
	return false
end
-- Held keys, and the body flying 2 m every frame along x while a fly key is held and the game moves it.
local function fly(seconds, keys)
	HOST.held_keys = keys
	local till = now() + seconds
	while now() < till and NC.on do
		if NC.moves then HOST.pos = { x = HOST.pos.x + 0.1, y = HOST.pos.y, z = HOST.pos.z } end
		HOST.wait(0.05)
	end
	HOST.held_keys = nil
end

case("/noclip with no noclip in this platform build: said, and the server told it is off", function()
	noclip = nil
	local from = #HOST.sent
	HOST.server("xel:body:noclip", true, { speeds = { normal = 20 }, words = NOCLIP_WORDS })
	eq(stops(from), "none") assert(told("No noclip here"), "not told")
	assert(Body.onFoot(), "on foot")
end)

case("/noclip on: the server's speeds where the platform takes them, none asked where it can't; off again", function()
	fake_noclip(true)
	HOST.server("xel:body:noclip", true, { speeds = { normal = 20, fast = "fast", slow = -1, other = 5 }, words = NOCLIP_WORDS })
	eq(NC.on, true) eq(NC.speeds.normal, 20) eq(NC.speeds.fast, nil, "rubbish passed on") eq(NC.speeds.slow, nil, "a negative passed on")
	eq(NC.speeds.other, nil) assert(told("Noclip on"), "not told") eq(Body.onFoot(), false, "on foot while flying")
	HOST.server("xel:body:noclip", false, { words = NOCLIP_WORDS })
	eq(NC.on, false) assert(told("Noclip off"), "not told off")
	-- A platform build without speeds (before build 197): it flies at its own.
	fake_noclip(false) NC.speeds = nil
	local from = #HOST.sent
	HOST.server("xel:body:noclip", true, { speeds = { normal = 20 }, words = NOCLIP_WORDS })
	eq(NC.on, true) eq(NC.speeds, nil) eq(stops(from), "")
	HOST.server("xel:body:noclip", false, { words = NOCLIP_WORDS })
end)

case("/noclip: flying for a long while stays on; keys held with nothing moving puts it off, said and logged", function()
	fake_noclip(true)
	HOST.pos = { x = 0, y = 0, z = 50 }
	local from = #HOST.sent
	HOST.server("xel:body:noclip", true, { words = NOCLIP_WORDS })
	fly(20, { ctrl = true }) fly(2, nil) fly(10, { space = true })
	eq(NC.on, true, "put off while it flew") eq(stops(from), "")
	-- Held still by the platform while the world loads (up to 3 s): not stuck yet.
	NC.moves = false fly(4, { space = true }) NC.moves = true fly(1, { space = true })
	eq(NC.on, true, "put off during a wait for the world")
	-- The fault: noclip says on and nothing moves any more.
	NC.moves = false
	fly(7, { ctrl = true })
	eq(NC.on, false, "still on, stuck") eq(stops(from), "stuck") assert(told("Noclip stopped moving you"), "not told")
	NC.moves = true
end)

case("/noclip: letters never count for being stuck, on any keyboard, even one that flew", function()
	fake_noclip(true)
	local from = #HOST.sent
	HOST.server("xel:body:noclip", true, { words = NOCLIP_WORDS })
	-- Z on a French keyboard, where the platform's noclip flies with the letter W: nothing moves, and that is right.
	NC.moves = false fly(10, { z = true }) NC.moves = true
	eq(NC.on, true, "put off for Z")
	-- W flew, then the letters are held for nothing: still not taken for stuck (a letter proves nothing).
	fly(2, { w = true, s = true, d = true, a = true })
	NC.moves = false fly(8, { w = true, s = true, d = true, a = true, q = true }) NC.moves = true
	eq(NC.on, true, "put off for letters") eq(stops(from), "")
	-- Space, the same key everywhere, held for nothing: stuck.
	NC.moves = false fly(7, { space = true }) NC.moves = true
	eq(NC.on, false, "Space held 7 s for nothing") eq(stops(from), "stuck")
end)

case("/noclip: typing in the chat or a page holds no key for it; off, in the air or not, nothing moves them", function()
	fake_noclip(true)
	HOST.server("xel:body:noclip", true, { words = NOCLIP_WORDS })
	HOST.busy = true NC.moves = false fly(10, { space = true }) HOST.busy = false NC.moves = true
	eq(NC.on, true, "put off while typing")
	-- Off high in the air: they fall, and XEL doesn't teleport them anywhere.
	local asked = false
	local to = teleport.to
	teleport.to = function() asked = true end
	HOST.pos = { x = 0, y = 0, z = 120 }
	HOST.server("xel:body:noclip", false, { words = NOCLIP_WORDS })
	HOST.pos = { x = 0, y = 0, z = 110 } HOST.wait(1.5)
	teleport.to = to
	eq(asked, false, "moved by XEL")
end)

case("/noclip put off by the platform, or back to the characters: the server is told", function()
	fake_noclip(true)
	local from = #HOST.sent
	HOST.server("xel:body:noclip", true, { words = NOCLIP_WORDS })
	NC.on = false HOST.wait(0.6)
	eq(stops(from), "lost")
	HOST.server("xel:body:noclip", true, { words = NOCLIP_WORDS })
	HOST.server("xel:client:unload")
	eq(NC.on, false, "flying at the list of characters") eq(stops(from), "lost,unloaded")
	-- A platform build that refuses it.
	noclip.set = function() error("not now") end
	HOST.server("xel:body:noclip", true, { words = NOCLIP_WORDS })
	eq(stops(from), "lost,unloaded,refused")
	noclip = nil
end)
camera = nil

HOST.print(`\n{passed} passed, {failed} failed`)
