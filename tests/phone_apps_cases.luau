-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_phone: the apps other resources answer for, in the game's own phone.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    apps in the phone: " .. name) else failed += 1 HOST.print("FAIL  apps in the phone: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
function call() return nil end
local apps, texts, lists, queue, tiles, way = {}, {}, {}, {}, 0, nil
map = map or {}
map.waypoint = function(x, y) way = `{x} {y}` return true end
if not OLD then
	phone = {
		available = function() return true end,
		app_add = function(name, words) tiles += 1 apps[name] = { words = words, id = string.format("%08x", tiles) } return apps[name].id end,
		app_remove = function(name) apps[name] = nil return true end,
		picture = function(name, b64) if HELD then return nil end assert(#b64 % 4 == 0 and b64:sub(1, 8) == "iVBORw0K", "not a PNG: " .. name) return "00112233445566aa" end,
		app_icon = function(name, key) apps[name].own = key end,
		capture = function() return true end,
		screen_rows = function() end,
		screen_texts = function(name, t) for _, w in t do assert(#w <= 256, "too long") end texts[name] = t end,
		screen_list = function(name, rows) assert(#rows <= 11, "too many rows") for _, w in rows do assert(#w <= 256 and utf8.len(w), "a row") end lists[name] = rows end,
		screen_feed = function(name, posts) assert(not REFUSED, "refused") for _, p in posts do assert(#p.name <= 255 and #(p.caption or "") <= 255 and utf8.len(p.caption or ""), "a text") end lists[name] = posts end,
		events = function() local q = queue queue = {} return q end,
	}
end

LOAD()
emit("resource_started", "xel_phone")
local SHARED = { config = { interaction = "native", locale = "en", currency = "$" }, jobs = {}, gangs = {}, items = {}, groups = {} }
local function load(id)
	HOST.server("xel:client:load", { source = 7, citizenid = id, job = { name = "unemployed", onDuty = false, grade = { level = 0 } }, items = {}, money = { bank = 1000, cash = 40, dirty = 0 }, metadata = {} }, SHARED)
end
-- What this game asked `resource` for, newest last: {id, name, go}.
local function asked(resource)
	local out = {}
	for _, s in HOST.sent do if s.name == "xel:cb:" .. resource then table.insert(out, s.args or s) end end
	return out
end
local function answer(resource, ...) local all = asked(resource) HOST.server("xel:cbr:" .. resource, all[#all][1], true, ...) end
local function refuse(resource, why) local all = asked(resource) HOST.server("xel:cbr:" .. resource, all[#all][1], false, why) end
local function event(app, kind, index, inlist) table.insert(queue, { kind = kind, app = apps[app].id, index = index, list = inlist }) HOST.wait(0.1) end
local function choose(app, words)
	for i, w in lists[app] do if w:find(words, 1, true) then return event(app, "select", i - 1, true) end end
	error(`no row "{words}" in: {table.concat(lists[app], " | ")}`, 2)
end
local function count(t) local n = 0 for _ in t do n += 1 end return n end

if OLD then
	case("a game without phone apps: nothing, and no error", function()
		load("A1")
		HOST.wait(5)
		eq(#asked("xel_taxi"), 0)
	end)
	case("nor a feed", function() eq(PHONE_SCREENS.feed("net", "Net", {}, nil), false) end)
	HOST.print(`\n{passed} passed, {failed} failed`)
	return
end

local TAXI = { name = "Taxi", head = "Taxi", under = "No taxi called", first = { text = "Call a taxi", go = "taxi" }, list = "My ride", rows = { "No taxi called" } }

case("one tile for each resource that has an app, none for the others", function()
	load("A1")
	HOST.wait(2.1)
	answer("xel_taxi", TAXI)
	refuse("xel_garage", "unknown callback")
	refuse("xel_ads", "not loaded")
	answer("xel_jobs", { name = "Emergency", head = "Emergency" })
	eq(count(apps), 2) eq(apps.xel_taxi.words, "Taxi") eq(apps.xel_taxi.own, "00112233445566aa", "its icon")
	eq(texts.xel_taxi["8C61189D"], "No taxi called") eq(texts.xel_taxi["BF03BCA5"], "Call a taxi") eq(lists.xel_jobs[1], "Nothing here")
	HOST.wait(4.1)
	eq(#asked("xel_garage"), 1, "no app: not asked again")
	eq(#asked("xel_ads"), 2, "didn't know them yet: asked again")
	answer("xel_ads", { name = "Ads", head = "Ads", list = "The last ads", rows = {} })
	eq(count(apps), 3)
end)

case("the first row does what the resource says, once", function()
	event("xel_taxi", "select", 0)
	event("xel_taxi", "select", 0)
	local all = asked("xel_taxi")
	eq(#all, 2, "a second press while it waits is nothing") eq(all[2][3], "taxi")
	answer("xel_taxi", { head = "Taxi", under = "Looking for a driver", first = { text = "Cancel", go = "taxi" }, list = "My ride", rows = {} })
	eq(texts.xel_taxi["BF03BCA5"], "Cancel")
end)

case("what came of it later is there too: the screen is asked for again for a while, and no more once they left it", function()
	HOST.wait(4.1)
	eq(#asked("xel_taxi"), 3) eq(asked("xel_taxi")[3][3], nil)
	answer("xel_taxi", { head = "Taxi", under = "Bob is on the way", first = { text = "Cancel", go = "taxi" }, list = "My ride", rows = {} })
	eq(texts.xel_taxi["8C61189D"], "Bob is on the way")
	event("xel_taxi", "exit")
	HOST.wait(8)
	eq(#asked("xel_taxi"), 3)
end)

case("a page behind the list, its long words over several rows, and the way back", function()
	HOST.wait(3.1)
	event("xel_ads", "focus")
	answer("xel_ads", { name = "Ads", head = "Ads", list = "The last ads", rows = { { text = "Ann Lee: a red bicycle", go = "ad:4" } } })
	choose("xel_ads", "red bicycle")
	eq(asked("xel_ads")[#asked("xel_ads")][3], "ad:4") eq(lists.xel_ads[1], "One moment...")
	answer("xel_ads", { deep = true, rows = { "Ann Lee, 3 min", "A red bicycle for sale, nearly new, with its two wheels and a bell", { text = "Take it down", go = "remove:4" } } })
	eq(table.concat(lists.xel_ads, "|"), "Ann Lee, 3 min|A red bicycle for sale, nearly|new, with its two wheels and a|bell|Take it down|‹ Back")
	choose("xel_ads", "red bicycle") -- to read only
	eq(asked("xel_ads")[#asked("xel_ads")][3], "ad:4", "nothing asked")
	choose("xel_ads", "Back")
	eq(asked("xel_ads")[#asked("xel_ads")][3], nil)
	refuse("xel_ads", "failed")
	eq(lists.xel_ads[1], "Ann Lee, 3 min", "no answer: what is there stays")
end)

case("more rows than the list has", function()
	HOST.wait(3.1)
	event("xel_jobs", "focus")
	local rows = {}
	for i = 1, 25 do rows[i] = { text = `row {i}`, go = tostring(i) } end
	answer("xel_jobs", { name = "Emergency", head = "Emergency", rows = rows })
	eq(#lists.xel_jobs, 11) eq(lists.xel_jobs[11], "More »")
	choose("xel_jobs", "More") choose("xel_jobs", "More")
	eq(table.concat(lists.xel_jobs, "|"), "row 21|row 22|row 23|row 24|row 25")
	choose("xel_jobs", "row 24")
	eq(asked("xel_jobs")[#asked("xel_jobs")][3], "24")
	answer("xel_jobs", { head = "Emergency", rows = {}, route = { x = 5, y = 6, z = 7 } })
	eq(way, "5 6")
end)

case("another character: the apps go, and a late answer for the last one is dropped", function()
	HOST.wait(3.1)
	event("xel_taxi", "focus")
	local late = asked("xel_taxi")
	HOST.server("xel:client:unload")
	eq(count(apps), 0)
	HOST.server("xel:cbr:xel_taxi", late[#late][1], true, TAXI)
	eq(count(apps), 0)
	load("B2")
	HOST.wait(2.1)
	answer("xel_taxi", TAXI)
	eq(count(apps), 1)
end)

local FEED_POSTS = { { name = "@lea", caption = "Hello", thread = { { name = "@marco", text = "Hi" }, { name = "", text = "x" } } }, { name = "@marco", likes = -3 } }

case("a feed: its posts, and what they do comes back with the post", function()
	local seen = {}
	eq(PHONE_SCREENS.feed("net", "Net", FEED_POSTS, function(action, post, index) table.insert(seen, if post then `{action} {post.name} {index}` else action) end), true)
	eq(#lists.net, 2) eq(#lists.net[1].thread, 1, "a comment without a name") eq(lists.net[1].comments, 1) eq(lists.net[2].likes, 0)
	table.insert(queue, { kind = "row", app = apps.net.id, index = 1, post = 2, action = "post" })
	table.insert(queue, { kind = "select", app = apps.net.id, index = 1, post = 1, action = "like" })
	table.insert(queue, { kind = "back", app = apps.net.id, index = 0 })
	HOST.wait(0.1)
	eq(table.concat(seen, ", "), "post @marco 2, like @lea 1, left")
end)

case("what players write is cut and harmless", function()
	eq(PHONE_SCREENS.posts("net", { { name = "~r~@bad\nname", caption = string.rep("é", 200) }, { name = "\xff" } }), true)
	eq(lists.net[1].name, "-r-@bad name") eq(#lists.net[1].caption, 254) eq(lists.net[2].name, "?", "still one for one")
end)

case("a feed the platform refuses leaves no tile", function()
	REFUSED = true
	eq(PHONE_SCREENS.feed("other", "Other", FEED_POSTS, nil), false)
	eq(apps.other, nil)
	REFUSED = false
	PHONE_SCREENS.close("net")
	eq(apps.net, nil)
	eq(PHONE_SCREENS.posts("net", {}), false)
end)

case("its picture is held by a page left open since before the restart: asked for until it is let go", function()
	HELD = true
	load("H1")
	HOST.wait(2.1)
	answer("xel_garage", { name = "Garage", lines = {} })
	HOST.wait(60)
	eq(apps.xel_garage ~= nil, true, "there") eq(apps.xel_garage.own, nil, "without its icon")
	HELD = false
	HOST.wait(21)
	eq(apps.xel_garage.own, "00112233445566aa")
end)

HOST.print(`\n{passed} passed, {failed} failed`)
