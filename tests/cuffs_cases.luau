-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_jobs in the game of someone in handcuffs: what is kept from the game, and the poses.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    cuffs: " .. name) else failed += 1 HOST.print("FAIL  cuffs: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

-- Build 196 keeps 16 actions a resource from the game, and raises past it. `HOST.claims`: what each block was asked by.
local LIMIT = OLD and 16 or 40
HOST.claims = {}
input.block = function(control, v, claim)
	if v and not HOST.blocked[control] then
		local n = 0
		for _ in HOST.blocked do n += 1 end
		if n >= LIMIT then error("at most " .. LIMIT .. " blocks") end
	end
	HOST.blocked[control] = v or nil
	HOST.claims[control] = v and claim or nil
	return true
end
-- After p11.201 only: the game's own interactions, 32 ids a resource (here 3 a preset).
HOST.actions_kept = {}
if not OLD then
	interaction = { block = function(name, v, opts)
		assert(type(opts) == "table" and opts.claim == "cuffs", "no claim")
		if v and not HOST.actions_kept[name] then
			local n = 0
			for _ in HOST.actions_kept do n += 3 end
			if n + 3 > 32 then error("at most 32 actions") end
		end
		HOST.actions_kept[name] = v or nil
		return true
	end }
	anim.is = function(dict, clip)
		return HOST.anim and HOST.anim.dict == dict and HOST.anim.clip == clip and "playing" or nil
	end
end
anim.stop = function(_, dict, clip)
	if HOST.anim and (dict == nil or (HOST.anim.dict == dict and HOST.anim.clip == clip)) then HOST.anim = nil return true end
	return false
end

-- After build 198 only: the game's own stance. `HOST.stance`: whether it was asked, `HOST.stances`: how often.
HOST.stance, HOST.stances = false, 0
if not OLD then
	ped = ped or {}
	ped.cuff = function(v)
		assert(type(v) == "boolean")
		HOST.stance, HOST.stances = v, HOST.stances + 1
	end
end

LOAD()
emit("resource_started", "xel_jobs")
eq(HOST.count("xel_jobs:cuffsAsk"), 1, "asked the server for the settings")

local POSE = { dict = "gameplay@interaction_ped@surrender@idle", clip = "idle" }
HOST.server("xel:client:load", { source = 7, citizenid = "A", sex = "m", job = { name = "unemployed", onDuty = false }, items = {}, money = {}, metadata = {} }, { items = {} })
local function cuffed(v, dead)
	local metadata = table.clone(XEL.player.metadata) metadata.cuffed = v metadata.isDead = dead
	HOST.server("xel:client:update", "metadata", metadata)
end
local function settings(freeze, pose, game, server)
	HOST.server("xel_jobs:cuffs", { freeze = freeze, pose = pose, game = game, server = server })
end

case("in handcuffs: fists, grabbing, the game's actions on people and things, the wheel and getting out are kept", function()
	settings(true, false)
	cuffed(true)
	for _, control in { "INPUT_VEH_EXIT", "INPUT_MELEE_ATTACK_LIGHT", "INPUT_MELEE_ATTACK_HEAVY", "INPUT_MELEE_BLOCK", "INPUT_INTERACT_LOCKON",
		"INPUT_INTERACT_LOCKON_NEG", "INPUT_PICKUP", "INPUT_CONTEXT_A", "INPUT_SELECT_NEXT_WHEEL", "INPUT_SPRINT" } do
		eq(HOST.blocked[control], true, control)
		eq(HOST.claims[control], "cuffs", control .. "'s claim")
	end
	if not OLD then
		for _, action in { "restrain", "lift", "hold_hands", "rob", "hand_over_weapon", "pickup", "loot", "pick_lock", "clone_key", "trunk" } do
			eq(HOST.actions_kept[action], true, action)
		end
		eq(HOST.actions_kept.talk, nil, "talking to people is kept")
	end
	cuffed(nil)
	eq(next(HOST.blocked), nil, "a control kept once free")
	eq(next(HOST.actions_kept), nil, "an action kept once free")
	cuffed("rope")
	eq(HOST.blocked.INPUT_MELEE_ATTACK_LIGHT, true, "tied up and free to punch")
	cuffed(false)
	eq(next(HOST.blocked), nil)
end)

case("past the platform's limit of blocks, the first of the list are kept and nothing breaks", function()
	-- Others of this resource took most of them already.
	for i = 1, LIMIT - 4 do HOST.blocked["OTHER_" .. i] = true end
	cuffed(true)
	eq(HOST.blocked.INPUT_VEH_EXIT, true, "getting out") eq(HOST.blocked.INPUT_MELEE_ATTACK_LIGHT, true, "fists")
	eq(HOST.blocked.INPUT_MELEE_BLOCK, true, "the block")
	eq(HOST.blocked.INPUT_SPRINT, nil, "past the limit")
	cuffed(nil)
	eq(HOST.blocked.INPUT_VEH_EXIT, nil, "getting out, once free")
	for i = 1, LIMIT - 4 do HOST.blocked["OTHER_" .. i] = nil end
	eq(next(HOST.blocked), nil)
end)

case("handcuffed at the wheel: taken out by the game, and the engine is held off until then, never started", function()
	local function frames(n) for _ = 1, n do HOST.frame() end return table.concat(HOST.engine, " ") end
	settings(true, false)
	HOST.wheel = true
	table.clear(HOST.engine)
	eq(frames(2), "", "asked of someone free")
	HOST.left = 0
	cuffed(true) table.clear(HOST.engine)
	eq(frames(3), "false false false", "held on every frame")
	HOST.wait(10)
	eq(HOST.left, 1, "asked to get out") -- once: the game brakes first
	HOST.wait(11)
	eq(HOST.left, 2, "asked again when they are still in")
	-- Out, and at the wheel of another car at once: asked at once. Refused: again soon.
	HOST.wheel = false frames(1)
	HOST.wheel, HOST.leaves, HOST.left = true, false, 0
	frames(1) eq(HOST.left, 1, "asked in the next car")
	HOST.wait(2.2) eq(HOST.left, 2, "asked again when refused")
	HOST.leaves = true
	cuffed(nil) table.clear(HOST.engine)
	eq(frames(3), "nil", "let go once")
	-- In a passenger's seat there is nothing to let go of; with cuffs.freeze off nothing is held.
	HOST.wheel, HOST.left = false, 0
	cuffed(true) HOST.wait(3.1) frames(2) cuffed(nil) table.clear(HOST.engine)
	eq(frames(2), "", "let go of a hold never had")
	eq(HOST.left, 0, "a passenger taken out")
	HOST.wheel = true
	settings(false, false)
	cuffed(true) table.clear(HOST.engine)
	eq(frames(2), "", "held with cuffs.freeze off")
	eq(HOST.left, 0, "taken out with cuffs.freeze off")
	cuffed(nil)
	settings(true, false)
	HOST.wheel = false
end)

case("cuffs.freeze false: only getting out of a vehicle, as before", function()
	settings(false, false)
	cuffed(true)
	eq(HOST.blocked.INPUT_VEH_EXIT, true, "getting out")
	eq(HOST.blocked.INPUT_MELEE_ATTACK_LIGHT, nil, "fists")
	eq(next(HOST.actions_kept), nil, "actions")
	settings(true, false)
	eq(HOST.blocked.INPUT_MELEE_ATTACK_LIGHT, true, "fists, once the server says")
	cuffed(nil)
	eq(next(HOST.blocked), nil)
end)

case("the pose in handcuffs: on foot, held, again after something ended it, and gone with them", function()
	settings(true, POSE)
	HOST.anim = nil
	cuffed(true)
	eq(HOST.anim and HOST.anim.dict, POSE.dict, "the pose") eq(HOST.anim.clip, "idle")
	eq(HOST.anim.how.mode, "loop") eq(HOST.anim.how.cancel_on_move, nil, "walking ends it")
	HOST.anim = nil -- a move of the game, another resource's clip
	HOST.wait(1.2)
	eq(HOST.anim and HOST.anim.dict, POSE.dict, "the pose again")
	HOST.car = { model = "3d45e1e69ec09232" }
	HOST.wait(1.2)
	eq(HOST.anim, nil, "posing in a car")
	HOST.car = nil
	HOST.wait(1.2)
	eq(HOST.anim and HOST.anim.dict, POSE.dict, "out of the car")
	cuffed(true, true)
	eq(HOST.anim, nil, "posing on the ground")
	cuffed(true, false)
	eq(HOST.anim and HOST.anim.dict, POSE.dict, "up again")
	cuffed(nil)
	eq(HOST.anim, nil, "free and still posing")
end)

case("over somebody's shoulder (xel_carry): their pose is that one's, and this one is back once put down", function()
	settings(true, POSE)
	cuffed(true)
	eq(HOST.anim and HOST.anim.dict, POSE.dict, "the pose")
	local before, over = call, true
	call = function(to, name, ...)
		if to == "xel_carry" and name == "carried" then
			return over
		end
		return before(to, name, ...)
	end
	HOST.wait(1.2)
	eq(HOST.anim, nil, "posing over a shoulder")
	over = false
	HOST.wait(1.2)
	eq(HOST.anim and HOST.anim.dict, POSE.dict, "put down")
	call = before
	cuffed(nil)
	eq(HOST.anim, nil, "free and still posing")
end)

case("the game's own stance where the platform has it, instead of the pose; the pose on an older one", function()
	HOST.stances = 0
	settings(true, POSE, true)
	cuffed(true)
	if OLD then
		eq(HOST.stances, 0, "asked for a function that isn't there")
		eq(HOST.anim and HOST.anim.dict, POSE.dict, "the pose on an older build")
	else
		eq(HOST.stance, true, "the game's stance") eq(HOST.anim, nil, "and the pose with it")
		HOST.car = { model = "3d45e1e69ec09232" }
		HOST.wait(2.2)
		HOST.car = nil
		eq(HOST.stance, true, "let go in a car") eq(HOST.stances, 1, "asked more than once")
		settings(true, POSE, false) -- the server changes its mind
		eq(HOST.stance, false, "off, and still in it") eq(HOST.anim and HOST.anim.dict, POSE.dict, "the pose instead")
		settings(true, POSE, true)
		eq(HOST.stance, true) eq(HOST.anim, nil, "both")
	end
	cuffed(nil)
	eq(HOST.stance, false, "free and still in it") eq(HOST.anim, nil, "free and still posing")
end)

case("put on by the server: nothing is asked of the game here, and no pose over it", function()
	HOST.stances, HOST.stance = 0, false
	settings(true, POSE, true, true)
	cuffed(true)
	HOST.wait(2.2)
	eq(HOST.stances, 0, "asked here as well as by the server")
	-- A game from before the game's own stance passes the server's over too: the pose there.
	eq(HOST.anim and HOST.anim.dict, OLD and POSE.dict or nil, "the pose")
	eq(HOST.blocked.INPUT_MELEE_ATTACK_LIGHT, true, "fists")
	if not OLD then
		-- The server stops doing it, and does it again: only ever one of the two.
		settings(true, POSE, true, false)
		eq(HOST.stance, true, "nobody has them in it")
		settings(true, POSE, true, true)
		eq(HOST.stance, false, "ours still on under the server's") eq(HOST.anim, nil, "the pose instead")
	end
	cuffed(nil)
	eq(HOST.stance, false) eq(HOST.anim, nil, "free and still posing")
	settings(true, POSE, false, true) -- the config wants the pose
	cuffed(true)
	eq(HOST.anim and HOST.anim.dict, POSE.dict, "the pose the config asks for")
	cuffed(nil)
end)

case("another resource's clip is never stopped, and no pose without one", function()
	HOST.anim = { dict = "other", clip = "dance" }
	cuffed(nil)
	eq(HOST.anim.dict, "other")
	settings(true, false)
	cuffed(true)
	HOST.wait(1.2)
	eq(HOST.anim.dict, "other", "a pose though the server has none")
	cuffed(nil)
	settings(true, { dict = 5, clip = "x" })
	cuffed(true)
	eq(HOST.anim.dict, "other", "a bad pose played")
	cuffed(nil)
	HOST.anim = nil
end)

case("{sex} in the pose's name", function()
	settings(true, { dict = "ambient@scenarios@stand@wait@{sex}_a@average@base", clip = "base" })
	XEL.player.sex = "f"
	cuffed(true)
	eq(HOST.anim and HOST.anim.dict, "ambient@scenarios@stand@wait@female_a@average@base")
	cuffed(nil)
	XEL.player.sex = "m"
	eq(HOST.anim, nil)
end)

case("the officer's gesture: for a while, ended by walking; nothing for a bad one, or in handcuffs", function()
	HOST.anim = nil
	HOST.server("xel_jobs:gesture", { dict = "ambient@scenarios@stand@inspect@{sex}_a@average@base", clip = "base", ms = 2500 })
	eq(HOST.anim and HOST.anim.dict, "ambient@scenarios@stand@inspect@male_a@average@base")
	eq(HOST.anim.how.duration, 2500) eq(HOST.anim.how.cancel_on_move, true)
	HOST.anim = nil
	for _, bad in { "x", { dict = "a" }, { dict = string.rep("a", 300), clip = "b" }, { dict = "a", clip = {} } } do
		HOST.server("xel_jobs:gesture", bad)
	end
	eq(HOST.anim, nil, "a bad gesture played")
	HOST.server("xel_jobs:gesture", { dict = "a", clip = "b", ms = -5 })
	eq(HOST.anim and HOST.anim.how.duration, 1, "a duration out of bounds")
	HOST.anim = nil
	settings(true, false)
	cuffed(true)
	HOST.server("xel_jobs:gesture", { dict = "a", clip = "b", ms = 2000 })
	eq(HOST.anim, nil, "a gesture in handcuffs")
	cuffed(nil)
end)

HOST.print(`\n{passed} passed, {failed} failed`)
