-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own button and list (client/gamemenu.luau), with a stand-in that does what was measured in the game: the
-- list keeps a row of its own, passes over being told the same row twice, and moves with W, S and the left stick
-- without a word to the script. Run with it, with it and Config.interaction = "menus" (OFF), and on a build without it.

local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    " .. name) else failed += 1 HOST.print("FAIL  " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

local list = nil -- {rows, lit: the game's own row, told: the last one it was told}
local pressed, broken = nil, false
local button, button_hit = nil, false -- {words, x, y, z}
HOST.stood = 0
if GAME then
	ui.list_menu = function(rows, row, x, y, z)
		if not rows then list = nil return true end
		assert(#rows >= 1 and #rows <= 12, "rows")
		for _, r in rows do assert(type(r) == "string" and #r <= 120 and utf8.len(r), "a bad row") end
		if broken == "known" then return false end
		if broken then broken, pressed = "known", "gone" return true end
		list, pressed = { rows = rows, lit = row or 1, told = row or 1 }, nil
		return true
	end
	ui.list_menu_highlight = function(row)
		if not list then return false end
		if row ~= list.told then list.told, list.lit = row, row end
		return true
	end
	ui.list_menu_pressed = function() local p = pressed pressed = nil return p end
	ui.prompt = function(words, door, x, y, z)
		assert(door == nil, "no door")
		if words == nil then button = nil return true end
		assert(#words >= 1 and #words <= 60 and utf8.len(words), "words")
		button = { words = words, x = x, y = y, z = z }
		HOST.stood += 1
		return true
	end
	ui.prompt_pressed = function() local p = button_hit button_hit = false return p end
end
-- An arrow: the game moves and says so. S held: it moves and says nothing.
local function arrow(way)
	if list then list.lit = (list.lit - 1 + (way == "down" and 1 or -1)) % #list.rows + 1 end
	pressed = way
	HOST.frame()
end
local function key(k) pressed = k HOST.frame() end

LOAD()
emit("resource_started", "xel_core")
HOST.route("ready", {})
HOST.server("xel:client:init", { locale = {}, currency = "$", keys = { inventory = "f2", interact = "e", hud = "z", cancel = "x" }, pad = {}, theme = {}, death = true, blips = { enabled = true, max = 3 }, gameMenus = not OFF })
HOST.server("xel:client:load", {
	source = 7, citizenid = "ABCD2345", fullname = "Ann Moss", group = "user", job = { name = "none", label = "None", onDuty = false, grade = { level = 0, label = "g" } },
	gang = { name = "none", label = "None", grade = { level = 0, label = "None" } }, money = { cash = 10, bank = 20, dirty = 0 }, metadata = { hunger = 80, thirst = 50 }, items = {},
}, { jobs = {}, gangs = {}, items = {}, groups = {}, config = { currency = "$" } })
HOST.wait(1)

local SHORT = { title = "Station", game = true, items = { { label = "Remplir l’été", right = "$13" }, { label = "Repair", right = 5 }, { label = "Can" } } }
local function ask(id, def) HOST.server("xel:ui:menu", id, def) end
local function told() local a = HOST.last("xel:ui:result") return a and a[1], a and a[2] end
local function on_page(id): boolean local m = HOST.shown("menu") return m ~= nil and m.id == id and m.open == true end

if GAME and not OFF then
	case("a short menu is the game's own list, prices in brackets, and nothing of it on the page", function()
		ask("a", SHORT)
		assert(list, "no list")
		eq(table.concat(list.rows, "|"), "Remplir l’été ($13)|Repair (5)|Can")
		eq(on_page("a"), false, "on the page too")
		eq(HOST.provided.menuOpen(), true, "menuOpen")
		eq(next(HOST.hidden), nil, "the game needs its own buttons for its list")
	end)

	case("arrows then accept: the row that is lit, once; it goes a moment later", function()
		arrow("down")
		eq(list.lit, 2, "lit")
		local n = HOST.count("xel:ui:result")
		key("accept") key("accept")
		local id, value = told()
		eq(id, "a") eq(value, 2) eq(HOST.count("xel:ui:result"), n + 1, "answered twice")
		assert(list, "gone before the next menu had a chance")
		HOST.wait(0.5)
		eq(list, nil, "still there")
		eq(HOST.provided.menuOpen(), false, "menuOpen")
	end)

	case("where the game says which row is lit, it is never told one: no flicker, and that row is chosen", function()
		local sent, highlight = 0, ui.list_menu_highlight
		ui.list_menu_highlight = function(row) sent += 1 return highlight(row) end
		ui.list_menu_row = function() return list and list.lit end
		ask("r", SHORT)
		HOST.held_keys = { s = true }
		list.lit = 2
		HOST.frame()
		list.lit = 3
		HOST.frame()
		HOST.held_keys = nil
		HOST.wait(0.5)
		arrow("down") arrow("down")
		eq(list.lit, 2, "round, and one more")
		eq(sent, 0, "told")
		key("accept")
		ui.list_menu_highlight, ui.list_menu_row = highlight, nil
		eq(select(2, told()), 2)
		HOST.wait(0.5)
	end)

	case("S, or a controller's stick, moves the game's row unheard: what is lit is what is chosen", function()
		ask("s", SHORT)
		HOST.held_keys = { s = true }
		list.lit = 2 -- the game's own move, the moment the key goes down
		HOST.frame()
		eq(list.lit, 2, "one step")
		list.lit = 3 -- and again by itself while it is held, before ours
		HOST.held_keys = nil
		HOST.frame()
		eq(list.lit, 2, "put back on ours")
		key("accept")
		eq(select(2, told()), 2)
		HOST.wait(0.5)
		ask("p", SHORT)
		input.pad = function() return { ly = 0.9 } end
		HOST.frame()
		input.pad = nil
		HOST.frame()
		eq(list.lit, 3, "up from the first is the last")
		key("back")
		eq(select(2, told()), false, "nothing before it: closed")
		HOST.wait(0.5)
	end)

	case("Escape closes the game's list too, and the game's menu stays away until the key is up", function()
		HOST.press("w") HOST.wait(0.6)
		eq(HOST.blocked.INPUT_FRONTEND_PAUSE, nil, "nothing open")
		ask("e", { title = "x", back = true, game = true, items = { { label = "One" }, { label = "Two" } } })
		HOST.frame()
		eq(HOST.blocked.INPUT_FRONTEND_PAUSE, true, "Escape opens the game's menu over the list")
		HOST.held_keys = { escape = true }
		HOST.press("escape")
		eq(select(2, told()), false, "closed, all of it")
		HOST.wait(1.5)
		eq(list, nil, "still there") eq(HOST.blocked.INPUT_FRONTEND_PAUSE, true, "the key is still down")
		HOST.held_keys = nil HOST.frame()
		eq(HOST.blocked.INPUT_FRONTEND_PAUSE, nil, "never given back")
		-- A controller's Menu button is the same action.
		HOST.pad = "a" HOST.frame() HOST.pad = nil
		ask("f", SHORT) HOST.frame()
		eq(HOST.blocked.INPUT_FRONTEND_PAUSE, nil, "Menu on a controller")
		key("back") HOST.press("w") HOST.wait(0.6)
	end)

	case("S held goes on by itself, and round", function()
		ask("h", SHORT)
		HOST.held_keys = { s = true }
		HOST.wait(0.35)
		eq(list.lit, 2, "not yet")
		HOST.wait(0.1)
		eq(list.lit, 3, "after a while")
		HOST.wait(0.15)
		eq(list.lit, 1, "round")
		HOST.held_keys = nil
		HOST.server("xel:ui:close", "h")
		eq(list, nil, "closed by the server")
	end)

	case("the page has what its script didn't give the game, 13 rows, one that holds the player, and one with nothing to choose but more than a word to read", function()
		local thirteen = {}
		for i = 1, 13 do thirteen[i] = { label = tostring(i) } end
		for i, def in {
			{ title = "x", items = { { label = "a" } } },
			{ title = "x", game = true, items = thirteen },
			{ title = "x", game = true, hold = true, items = { { label = "a" } } },
			{ title = "x", game = true, items = { { label = "a", disabled = true }, { label = "b", disabled = true } } },
		} do
			ask("q" .. i, def)
			eq(list, nil, "a list for " .. i)
			eq(on_page("q" .. i), true, "the page for " .. i)
		end
		HOST.route("menuClose", { id = "q4" })
		HOST.wait(0.5)
	end)

	case("one line, only to read: a notice, and it is answered at once", function()
		local n = HOST.count("xel:ui:result")
		ask("none", { title = "Garage", game = true, items = { { label = "None is here", disabled = true } } })
		local id, value = told()
		eq(id, "none") eq(value, false) eq(HOST.count("xel:ui:result"), n + 1, "answered twice")
		eq(list, nil, "a list") eq(on_page("none"), false, "a page")
		eq(HOST.shown("notify").text, "None is here")
	end)

	case("those that can't be chosen are left out, a row may have shorter words, and the answer is the row of the menu", function()
		ask("g", { title = "x", subtitle = "$13", at = 3, back = true, game = true, items = { { label = "Cash", disabled = true }, { label = "Bank", right = "$900", short = "Bank ($13)" }, { label = "Card" } } })
		eq(table.concat(list.rows, "|"), "Bank ($13)|Card")
		eq(list.lit, 2, "opens on its row")
		key("accept")
		eq(select(2, told()), 3)
		ask("g2", { title = "x", back = true, game = true, items = { { label = "One" } } })
		eq(list.rows[1], "One", "the next one at once")
		HOST.wait(0.5)
		assert(list, "taken down with the one before")
		key("back")
		eq(select(2, told()), "back")
		HOST.wait(0.5)
	end)

	case("from the page's to the game's and back: one at a time, the newest wins", function()
		ask("m1", { title = "Page", subtitle = "s", items = { { label = "a" } } })
		ask("m2", SHORT)
		eq(told(), "m1") eq(on_page("m1"), false, "the page's still up") assert(list, "no list")
		HOST.server("xel:ui:dialog", "m3", { title = "Amount", fields = { { name = "n", type = "number" } } })
		eq(told(), "m2") eq(list, nil, "the list under a form")
		HOST.server("xel:ui:close", "m3")
	end)

	case("walking away, or the game's map, closes it; another resource's list in its place: the script hears no", function()
		ask("n", { title = "Shop", game = true, near = { x = 0, y = 0, z = 0 }, reach = 5, items = { { label = "x" } } })
		HOST.pos = { x = 9, y = 0, z = 0 } HOST.wait(0.5)
		eq(list, nil, "still there") eq(told(), "n")
		HOST.pos = { x = 0, y = 0, z = 0 }
		ask("o", SHORT) HOST.map_open = true HOST.wait(0.5) HOST.map_open = false
		eq(list, nil, "over the map") eq(told(), "o")
		ask("t", SHORT) HOST.wait(1.5) key("gone")
		eq(told(), "t") eq(select(2, told()), false)
	end)

	local PLACE = { id = 4, type = "garage", label = "Garage", prompt = "Garage", x = 100, y = 0, z = 10, radius = 4 }
	case("a place's prompt is the game's button: on its mark, wherever they stand around it", function()
		HOST.server("xel:client:places", { PLACE })
		HOST.pos = { x = 101, y = 0, z = 10 } HOST.wait(0.5)
		assert(button, "no button")
		eq(button.words, "Garage") eq(button.x, 100, "on the place")
		eq(HOST.shown("prompt") ~= nil and HOST.shown("prompt").visible == true, false, "the page's too")
		HOST.pos = { x = 103.5, y = 0, z = 10 } HOST.wait(0.5)
		eq(button.x, 100, "it went along with them") eq(button.y, 0)
		local n = HOST.stood
		HOST.pos = { x = 100, y = 2, z = 10.2 } HOST.wait(2)
		eq(button.x, 100) eq(button.y, 0)
		eq(HOST.stood, n, "put there again")
	end)

	case("so it is in a shop, which has room to walk about in", function()
		HOST.server("xel:client:places", { { id = 6, type = "clothing", label = "Clothes", prompt = "Clothes", x = 200, y = 0, z = 10, radius = 9 } })
		HOST.pos, HOST.heading = { x = 206, y = 2, z = 10 }, 0
		HOST.wait(0.5)
		assert(button and button.x == 200 and button.y == 0, "not on its mark")
		local n = HOST.stood
		HOST.heading, HOST.pos = 90, { x = 201, y = 3, z = 10 } HOST.wait(1)
		eq(HOST.stood, n, "it moved")
		HOST.heading, HOST.pos = nil, { x = 0, y = 0, z = 0 } HOST.wait(0.5)
		eq(button, nil, "still there")
		HOST.server("xel:client:places", { PLACE })
		HOST.pos = { x = 101, y = 0, z = 10 } HOST.wait(0.5)
	end)

	case("its key, or ours, uses the place; the button goes with a menu, and when they leave", function()
		local n = HOST.count("xel:place:use")
		button_hit = true HOST.frame() HOST.frame()
		eq(HOST.count("xel:place:use"), n + 1, "the game's key") eq(HOST.last("xel:place:use")[1], 4)
		HOST.press("e")
		eq(HOST.count("xel:place:use"), n + 2, "ours")
		ask("u", SHORT) HOST.wait(0.5)
		eq(button, nil, "under a menu")
		button_hit = true HOST.frame()
		eq(HOST.count("xel:place:use"), n + 2, "used through a menu")
		key("back") HOST.wait(0.6)
		assert(button, "not back after it")
		eq(HOST.count("xel:place:use"), n + 2, "an old press counted")
		HOST.pos = { x = 0, y = 0, z = 0 } HOST.wait(0.5)
		eq(button, nil, "still there")
	end)

	case("its key also gets into a vehicle: not while the button is in reach, nor just after a press", function()
		local on_mark = nil -- what the platform finds straight down on the mark
		world = world or {}
		local real = world.raycast
		world.raycast = function(from, to)
			assert(from.x == 100 and to.x == 100 and from.z > to.z, "not on the mark")
			return on_mark
		end
		HOST.server("xel:client:places", { PLACE })
		HOST.pos = { x = 103.5, y = 0, z = 10 } HOST.wait(3)
		eq(HOST.blocked.enter, nil, "in the place, out of the button's reach")
		HOST.pos = { x = 101, y = 0, z = 10 } HOST.wait(0.5)
		eq(HOST.blocked.enter, true, "in reach")
		on_mark = { x = 100, y = 0, z = 10.5, entity = "00" } HOST.wait(0.5)
		eq(HOST.blocked.enter, nil, "a vehicle stands on the mark: they could never get into it")
		on_mark = { x = 100, y = 0, z = 9 } HOST.wait(0.5)
		eq(HOST.blocked.enter, true, "the ground alone")
		button_hit = true HOST.frame()
		HOST.pos = { x = 0, y = 0, z = 0 } HOST.wait(0.5)
		eq(button, nil, "still there")
		eq(HOST.blocked.enter, true, "just after a press")
		HOST.wait(2)
		eq(HOST.blocked.enter, nil, "long after it")
		-- One of another resource, in an open boot: nothing is asked of its mark.
		HOST.pos = { x = 0, y = -1, z = 10 }
		HOST.provided.prompt("xel_trunk", "Open the trunk", false, { x = 0, y = 0, z = 10, exact = true }) HOST.wait(0.5)
		eq(HOST.blocked.enter, true, "at a boot")
		HOST.provided.prompt("xel_trunk", false) HOST.wait(0.5)
		eq(HOST.blocked.enter, nil, "the button gone")
		-- In the corner of the screen it has another key.
		HOST.provided.prompt("xel_delivery", "Knock") HOST.wait(0.5)
		eq(HOST.blocked.enter, nil, "in the corner")
		HOST.provided.prompt("xel_delivery", false) HOST.wait(0.5)
		world.raycast = real
	end)

	case("in a vehicle it is in the corner, so that they can still get out; its key is the handbrake until they stand", function()
		HOST.server("xel:client:places", { PLACE })
		HOST.pos = { x = 101, y = 0, z = 10 } HOST.wait(0.5)
		eq(button.x, 100, "on foot")
		local speed = -12 -- going back
		HOST.car = { model = "72373068d9e0599e" }
		car.speed = function() return speed, true end -- the second: its engine runs
		HOST.wait(0.5)
		eq(button.words, "Garage") eq(button.x, nil, "in the corner")
		local n = HOST.count("xel:place:use")
		button_hit = true HOST.frame()
		eq(HOST.count("xel:place:use"), n, "braking")
		speed = 0
		HOST.frame()
		eq(HOST.count("xel:place:use"), n, "the press while braking counted later")
		button_hit = true HOST.frame()
		eq(HOST.count("xel:place:use"), n + 1, "standing")
		HOST.car, car.speed = nil, nil
		HOST.wait(0.5)
		eq(button.x, 100, "out again")
		HOST.server("xel:client:places", {})
		HOST.pos = { x = 0, y = 0, z = 0 } HOST.wait(0.5)
	end)

	case("a place with someone: on them; what has no place of its own: in the corner; long words are cut whole", function()
		HOST.server("xel:client:places", { { id = 5, type = "shop", label = "Shop", prompt = string.rep("é", 40), x = 0, y = 0, z = 0, radius = 3, ped = "x", pedAt = { x = 1, y = 1, z = 0, heading = 0 } } })
		HOST.wait(0.5)
		eq(button.x, 1) eq(button.y, 1) eq(button.words, string.rep("é", 30))
		HOST.server("xel:client:places", {}) HOST.wait(0.5)
		HOST.provided.prompt("xel_delivery", "Knock") HOST.wait(0.3)
		eq(button.words, "Knock") eq(button.x, nil, "in the corner")
		button_hit = true HOST.frame()
		eq(HOST.provided.prompt("xel_delivery", "Knock"), true, "the press reaches the resource")
		HOST.provided.prompt("xel_delivery", false) HOST.wait(0.5)
		eq(button, nil)
	end)

	case("a build that says yes and can't: the page draws that menu, and the next ones", function()
		broken = true
		ask("b", SHORT) HOST.frame()
		eq(on_page("b"), true, "lost")
		HOST.route("menuSelect", { id = "b", index = 3 })
		eq(select(2, told()), 3)
		ask("b2", SHORT)
		eq(on_page("b2"), true, "the next one")
	end)
else
	case(OFF and "gameMenus = false: the page draws it all" or "a build without them: the page draws it all", function()
		ask("a", SHORT)
		eq(on_page("a"), true) eq(list, nil)
		HOST.route("menuClose", { id = "a" })
		HOST.wait(0.5)
		HOST.server("xel:client:places", { { id = 4, type = "garage", label = "Garage", prompt = "Garage", x = 0, y = 0, z = 0, radius = 4 } })
		HOST.wait(0.5)
		eq(HOST.shown("prompt").visible, true) eq(HOST.shown("prompt").key, "E") eq(button, nil)
	end)
end

HOST.print(`gamemenu: {passed} passed, {failed} failed`)
