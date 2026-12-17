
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
local INIT = { locale = {}, currency = "$", keys = { inventory = "f2", interact = "e", hud = "z", cancel = "x", hospital = "e", respawn = "g" }, pad = { inventory = "rb+down", interact = "right", hospital = "left", respawn = "right" }, theme = {}, death = true, blips = { enabled = true, max = 3 } }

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
	eq(HOST.shown("loading").busy, true, "Play: a spinner, not the joining screen")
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
	HOST.server("xel:ui:menu", "a", { title = "One", items = { { label = "x" } } })
	eq(HOST.focus, true)
	HOST.server("xel:ui:menu", "b", { title = "Two", items = { { label = "y" } } })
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
	HOST.server("xel:ui:menu", "d", { title = "Late", items = { { label = "x" } } })
	HOST.server("xel:ui:close", "d")
	eq(HOST.focus, false, "closed by the server")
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
	HOST.server("xel:ui:menu", "e", { title = "x", items = { { label = "x" } } })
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
	eq(HOST.last("xel:respawn")[1], "hospital")
	HOST.server("xel:body:revive", { x = 1, y = 2, z = 3 })
	-- Taken elsewhere: the revive waits for the fade first, behind a spinner, not the joining screen.
	local trip
	for _, m in HOST.page do
		if m.action == "loading" and m.on then trip = m end
	end
	eq(trip and trip.busy, true, "the trip shows a spinner")
	HOST.wait(0.5)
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

case("the browser restarts: everything on screen comes back", function()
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
