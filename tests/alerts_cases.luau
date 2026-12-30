-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_jobs' dispatch in an officer's game: the alert's zone flashing on the map, the question answered with a key, the
-- GPS route, and what a build without some of it does instead.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    alerts: " .. name) else failed += 1 HOST.print("FAIL  alerts: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

-- A menu of XEL's open, as the core says (`menuOpen`).
local menu_open = false
local closed = {} -- the tags of the notices taken off the screen (`closeNotice`)
function call(to, name, arg, more)
	if to == "xel_core" and name == "closeNotice" then table.insert(closed, arg) return true end
	if to == "xel_core" and name == "blipHasPin" then return not arg:find("^blip_cash") end
	if to == "xel_core" and name == "areas" and HOST.discs then HOST.areas = more return true end
	if to == "xel_core" and name == "menuOpen" then return menu_open end
	return nil
end
-- p11.202: map.waypoint. A build that refuses icons (before 195): HOST.no_icons.
local marks0 = map.marks
map.marks = function(list)
	if HOST.no_icons then
		for _, m in list do
			if m.icon or m.kind == "place" then error("unknown race mark kind \"place\"") end
		end
	end
	return marks0(list)
end
map.waypoint = function(x, y, z) HOST.waypoint = { x = x, y = y, z = z } return true, 1 end

local cap, stars, cleared = "never", 0, 0
wanted = {
	set_max = function(level) cap = level end,
	get = function() return stars end,
	clear = function() stars = 0 cleared += 1 end,
}

LOAD()
emit("resource_started", "xel_jobs")
HOST.server("xel:client:load", { source = 7, citizenid = "A", job = { name = "police", type = "law", onDuty = true }, items = {}, money = {}, metadata = {} },
	{ config = {}, jobs = {}, gangs = {}, items = {}, groups = {} })

local SETTINGS = { ring = 8, blink = 0.5, build = false }
local ALERT = { id = 1, x = 100, y = 200, z = 10, label = "Hold-up", icon = "blip_cash_robbery", colour = "red", radius = 60, seconds = 30, flash = 4 }
local function count_marks() return HOST.marks and #HOST.marks or 0 end

case("a platform with areas of the map: a disc that flashes, then stays, and the icon is always there", function()
	HOST.discs = true
	HOST.server("xel_jobs:alerts", { ALERT }, SETTINGS)
	HOST.wait(0.2)
	eq(#HOST.areas, 1) eq(HOST.areas[1].radius, 60) eq(HOST.areas[1].flashing, true)
	for _ = 1, 20 do HOST.wait(0.1) eq(count_marks(), 1, "the icon alone, lit") end
	HOST.wait(3) eq(HOST.areas[1].flashing, false, "after its time")
	HOST.server("xel_jobs:alerts", {}, SETTINGS) HOST.wait(0.2)
	eq(#HOST.areas, 0, "over") eq(count_marks(), 0)
	HOST.discs = nil
end)

case("a new alert: its icon and a ring of points for the zone, that flash on and off", function()
	HOST.server("xel_jobs:alerts", { ALERT }, SETTINGS)
	local most, least = 0, math.huge
	for _ = 1, 30 do
		HOST.wait(0.1)
		most, least = math.max(most, count_marks()), math.min(least, count_marks())
	end
	eq(most, 9, "lit: the icon and 8 points")
	eq(least, 0, "dark half")
	local centre = nil
	for _, m in HOST.marks or {} do if m.icon then centre = m end end
	HOST.wait(0.5)
	for _, m in HOST.marks do if m.icon then centre = m end end
	eq(centre and centre.icon_colour, "red", "an icon without a pin") eq(centre.colour, nil, "both are refused")
	-- The points are on the edge of the zone.
	for _, m in HOST.marks do
		if not m.icon then
			local d = math.sqrt((m.x - 100) ^ 2 + (m.y - 200) ^ 2)
			assert(math.abs(d - 60) < 0.01, "a point off the edge: " .. d)
		end
	end
end)

case("after its flashing time it stays lit, until it is over", function()
	HOST.wait(1)
	for _ = 1, 20 do
		HOST.wait(0.1)
		eq(count_marks(), 9, "steady")
	end
	HOST.server("xel_jobs:alerts", {}, SETTINGS)
	HOST.wait(0.2)
	eq(count_marks(), 0, "gone")
end)

case("a build whose map.marks blink by themselves: every mark says flash, and none goes dark", function()
	HOST.server("xel_jobs:alerts", { ALERT }, { ring = 8, blink = 0.5, build = true })
	for _ = 1, 15 do
		HOST.wait(0.1)
		eq(count_marks(), 9, "always shown")
	end
	for _, m in HOST.marks do eq(m.flash, true, "flash") end
	HOST.wait(4)
	for _, m in HOST.marks do eq(m.flash, nil, "flash over") end
end)

case("a build that takes fewer marks: the icon without its ring", function()
	HOST.marks_max = 5
	HOST.server("xel_jobs:alerts", { ALERT }, { ring = 8, blink = 0.5, build = true })
	HOST.wait(0.3)
	eq(count_marks(), 1, "only the icon")
	eq(HOST.marks[1].icon, "blip_cash_robbery", "icon")
	HOST.marks_max = nil
end)

case("a build before icons: a plain mark, never an error", function()
	HOST.no_icons = true
	HOST.server("xel_jobs:alerts", { ALERT, { id = 2, x = 0, y = 0, z = 0, label = "Other", seconds = 30, flash = 0 } }, { ring = 8, blink = 0.5, build = true })
	HOST.wait(0.3)
	eq(count_marks(), 2, "plain marks")
	eq(HOST.marks[1].kind, "after", "kind") eq(HOST.marks[1].icon, nil, "icon")
	HOST.no_icons = nil
	HOST.server("xel_jobs:alerts", {}, SETTINGS)
	HOST.wait(0.2)
end)

local function answers()
	local list = {}
	for _, s in HOST.sent do
		if s.name == "xel_jobs:answer" then table.insert(list, s.args) end
	end
	return list
end

case("asked: Y says yes to that alert, once", function()
	HOST.server("xel_jobs:offer", { id = 5, seconds = 20, yes = "y", no = "n" })
	HOST.press("y")
	eq(#answers(), 1, "answers")
	eq(answers()[1][1], 5, "the alert") eq(answers()[1][2], true, "yes")
	HOST.press("y")
	eq(#answers(), 1, "only once")
end)

case("N says no", function()
	HOST.server("xel_jobs:offer", { id = 6, seconds = 20, yes = "y", no = "n" })
	HOST.press("n")
	eq(#answers(), 2, "answers")
	eq(answers()[2][1], 6, "the alert") eq(answers()[2][2], false, "no")
end)

case("typing in the chat or in a menu: the key is not an answer", function()
	HOST.server("xel_jobs:offer", { id = 7, seconds = 20, yes = "y", no = "n" })
	HOST.busy = true
	HOST.press("y")
	HOST.busy = false
	menu_open = true
	HOST.press("n")
	menu_open = false
	eq(#answers(), 2, "nothing sent")
	HOST.press("y")
	eq(#answers(), 3, "answered once free")
end)

case("too late, or taken back by the server: the key does nothing", function()
	HOST.server("xel_jobs:offer", { id = 8, seconds = 2, yes = "y", no = "n" })
	HOST.wait(2.2)
	HOST.press("y")
	HOST.server("xel_jobs:offer", { id = 9, seconds = 20, yes = "y", no = "n" })
	HOST.server("xel_jobs:offer", false)
	HOST.press("y")
	eq(#answers(), 3, "nothing sent")
end)

case("other keys from the server's config", function()
	HOST.server("xel_jobs:offer", { id = 10, seconds = 20, yes = "k", no = "l" })
	HOST.press("y")
	eq(#answers(), 3, "y is not the key now")
	HOST.press("l")
	eq(#answers(), 4, "l") eq(answers()[4][2], false, "no")
end)

case("yes, and the server says where: the GPS route goes there", function()
	HOST.server("xel_jobs:route", { x = 100, y = 200, z = 10, fail = "No GPS" })
	eq(HOST.waypoint and HOST.waypoint.x, 100, "x") eq(HOST.waypoint.y, 200, "y")
end)

case("a build without map.waypoint: they are told to follow the zone", function()
	map.waypoint = nil
	local before = #HOST.notices
	HOST.server("xel_jobs:route", { x = 1, y = 2, z = 3, fail = "No GPS" })
	eq(HOST.notices[before + 1], "No GPS", "told")
end)

case("the question's notice is taken off the screen when it is over, however it ends", function()
	local function ended(how, f)
		local before = #closed
		HOST.server("xel_jobs:offer", { id = 40, seconds = 3, yes = "y", no = "n" })
		eq(#closed, before, "still on screen")
		f()
		eq(#closed, before + 1, how)
		eq(closed[#closed], "xel_jobs:ask", how .. ": which notice")
	end
	ended("Y", function() HOST.press("y") end)
	ended("N", function() HOST.press("n") end)
	ended("withdrawn by the server", function() HOST.server("xel_jobs:offer", false) end)
	ended("timed out", function() HOST.wait(3.3) end)
	-- Nothing was asked: nothing to take off.
	local before = #closed
	HOST.server("xel_jobs:offer", false)
	eq(#closed, before, "no question, no close")
	-- Typing: the key is not an answer, the notice stays.
	HOST.server("xel_jobs:offer", { id = 41, seconds = 20, yes = "y", no = "n" })
	HOST.busy = true
	HOST.press("y")
	HOST.busy = false
	eq(#closed, before, "kept while typing")
	HOST.server("xel_jobs:offer", false)
end)

case("a crime the game's people saw: only the word goes to the server, and a star of the game's goes when the server has none", function()
	local before = #HOST.sent
	emit("crime", { stage = "calling", x = 1, y = 2, z = 3 })
	emit("crime", { stage = "reported", x = 1, y = 2, z = 3 })
	emit("crime", nil) emit("crime", { stage = 5 })
	eq(#HOST.sent, before + 2, "words sent")
	eq(HOST.sent[#HOST.sent].args[1], "reported")
end)

case("the game's stars: none at all with nobody listening for crimes, taken off when somebody does, left alone if the server says so", function()
	HOST.server("xel_jobs:stars", false, false)
	eq(cap, 0, "capped")
	HOST.server("xel_jobs:stars", false, true)
	eq(cap, nil, "the game may think about crimes again")
	stars = 1
	HOST.wait(0.6)
	eq(cleared, 1, "taken off")
	HOST.server("xel_jobs:stars", true, false)
	stars = 1
	HOST.wait(0.6)
	eq(stars, 1, "left")
	eq(cap, nil, "not capped")
end)

HOST.print(`\n{passed} passed, {failed} failed`)
