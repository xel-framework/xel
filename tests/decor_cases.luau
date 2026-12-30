-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_decor in the game: the owner's own pictures on the map, made when a place wants one, each in a colour that shows.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    decor: " .. name) else failed += 1 HOST.print("FAIL  decor: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
local want, names = {}, nil -- what the core lends, and what it was told
function call(to, name, owner, list)
	assert(to == "xel_core" and name == "iconMarks" and owner == "xel_decor", name)
	names = table.concat(list, ",")
	local out = {}
	for _, m in want do
		if table.find(list, m.icon) then table.insert(out, m) end
	end
	return out
end
local made, no = {}, nil
map.icon = function(name, path)
	if no then return nil, no end
	table.insert(made, name .. " " .. path)
	return "map-icon:" .. #made
end
LOAD()
emit("resource_started", "xel_decor")

case("nothing before a character is there, and no picture is made for nobody", function()
	want = {}
	HOST.wait(3)
	eq(names, nil, "asked too early")
	HOST.server("xel:client:load", { source = 7, citizenid = "A1", fullname = "Ann Moss", money = {}, metadata = {}, items = {}, job = {}, gang = {} },
		{ jobs = {}, gangs = {}, items = {}, groups = {}, config = { currency = "$", locale = "en" } })
	HOST.wait(2)
	eq(names, "music,paw") eq(#made, 0)
end)
case("a place that wants one: made once, drawn in the place's colour, else the picture's", function()
	want = { { x = 1, y = 2, z = 3, label = "Pets", icon = "paw", listed = true }, { x = 4, y = 5, z = 6, label = "Vet", icon = "paw", colour = "green" }, { x = 7, y = 8, z = 9, label = "Dogs", icon = "paw", colour = "black" } }
	HOST.wait(3)
	eq(table.concat(made, "|"), "paw icons/paw.png") eq(#HOST.marks, 3)
	local m = HOST.marks[1]
	eq(m.icon, "map-icon:1") eq(m.icon_colour, Config.icons.paw.colour) eq(m.colour, nil, "a mark takes one of the two") eq(m.kind, "place") eq(m.label, "Pets") eq(m.listed, true)
	eq(HOST.marks[2].icon_colour, "green") eq(HOST.marks[3].icon_colour, Config.icons.paw.colour, "black is for pins only")
end)
case("sent again only when something changed; taken off when no place wants it", function()
	local marks, sent = map.marks, 0
	map.marks = function(list) sent += 1 return marks(list) end
	HOST.wait(5) eq(sent, 0)
	want = {} HOST.wait(2) eq(sent, 1) eq(#HOST.marks, 0)
	map.marks = marks
end)
case("one the game refuses: said once, left to the core, tried again after a minute", function()
	no = "all 10 map icons are in use"
	want = { { x = 1, y = 2, z = 3, label = "Club", icon = "music" } }
	local before = #HOST.notices
	HOST.wait(5)
	eq(names, "paw", "the core has the game's icon for it") eq(#HOST.marks, 0)
	eq(#HOST.notices, before + 1) assert(HOST.notices[#HOST.notices]:find("in use", 1, true), HOST.notices[#HOST.notices])
	no = nil HOST.wait(62)
	eq(names, "music,paw") eq(#HOST.marks, 1) eq(HOST.marks[1].icon_colour, "purple")
end)
HOST.print(`\n{passed} passed, {failed} failed`)
