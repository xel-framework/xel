-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The native front end of job actions (client/interaction.luau), with a stand-in for the platform's `target` (the
-- build after 196). Run three times by client.test.mjs: TARGET with Config.interaction = "native", TARGET with
-- MENUS ("menus"), and neither: build 196, which has no `target` at all.

local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    " .. name) else failed += 1 HOST.print("FAIL  " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

-- The platform's id -> what was added, as the game would keep it.
HOST.targets, HOST.target_n = {}, 0
if TARGET then
	target = {
		add = function(def)
			assert(type(def.label) == "string" and #def.label >= 1 and #def.label <= 60, "label")
			assert(def.distance == nil or (def.distance >= 0.5 and def.distance <= 10), "distance")
			assert(({ player = true, car = true, npc = true, model = true, zone = true })[def.kind], "kind " .. tostring(def.kind))
			HOST.target_n += 1
			HOST.targets[HOST.target_n] = def
			return HOST.target_n
		end,
		remove = function(id)
			local was = HOST.targets[id] ~= nil
			HOST.targets[id] = nil
			return was
		end,
		with_aim = function(on_, kinds) HOST.aim, HOST.aimed = on_, kinds return true end,
	}
end

-- The labels on the game's targeting now, sorted.
local function shown(): string
	local list = {}
	for _, def in HOST.targets do
		table.insert(list, def.label)
	end
	table.sort(list)
	return table.concat(list, ",")
end
local function id_of(label: string): number?
	for id, def in HOST.targets do
		if def.label == label then return id end
	end
	return nil
end

local function job(name, kind, level, on_duty)
	return { name = name, label = name, type = kind, onDuty = on_duty, grade = { level = level, label = "g" } }
end
local ME = {
	source = 7, citizenid = "ABCD2345", fullname = "Ann Moss", group = "user", job = job("police", "law", 1, true),
	gang = { name = "none", label = "None", grade = { level = 0, label = "None" } },
	money = { cash = 10, bank = 20, dirty = 0 }, metadata = { hunger = 80, thirst = 50 }, items = {},
}
local LIST = {
	{ id = "xel_jobs/cuff", label = "Handcuff", kind = "player", types = { "law" }, jobs = {}, grade = 0, reach = 3 },
	{ id = "xel_jobs/licence", label = "Licences", kind = "player", types = { "law" }, jobs = {}, grade = 2, reach = 3 },
	{ id = "xel_jobs/treat", label = "Treat wounds", kind = "player", types = { "medical" }, jobs = {}, grade = 0, reach = 3 },
	{ id = "x/atm", label = "Check the ATM", kind = "model", model = "12a9c71ef5a236f6", jobs = { "police" }, types = {}, grade = 0, reach = 2 },
	{ id = "x/yard", label = "Count the cars", kind = "zone", zone = { x = 1, y = 2, z = 3, radius = 10 }, jobs = { "cardealer" }, types = {}, grade = 0, reach = 2 },
	{ id = "x/self", label = "Never shown", kind = "self", jobs = { "police" }, types = {}, grade = 0, reach = 3 },
}

-- The answers of target_check, which the stand-in's emit doesn't give back.
local checks = {}
local real_on = on
function on(name, fn)
	if name == "target_check" then table.insert(checks, fn) end
	real_on(name, fn)
end
local function check(id, what): boolean
	for _, fn in checks do
		if fn(id, what) == false then return false end
	end
	return true
end

LOAD()
emit("resource_started", "xel_core")
HOST.server("xel:client:init", { locale = {}, currency = "$", keys = { inventory = "f2", interact = "e", hud = "z", cancel = "x" }, pad = {}, theme = {}, death = true, blips = { enabled = true, max = 3 }, interaction = MENUS and "menus" or "native", aim = not MENUS })
HOST.server("xel:client:load", ME, { jobs = {}, gangs = {}, items = {}, groups = {}, config = { currency = "$" } })
HOST.server("xel:client:actions", LIST)

if TARGET and not MENUS then
	case("on the game's targeting: the actions of my job and grade, on duty, nothing done to nobody", function()
		eq(shown(), "Check the ATM,Handcuff", "shown")
		eq(HOST.targets[id_of("Handcuff")].kind, "player", "kind")
		eq(HOST.targets[id_of("Handcuff")].distance, 3, "reach")
		eq(HOST.targets[id_of("Check the ATM")].model, "12a9c71ef5a236f6", "model")
	end)

	case("aiming: the mouse's button is the key on the server's people alone", function()
		eq(HOST.aim, true, "with a character")
		eq(table.concat(HOST.aimed, ","), "npc", "players keep the game's button, things the key")
		local list = table.clone(LIST)
		table.insert(list, { id = "t:talk", label = "Talk", kind = "npc", npc = 4, everyone = true, reach = 3 })
		ui.prompt = ui.prompt or function() end
		Page.settings.people, Page.settings.gameMenus = true, true
		HOST.server("xel:client:actions", list)
		eq(shown(), "Check the ATM,Talk", "no line on players")
		local id = id_of("Talk")
		eq(HOST.targets[id].npc, 4, "on that person")
		emit("target_selected", id, { kind = "npc", npc = 4, x = 1, y = 2, z = 3 })
		eq(HOST.last("xel:target")[1], "t:talk", "the action") eq(HOST.last("xel:target")[2].npc, 4, "on whom")
		HOST.server("xel:client:update", "metadata", { cuffed = true })
		eq(check(id, { kind = "npc", npc = 4 }), false, "in handcuffs")
		HOST.server("xel:client:update", "metadata", { hunger = 80, thirst = 50 })
		Page.settings.aim = false
		HOST.server("xel:client:actions", list)
		eq(HOST.aim, false, "switched off") eq(shown(), "Check the ATM,Talk", "the key still has them")
		Page.settings.people, Page.settings.gameMenus, Page.settings.aim = nil, nil, true
		HOST.server("xel:client:actions", LIST)
		eq(shown(), "Check the ATM,Handcuff", "as before")
	end)

	case("off duty: all of them go; back on duty at a higher grade: those of the grade too", function()
		local mine = table.clone(ME.job)
		mine.onDuty = false
		HOST.server("xel:client:update", "job", mine)
		eq(shown(), "", "off duty")
		HOST.server("xel:client:update", "job", job("police", "law", 2, true))
		eq(shown(), "Check the ATM,Handcuff,Licences", "grade 2")
	end)

	case("another job: the old one's go, the new one's come; a zone keeps its place", function()
		HOST.server("xel:client:update", "job", job("ambulance", "medical", 0, true))
		eq(shown(), "Treat wounds", "ambulance")
		HOST.server("xel:client:update", "job", job("cardealer", nil, 0, true))
		eq(shown(), "Count the cars", "dealer")
		local z = HOST.targets[id_of("Count the cars")].zone
		eq(z.radius, 10, "radius")
		HOST.server("xel:client:update", "job", job("police", "law", 1, true))
		eq(shown(), "Check the ATM,Handcuff", "police again")
	end)

	case("a pick sends which action and what it was on, nothing more", function()
		local before = HOST.count("xel:target")
		emit("target_selected", id_of("Handcuff"), { kind = "player", player = 9, x = 1, y = 2, z = 3, entity = 77, data = { job = "lie" } })
		eq(HOST.count("xel:target"), before + 1, "sent")
		local args = HOST.last("xel:target")
		eq(args[1], "xel_jobs/cuff", "action")
		eq(args[2].kind, "player", "kind")
		eq(args[2].player, 9, "player")
		eq(args[2].x, 1, "x")
		eq(args[2].entity, nil, "a field the server doesn't read")
		eq(args[2].data, nil, "data")
		emit("target_selected", id_of("Check the ATM"), { kind = "model", model = "12a9c71ef5a236f6", x = 5, y = 6, z = 7 })
		eq(HOST.last("xel:target")[1], "x/atm", "model action")
		-- Another resource's action, or one already taken away: not ours to send.
		emit("target_selected", 999, { kind = "player", player = 9 })
		eq(HOST.count("xel:target"), before + 2, "someone else's pick")
	end)

	case("an action of everyone: on every character's targeting, whatever the job and the duty", function()
		local everyone = { id = "x/all", label = "Take the bag", kind = "player", everyone = true, jobs = {}, types = {}, grade = 0, reach = 2 }
		HOST.server("xel:client:actions", { LIST[1], everyone })
		eq(shown(), "Handcuff,Take the bag", "a police officer on duty")
		local off = table.clone(ME.job)
		off.onDuty = false
		HOST.server("xel:client:update", "job", off)
		eq(shown(), "Take the bag", "off duty: only the one of everyone")
		HOST.server("xel:client:update", "job", job("unemployed", nil, 0, true))
		eq(shown(), "Take the bag", "no job")
		HOST.server("xel:client:update", "job", job("police", "law", 1, true))
		HOST.server("xel:client:actions", LIST)
		eq(shown(), "Check the ATM,Handcuff", "back to the list")
	end)

	case("in handcuffs: the list leaves them out; a new list from the server replaces the old one", function()
		local id = id_of("Handcuff")
		HOST.server("xel:client:update", "metadata", { hunger = 80, thirst = 50, cuffed = true })
		eq(check(id, { kind = "player", player = 9 }), false, "shown in handcuffs")
		HOST.server("xel:client:update", "metadata", { hunger = 80, thirst = 50 })
		eq(check(id, { kind = "player", player = 9 }), true, "shown free")
		local relabelled = table.clone(LIST)
		relabelled[1] = table.clone(LIST[1])
		relabelled[1].label = "Cuff"
		HOST.server("xel:client:actions", relabelled)
		eq(shown(), "Check the ATM,Cuff", "after the new list")
		eq(HOST.targets[id], nil, "the old one taken away")
		HOST.server("xel:client:unload")
		eq(shown(), "", "unloaded") eq(HOST.aim, false, "the mouse is the game's again")
	end)
else
	case(MENUS and "Config.interaction = menus: nothing on the game's targeting" or "no targeting in this build: nothing tried, nothing broken", function()
		eq(shown(), "", "shown")
		emit("target_selected", 1, { kind = "player", player = 9 })
		eq(HOST.count("xel:target"), 0, "picks sent")
		HOST.server("xel:client:update", "job", job("police", "law", 2, true))
		eq(shown(), "", "after a change of job")
		for _, n in HOST.notices do
			if tostring(n):match("error") then error(n) end
		end
	end)
end

HOST.print(`{passed} passed, {failed} failed`)
