-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own buttons on passers-by (client/passers.luau): never on anyone else. Run by client.test.mjs with `peds.focus` in the
-- platform, and with OLD, without it.

local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    " .. name) else failed += 1 HOST.print("FAIL  " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

local seen, held = nil, "5595784f"
local blocked = {}
input = input or {}
input.block = function(control, on_, claim)
	if claim == "passers" then
		blocked[control] = on_ or nil
	end
	return true
end
weapon = weapon or {}
weapon.current = function() return held end
peds = peds or {}
peds.focus = if OLD then nil else function() return seen end

local WORDS = { "INPUT_INTERACT_LOCKON_POS", "INPUT_INTERACT_LOCKON_NEG", "INPUT_INTERACT_LOCKON_NEG_ALTERNATE" }
local function open(who): boolean
	seen = who
	emit("tick")
	local free = 0
	for _, control in WORDS do
		if not blocked[control] then free += 1 end
	end
	for _, control in { "INPUT_INTERACT_LOCKON_Y", "INPUT_INTERACT_LOCKON_A", "INPUT_INTERACT_LOCKON_VEH" } do
		eq(blocked[control], true, control)
	end
	assert(free == 0 or free == #WORDS, "all or none")
	return free > 0
end

local ME = {
	source = 7, citizenid = "ABCD2345", fullname = "Ann Moss", group = "user",
	job = { name = "none", label = "None", onDuty = false, grade = { level = 0, label = "g" } },
	gang = { name = "none", label = "None", grade = { level = 0, label = "None" } },
	money = { cash = 10, bank = 20, dirty = 0 }, metadata = { hunger = 80, thirst = 50 }, items = {},
}
local PASSER = { kind = "person", model = "1", dead = false }

LOAD()
emit("resource_started", "xel_core")
case("before there is a character: kept from the game", function()
	eq(open(PASSER), false)
end)
HOST.server("xel:client:init", { locale = {}, currency = "$", keys = { inventory = "f2", interact = "e", hud = "z", cancel = "x" }, pad = {}, theme = {}, death = true, blips = { enabled = true, max = 3 }, interaction = "native", passers = true })
HOST.server("xel:client:load", ME, { jobs = {}, gangs = {}, items = {}, groups = {}, config = { currency = "$" } })

if OLD then
	case("a platform that can't say who it is: on nobody", function()
		eq(open(PASSER), false)
	end)
else
	case("on a passer-by, and on nobody else", function()
		eq(open(nil), false, "nobody") eq(open(PASSER), true, "a passer-by")
		eq(open({ kind = "player", player = 9, dead = false }), false, "a player, right after")
		eq(open({ kind = "person", dead = true }), false, "dead") eq(open({ kind = "placed", dead = false }), false, "one of the server's")
		eq(open(PASSER), true, "again")
		eq(open({ kind = "animal", dead = false }), true, "a dog")
	end)
	case("not with a weapon, in handcuffs, or switched off", function()
		held = "362c337e" eq(open(PASSER), false, "a gun") held = "5595784f"
		XEL.player.metadata.cuffed = true eq(open(PASSER), false, "cuffed") XEL.player.metadata.cuffed = nil
		Page.settings.passers = false eq(open(PASSER), false, "off") Page.settings.passers = true
		eq(open(PASSER), true, "back")
		HOST.server("xel:client:unload") eq(open(PASSER), false, "no character")
	end)
end

HOST.print(`{passed} passed, {failed} failed`)
