-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_phone: no phone on them, no phone in the hand.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    no phone: " .. name) else failed += 1 HOST.print("FAIL  no phone: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
local menu, held, apps = false, -1, {}
function call(who, what) if who == "xel_core" and what == "menuOpen" then return menu end return nil end
me = function() return { id = 7 } end
players = function() return {} end
ui.prompt = function() end
ui.prompt_pressed = function() return false end
text = { set = function() return true end }
local health, lowest = 200, 200
ped = { health = function() return health end, set_health = function(n) health = n lowest = math.min(lowest, n) end, aiming = function() return false end }
phone = {
	available = function() return true end, state = function() return held, "home" end,
	app_add = function(name) apps[name] = true return string.format("%08x", #name * 7 + name:byte(5)) end, app_remove = function(name) apps[name] = nil return true end,
	app_icon = function() end, capture = function() return true end, screen_rows = function() end, screen_texts = function() end, screen_list = function() end,
	picture = function() return "00112233445566aa" end, picture_drop = function() return true end, hide = function() return true end,
	screen_messages = function() end, screen_feed = function() end, screen_gallery = function() end, notices = function() end, events = function() return {} end,
}

LOAD()
emit("resource_started", "xel_phone")
local SHARED = { config = { interaction = "native", locale = "en", currency = "$" }, jobs = {}, gangs = {}, items = {}, groups = {} }
local function load(id)
	HOST.server("xel:client:load", { source = 7, citizenid = id, job = { name = "unemployed", onDuty = false, grade = { level = 0 } }, items = {}, money = { bank = 1, cash = 1, dirty = 0 }, metadata = {} }, SHARED)
end
local function reply(resource, ...)
	for i = #HOST.sent, 1, -1 do
		local s = HOST.sent[i]
		if s.name == "xel:cb:" .. resource then return HOST.server("xel:cbr:" .. resource, s.args[1], true, ...) end
	end
	error("not asked: " .. resource)
end
local told = {}
XEL.notify = function(words) table.insert(told, words) end
local function state(has) HOST.server("xel_phone:state", { phone = has, number = has and "512-0001" or nil, holder = has, words = {} }) end
local function up(pad) told = {} HOST.wait(4.1) if pad then HOST.pad = "up" HOST.wait(0.02) HOST.pad = nil else HOST.press("up") end return told[1] end

case("the key does nothing before the server has said that they have one", function()
	eq(HOST.blocked.INPUT_PHONE, true, "as the script starts, or starts again") eq(up(), nil, "nobody is there yet")
	load("A1") eq(up(), "One moment...")
	HOST.server("xel_phone:state", "rubbish") eq(HOST.blocked.INPUT_PHONE, true)
end)

case("without one it is said why, not at every press, and not to somebody in a menu", function()
	state(false) eq(HOST.blocked.INPUT_PHONE, true)
	eq(up(), "You have no phone on you.") HOST.press("up") eq(#told, 1) eq(up(true), "You have no phone on you.", "on a controller")
	menu = true eq(up(), nil) menu = false HOST.busy = true eq(up(), nil) HOST.busy = nil
	HOST.wait(3) eq(next(apps), nil, "nor an app")
end)

case("with one it comes out, with its apps", function()
	state(true) HOST.wait(0.1)
	eq(HOST.blocked.INPUT_PHONE, nil) eq(up(), nil) eq(apps.messages, true)
	HOST.wait(2.1) reply("xel_taxi", { name = "Taxi" }) eq(apps.xel_taxi, true)
end)

case("it goes while it is in the hand: said at once, nothing in it can be chosen, only going back", function()
	held = 9 HOST.wait(0.1) told = {}
	state(false) eq(told[1], "You have no phone on you.") eq(next(apps), nil)
	eq(HOST.blocked.INPUT_PHONE, true) eq(HOST.blocked.INPUT_GAME_MENU_ACCEPT, true) eq(HOST.blocked.INPUT_GAME_MENU_CANCEL, nil)
	HOST.wait(0.1) eq(lowest, 199, "a scratch: the game puts it away") held = -1 HOST.wait(1) eq(health, 200, "given back")
	eq(HOST.blocked.INPUT_GAME_MENU_ACCEPT, nil, "for everything else")
	HOST.wait(5) eq(lowest, 199, "once") health, lowest = 8, 8 held = 9 HOST.wait(3) eq(lowest, 8, "never from who has few") health, held = 200, -1
	state(true) HOST.wait(0.1) eq(HOST.blocked.INPUT_PHONE, nil, "another one") eq(apps.messages, true)
end)

case("another character: not before the server has said it of them", function()
	HOST.server("xel:client:unload") HOST.wait(0.1) eq(HOST.blocked.INPUT_PHONE, true)
	load("B2") HOST.wait(0.1) eq(HOST.blocked.INPUT_PHONE, true) state(true) HOST.wait(0.1) eq(HOST.blocked.INPUT_PHONE, nil)
end)

HOST.print(`\n{passed} passed, {failed} failed`)
