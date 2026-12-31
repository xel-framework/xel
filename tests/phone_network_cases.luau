-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_phone: the players' network on the phone's feed, and the phone in the hand with its shape and colour.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    network in the phone: " .. name) else failed += 1 HOST.print("FAIL  network in the phone: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
function call() return nil end
local there = true
local apps, lists, queue, dropped, given, held, copies, data = {}, {}, {}, {}, {}, nil, {}, {}
me = function() return { id = 7 } end
players = function() return { { id = 7 }, { id = 8 } } end
player_data = { get = function(id, key) return data[id .. key] end }
phone = {
	available = function() return there end,
	app_add = function(name, words) apps[name] = words return "0badfeed" end,
	app_remove = function(name) apps[name] = nil return true end,
	picture = function(name, b64) table.insert(given, b64) return string.format("%016x", #given) end,
	picture_drop = function(key) table.insert(dropped, key) return true end,
	app_icon = function() end, capture = function() return true end, screen_rows = function() end, screen_texts = function() end, screen_list = function() end,
	screen_feed = function(name, posts) lists[name] = posts end,
	events = function() local q = queue queue = {} return q end,
	model = function(model, tint) held = `{model} {tint}` end,
	copy_model = function(id, model, tint) copies[id] = `{model} {tint}` return true end,
}

LOAD()
emit("resource_started", "xel_phone")
local SHARED = { config = { interaction = "native", locale = "en", currency = "$" }, jobs = {}, gangs = {}, items = {}, groups = {} }
local function load(id)
	HOST.server("xel:client:load", { source = 7, citizenid = id, job = { name = "unemployed", onDuty = false, grade = { level = 0 } }, items = {}, money = { bank = 1, cash = 1, dirty = 0 }, metadata = {} }, SHARED)
end
-- The newest question of that name: {id, name, ...}. Each is answered once.
local function asked(name)
	for i = #HOST.sent, 1, -1 do
		local s = HOST.sent[i]
		local args = s.args or s
		if s.name == "xel:cb:xel_phone" and args[2] == name then return args end
	end
	return nil
end
local function answer(name, ...) local q = asked(name) assert(q, "not asked: " .. name) HOST.server("xel:cbr:xel_phone", q[1], true, ...) end
local LARGE, SLIM = "27ff07a669b198f4", "327045f4eaa2af0a"
local function state(more) local s = { phone = true, model = LARGE, tint = 14, words = { no_account = "No account yet." } } for k, v in more or {} do s[k] = v end return s end
local function post(at, more) local p = { at = at, handle = "lea", name = "Lea", text = "Post " .. at, likes = 3, comments = 0, liked = false } for k, v in more or {} do p[k] = v end return p end

case("the phone in the hand is the item's: shape and colour", function()
	load("A1")
	answer("state", state())
	eq(held, LARGE .. " 14")
	HOST.server("xel_phone:state", state({ tint = 99 }))
	eq(held, LARGE .. " nil", "a colour that isn't one")
	HOST.server("xel_phone:state", state({ model = "rubbish" }))
	eq(held, "nil nil")
	HOST.server("xel_phone:state", state({ tint = 3 }))
	eq(held, LARGE .. " 3")
end)

case("others hold theirs: told, or already there when they came close", function()
	data["9xel_phone:model"], data["9xel_phone:tint"] = SLIM, 2
	emit("player_data", 9, "xel_phone:tint", 2)
	eq(copies[9], SLIM .. " 2")
	data["9xel_phone:tint"] = 5
	emit("player_data", 9, "xel_phone:tint", 5)
	eq(copies[9], SLIM .. " 5", "the colour alone")
	data["8xel_phone:model"], data["8xel_phone:tint"] = LARGE, 0
	HOST.wait(5.1)
	eq(copies[8], LARGE .. " 0") eq(copies[7], nil, "not on oneself")
end)

case("the posts, with their photos put back together, are there before it opens", function()
	eq(apps.network, "Network", "its tile waits for none of them") eq(#lists.network, 1) eq(lists.network[1].name, "New post")
	answer("social.feed", { posts = { post(20, { photo = "aaaa", comments = 2 }), post(10, { avatar = "bbbb" }) }, more = false })
	eq(asked("photos.get")[3], "aaaa") answer("photos.get", { data = "AAA", parts = 2 })
	eq(asked("photos.get")[4], 2) answer("photos.get", { data = "BBB", parts = 2 })
	eq(asked("social.comments")[3], 20) eq(#lists.network, 1, "not before its comments") answer("social.comments", { comments = { { handle = "marco", text = "Hi" } } })
	eq(asked("photos.get")[3], "bbbb") answer("photos.get", nil)
	eq(given[#given], "AAABBB") eq(apps.network, "Network")
	eq(#lists.network, 3) eq(lists.network[1].button, false, "a page to write on") eq(lists.network[1].name, "New post")
	eq(lists.network[2].button, false) eq(lists.network[2].name, "@lea") eq(lists.network[2].picture, string.format("%016x", #given)) eq(lists.network[3].avatar, nil, "a photo that can't be had")
	eq(lists.network[2].thread[1].name, "Write a comment") eq(lists.network[2].thread[2].name, "@marco") eq(lists.network[2].comments, 2)
end)

case("a like is the server's to give, a refusal says why", function()
	table.insert(queue, { kind = "select", app = "0badfeed", post = 3, action = "like" })
	HOST.wait(0.1)
	eq(asked("social.like")[3], 10) eq(asked("social.like")[4], true) eq(lists.network[3].likes, 3, "not before it says so")
	answer("social.like", { likes = 4, liked = true })
	eq(lists.network[3].likes, 4)
	table.insert(queue, { kind = "select", app = "0badfeed", post = 3, action = "like" })
	HOST.wait(0.1)
	eq(asked("social.like")[4], false, "again: taken back")
	HOST.server("xel:cbr:xel_phone", asked("social.like")[1], false, "no_account")
	eq(lists.network[3].likes, 4)
end)

case("on the tile: read again, and a photo already here isn't asked for twice", function()
	HOST.wait(5.1)
	local before = #given
	table.insert(queue, { kind = "focus", app = "0badfeed" })
	HOST.wait(0.1)
	answer("social.feed", { posts = { post(30), post(20, { photo = "aaaa" }) } })
	eq(#lists.network, 3) eq(lists.network[2].caption, "Post 30") eq(#given, before)
end)

local function times(name) local n = 0 for _, s in HOST.sent do if s.name == "xel:cb:xel_phone" and (s.args or s)[2] == name then n += 1 end end return n end

case("a refusal isn't asked about for ever, a wait is", function()
	HOST.wait(5.1)
	HOST.server("xel_phone:changed", "social")
	HOST.wait(1.1)
	local before = times("social.feed")
	HOST.server("xel:cbr:xel_phone", asked("social.feed")[1], false, "slow_down")
	HOST.wait(6.1)
	eq(times("social.feed"), before + 1, "asked again")
	HOST.server("xel:cbr:xel_phone", asked("social.feed")[1], false, "disabled")
	HOST.wait(20)
	eq(times("social.feed"), before + 1, "and no more")
end)

case("without a phone, or as another character, nothing stays", function()
	HOST.server("xel_phone:state", { phone = false })
	eq(apps.network, nil) eq(held, "nil nil")
	HOST.wait(5.1)
	HOST.server("xel_phone:state", state())
	HOST.server("xel:client:unload")
	answer("social.feed", { posts = { post(40) } })
	eq(apps.network, nil, "a late answer")
end)

local function refuse(name, why) HOST.server("xel:cbr:xel_phone", asked(name)[1], false, why) end

case("after a restart the tile is there whatever comes of the posts", function()
	HOST.wait(5.1)
	load("A2")
	answer("state", state())
	eq(apps.network, "Network")
	HOST.wait(5.1)
	refuse("social.feed", "unable")
	HOST.wait(20)
	eq(apps.network, "Network")
	table.insert(queue, { kind = "focus", app = "0badfeed" })
	HOST.wait(0.1)
	answer("social.feed", { posts = { post(50) } })
	eq(#lists.network, 2, "read again on the tile")
	HOST.server("xel:client:unload")
	eq(apps.network, nil)
end)

case("no answer about the phone: asked for again, until there is one", function()
	load("A3")
	local before = times("state")
	refuse("state", "failed")
	HOST.wait(5.1)
	eq(times("state"), before + 1) eq(apps.network, nil)
	answer("state", state())
	eq(apps.network, "Network")
	HOST.wait(11)
	eq(times("state"), before + 1, "and no more")
	HOST.server("xel:client:unload")
end)

case("the phone's own screens come later than the answer", function()
	there = false
	load("A4")
	answer("state", state())
	eq(apps.network, nil)
	there = true
	HOST.wait(1.1)
	eq(apps.network, "Network")
	HOST.server("xel:client:unload")
end)

case("a server without the network has no tile of it", function()
	load("A5")
	answer("state", state({ network = false }))
	eq(apps.network, nil)
end)

HOST.print(`\n{passed} passed, {failed} failed`)
