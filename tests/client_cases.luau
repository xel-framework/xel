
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

case("what comes before the page is ready is shown once it is", function()
	HOST.server("xel:client:characters", { open = true, max = 3, list = {}, models = {} })
	eq(#HOST.page, 0, "messages too early")
	eq(HOST.focus, false, "focus too early")
	HOST.route("ready", {})
	eq(HOST.page[1].action, "init", "first message")
	eq(HOST.shown("characters").open, true)
	eq(HOST.focus, true, "focus")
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
	HOST.map_open = true HOST.wait(0.5)
	eq(HOST.shown("hud").visible, false, "over the map")
	HOST.map_open = false HOST.wait(0.5)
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

case("places: prompt in reach, for my job only, key sends it, marks on the map", function()
	HOST.server("xel:client:places", {
		{ id = 1, type = "bank", label = "Bank", prompt = "Open the bank", x = 100, y = 50, z = 10, radius = 2, blip = true },
		{ id = 2, type = "duty", label = "Desk", prompt = "Clinic", x = 100, y = 50.5, z = 10, radius = 5, blip = true, job = "ambulance" },
		{ id = 3, type = "x", label = "A very long label that has more than thirty-two letters", prompt = "Far", x = 900, y = 0, z = 0, radius = 2, blip = true },
		{ id = 4, type = "x", label = "Hidden", prompt = "Far", x = 800, y = 0, z = 0, radius = 2, blip = false },
	})
	HOST.wait(2.5)
	eq(HOST.shown("prompt").text, "Open the bank")
	eq(#HOST.marks, 2, "marks")
	eq(HOST.marks[1].kind, "after", "a point, not the flag of a race")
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

case("/dv with a radius: the game's own cars go too, and the server hears how many", function()
	HOST.server("xel:body:clearStreet", { x = 1, y = 2, z = 3 }, 300, "q1")
	HOST.wait(1.5)
	eq(HOST.last("xel:street:cleared")[1], "q1") eq(HOST.last("xel:street:cleared")[2], 40)
	local n = HOST.count("xel:street:cleared")
	HOST.server("xel:body:clearStreet", { x = 1, y = 2, z = 3 }, 10)
	HOST.wait(1)
	eq(HOST.count("xel:street:cleared"), n, "only who asked answers")
end)

case("handcuffs: no fighting, but walking; on the ground neither", function()
	local function cuffed(v)
		local metadata = table.clone(XEL.player.metadata) metadata.cuffed = v
		HOST.server("xel:client:update", "metadata", metadata)
	end
	cuffed(true)
	assert(HOST.blocked.aim and HOST.blocked.attack and not HOST.blocked.INPUT_MOVE_UD, "cuffed")
	HOST.server("xel:client:death", { visible = true, seconds = 5 })
	HOST.server("xel:body:lift")
	HOST.wait(3)
	assert(HOST.blocked.INPUT_MOVE_UD and HOST.blocked.aim, "down")
	HOST.server("xel:client:death", { visible = false })
	assert(HOST.blocked.aim and not HOST.blocked.INPUT_MOVE_UD, "up again, still cuffed")
	cuffed(nil)
	eq(next(HOST.blocked), nil)
	cuffed("rope")
	assert(HOST.blocked.aim and not HOST.blocked.INPUT_MOVE_UD, "tied up: the same")
	cuffed(false)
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
	eq(next(HOST.hidden), nil) eq(HOST.blocked.INPUT_FRONTEND_PAUSE, nil)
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

HOST.print(`\n{passed} passed, {failed} failed`)
