-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_housing in the game: the furniture that stands there, what is out of sight, which piece the key is for, and the one in one's hands.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    furniture: " .. name) else failed += 1 HOST.print("FAIL  furniture: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
local function close(a, b, what)
	if type(a) ~= "number" or math.abs(a - b) > 0.03 then error(`{what or "value"}: {tostring(a)} instead of {b}`, 2) end
end

local made, last, hidden, parts, wall, prompt, pressed, task = {}, 0, {}, {}, nil, nil, false, nil
function call(_, name, _, text, _, at)
	if name == "prompt" then
		prompt = text and { text = text, at = at } or nil
		local hit = pressed
		pressed = false
		return hit and text ~= false
	elseif name == "task" then
		task = text or nil
	end
	return true
end
local function count(t) local n = 0 for _ in t do n += 1 end return n end
props = {
	create = function(s) last += 1 made[last] = table.clone(s) return last end,
	update = function(id, s) for k, v in s do made[id][k] = v end return true end,
	remove = function(id) made[id] = nil return true end,
	dimensions = function() return -1, -0.5, 0, 1, 0.5, 0.8 end,
}
world = {
	hide = function(id, s) hidden[id] = s return true end, unhide = function(id) hidden[id] = nil return true end,
	parts = function() return parts end, ground = function() return 9.05 end, raycast = function() return wall end,
}
local cam = { x = 0, y = -3, z = 11.05, pitch = -20, heading = 0, fov = 50 }
camera = { get = function() return cam end }
HOST.pos, HOST.heading = { x = 0, y = 0, z = 10 }, 0
LOAD()
local SOFA, WALL
for id, word in Pieces do if word == "sofa" then SOFA = `0x{id}00000000` break end end
WALL = "0x0000000000000001"
local WORK = { id = 5, title = "Flat", note = "1 / 60", prompt = "Decorate", things = { sofa = "Sofa" }, keys = "keys", more = "more" }
local function piece(n, x, y) return { n = n, m = "0x00000000000000aa", x = x, y = y, z = 9.05, h = 0, t = "Bed" } end

case("what stands there: made once, moved, gone; and what is out of sight", function()
	HOST.server("xel_housing:decor", 5, { pieces = { piece(1, 0, 5), piece(2, 9, 9) }, gone = { { n = 3, m = SOFA, x = 1, y = 1, z = 9 } } })
	eq(count(made), 2) eq(hidden["5:3"].model, SOFA)
	local before = last
	HOST.server("xel_housing:decor", 5, { pieces = { piece(1, 0, 5) }, gone = {} })
	eq(last, before, "the one that stays isn't made again") eq(count(made), 1) eq(next(hidden), nil)
	HOST.server("xel_housing:decor", 5) eq(count(made), 0)
end)
case("the key is for the piece just ahead, by its name; never for a wall, nor for what was taken out", function()
	parts = { { model = SOFA, kind = 12, x = 0, y = 1.5, z = 9.05 }, { model = WALL, kind = 12, x = 0, y = 1, z = 9.05 }, { model = SOFA, kind = 12, x = 0, y = -2.5, z = 9.05 } }
	HOST.server("xel_housing:work", WORK) HOST.wait(1)
	eq(prompt.text, "Sofa") eq(prompt.at.y, 1.5) eq(Decorating, true)
	pressed = true HOST.wait(0.2) eq(HOST.last("xel_housing:piece")[1].m, SOFA)
	HOST.server("xel_housing:decor", 5, { pieces = {}, gone = { { n = 1, m = SOFA, x = 0, y = 1.5, z = 9.05 } } })
	HOST.wait(1) eq(prompt.text, "Decorate", "nothing is left ahead") eq(prompt.at, nil)
	HOST.server("xel_housing:decor", 5, { pieces = { piece(4, 0, 1.4) }, gone = {} })
	parts = {} HOST.wait(1) eq(prompt.text, "Bed") pressed = true HOST.wait(0.2) eq(HOST.last("xel_housing:piece")[1].n, 4)
end)
case("what goes with a table: what stands on it, not what is under it nor beside it; a rug comes last", function()
	local id = {}
	for n, word in Pieces do id[word] = id[word] or `0x{n}00000000` end
	local sizes = { [id.table] = { 0.9, 0.3, 0.25 }, [id.rug] = { 1, 0.6, 0.01 } }
	local plain = props.dimensions
	props.dimensions = function(m) local s = sizes[m] or { 0.05, 0.05, 0.1 } return -s[1], -s[2], -s[3], s[1], s[2], s[3] end
	HOST.server("xel_housing:decor", 5, { pieces = {}, gone = {} })
	local function part(word, x, y, z) return { model = id[word], kind = 12, x = x, y = y, z = z } end
	-- The game tells the middle of its things. The top of the table is at 9.55.
	parts = { part("rug", 0, 0.9, 9.06), part("table", 0, 1.6, 9.3), part("food", 0, 1.6, 9.65), part("food", 0.8, 1.6, 9.65), part("box", 0, 1.6, 9.15), part("food", 1.5, 1.6, 9.65) }
	HOST.wait(1) eq(prompt.text, "table") pressed = true HOST.wait(0.2)
	local on_ = HOST.last("xel_housing:piece")[1].on
	eq(#on_, 2, "what goes with it") eq(on_[2].x, 0.8)
	parts = { part("rug", 0, 0.9, 9.06), part("food", 0, 0.9, 9.17) } HOST.wait(1) eq(prompt.text, "food")
	parts = { part("rug", 0, 0.9, 9.06) } HOST.wait(1) eq(prompt.text, "rug")
	cam.heading = 180 HOST.wait(1) eq(prompt.text, "Decorate", "behind the one who looks away") cam.heading = 0
	props.dimensions = plain parts = {}
	HOST.server("xel_housing:decor", 5, { pieces = { piece(4, 0, 1.4) }, gone = {} })
end)
case("in one's hands: where they look on the floor, turned, raised, never under the floor, and put down", function()
	local list = { { key = "a", model = "0x00000000000000aa", label = "Bed", price = "$5" }, { key = "b", model = "0x00000000000000bb", label = "Sofa", price = "$6" } }
	HOST.server("xel_housing:hold", { list = list, at = 1 }) HOST.wait(0.6)
	local mine = made[last]
	close(mine.x, 0) close(mine.y, 2.495, "where they look") close(mine.z, 9.05) eq(mine.collision, false) eq(task.title, "Bed ($5)") eq(HOST.hidden.a, true, "the game has Enter too")
	HOST.held_keys = { left = true } HOST.wait(0.05) HOST.held_keys = nil HOST.wait(0.1) close(mine.rz, 5, "a tap")
	HOST.held_keys = { up = true } HOST.wait(1) HOST.held_keys = nil HOST.wait(0.1) if mine.z < 9.3 then error("not raised") end
	HOST.held_keys = { down = true } HOST.wait(3) HOST.held_keys = nil HOST.wait(0.1) close(mine.z, 9.05, "back on the floor")
	HOST.press("pagedown") HOST.wait(0.1) eq(made[last].model, "0x00000000000000bb") eq(task.title, "Sofa ($6)")
	wall = { x = 0, y = 1.5, z = 10.4, normal = { x = 0, y = -1, z = 0 } } HOST.wait(0.1) close(made[last].y, 0.895, "not through the wall")
	HOST.press("enter") local sent = HOST.last("xel_housing:put")[1] eq(sent.key, "b") close(sent.y, 0.895) close(sent.h, 5) eq(sent.price, nil)
	local n = HOST.count("xel_housing:put") HOST.press("enter") eq(HOST.count("xel_housing:put"), n, "sent twice")
	HOST.server("xel_housing:held", false) HOST.wait(0.1) HOST.press("enter") eq(HOST.count("xel_housing:put"), n + 1, "refused, and tried again")
	HOST.server("xel_housing:held", true) HOST.wait(3) eq(count(made), 1, "only what stands there") eq(HOST.hidden.a, nil, "Enter is the game's again")
end)
case("on a wall: flat against it, its back to it", function()
	HOST.server("xel_housing:hold", { list = { { key = "p", model = "0x00000000000000cc", label = "Painting", wall = true } }, at = 1 }) HOST.wait(0.3)
	close(made[last].y, 1.48) close(made[last].z, 10.55) close(made[last].rz, 180)
	HOST.wait(0.3) HOST.press("backspace") eq(HOST.last("xel_housing:put")[1], false) HOST.wait(0.1) eq(count(made), 1)
	wall = nil
end)
case("one that is moved leaves its place meanwhile, and is back there when they let go", function()
	HOST.server("xel_housing:hold", { list = { { key = "a", model = "0x00000000000000aa", label = "Bed" } }, at = 1, n = 4 }) HOST.wait(0.6)
	eq(count(made), 1, "both at once") close(made[last].rz, 0, "as it stood")
	HOST.press("backspace") HOST.wait(0.1) close(made[last].y, 1.4)
end)
case("the game's own crouch, cover and jump wait while a piece is in hand, and are back in every way out", function()
	local blocked, pad = {}, nil
	input.block = function(control, on_) blocked[control] = on_ or nil end
	input.pad = function() return pad end
	local function take() HOST.server("xel_housing:hold", { list = { { key = "a", model = "0x00000000000000aa", label = "Bed" } }, at = 1 }) HOST.wait(0.6) eq(blocked.INPUT_DUCK, true, "B crouches") eq(HOST.hidden.y, true, "Y sits down") end
	local function back(how) eq(next(blocked), nil, how) eq(next(HOST.hidden), nil, how) end
	HOST.wait(1) blocked = {}
	take() HOST.press("enter") HOST.server("xel_housing:held", true) HOST.wait(1) back("put down")
	take() HOST.press("backspace") HOST.wait(1) back("let go")
	-- B is still down a second later: the game would crouch.
	take() pad = { b = true } HOST.press("backspace") HOST.wait(1) eq(blocked.INPUT_DUCK, true, "given back under their thumb") pad = {} HOST.wait(0.2) back("B is up")
	-- Escape lets go too, and the core keeps the game's menu away as long as it is asked to.
	local asked, real = nil, call
	call = function(r, name, who, on_, ...) if name == "keepEscape" then asked = on_ return true end return real(r, name, who, on_, ...) end
	take() eq(asked, true, "Escape opens the game's menu") HOST.press("escape") eq(HOST.last("xel_housing:put")[1], false) HOST.wait(1) back("Escape") eq(asked, false, "not given back")
	call = real
	-- Dead, gone out, or no longer allowed: the server says that they are done.
	take() HOST.server("xel_housing:work") HOST.wait(1) back("done") eq(count(made), 1, "what was in their hands stays")
	HOST.server("xel_housing:work", WORK) input.block, input.pad = nil, nil
end)
case("done: the key and the points are the property's again", function()
	HOST.server("xel_housing:work") HOST.wait(0.5) eq(Decorating, false) eq(task, nil) eq(prompt, nil)
end)

HOST.print(`{passed} passed, {failed} failed`)
