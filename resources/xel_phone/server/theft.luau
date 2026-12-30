-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Taking a phone or a SIM card off somebody who can't stop it, as xel_bag does with a bag: hands up, tied up, cuffed or
-- down, close by, one thing at a time, out of their pockets or the bag they carry. Nothing else is shown or can be taken.

local platform_player, say = player, Phone.say
local RULES = Config.theft

local function takes(name: string): boolean
	return (RULES.phones and Config.phones[name] ~= nil) or (RULES.sims and name == Config.sim.item)
end

-- Where they stand on their feet, or nil.
local function stands(p)
	local at = p.source and platform_player(p.source)
	return at and at.pos and type(at.car) ~= "table" and at or nil
end

local function helpless(p): boolean
	if p.metadata.isDead or p.metadata.cuffed then
		return true
	end
	local there, gesture = pcall(call, "xel_emotes", "gesture", p.source) -- a server may be without it
	return there and type(gesture) == "string" and gesture:sub(1, 7) == "handsup"
end

local function can(thief, victim, reach: number): boolean
	if not Phone.able(thief) or not victim:isStillHere() then
		return false
	end
	local a, b = stands(thief), stands(victim)
	return a ~= nil and b ~= nil and a.zone == b.zone and XEL.distance(a.pos, b.pos) <= reach and helpless(victim)
end

local function loot(victim)
	local list = {}
	for _, item in victim:getItems() or {} do
		if takes(item.name) then
			table.insert(list, item)
		end
	end
	return list
end

local function called(item): string
	local def = XEL.shared.items[item.name]
	return item.metadata and item.metadata.label or def and def.label or item.name
end

local function take(thief, victim)
	if not XEL.cooldown(thief.source, "theft", RULES.pause) then
		return thief:notify(Phone.why("slow_down"), "warning")
	end
	victim:notify(say("theftWarned", { name = thief.fullname }), "warning")
	local done = thief:progress({
		label = say("theftTaking"),
		ms = RULES.ms,
		cancel = true,
		stop = function()
			return not can(thief, victim, RULES.reach + 0.8)
		end,
	})
	if not done or not can(thief, victim, RULES.reach + 0.8) then
		return thief:isStillHere() and thief:notify(say("theftStopped"), "warning")
	end
	local list = loot(victim)
	if #list == 0 then
		return thief:notify(say("theftNothing"), "warning")
	end
	local item = list[1]
	if #list > 1 then
		local rows = {}
		for i, one in list do
			rows[i] = { label = called(one), value = i }
		end
		item = list[thief:menu({ title = say("theftTitle"), items = rows, game = true }) or 0]
		if not item then
			return
		end
	end
	if not can(thief, victim, RULES.reach + 0.8) then
		return thief:isStillHere() and thief:notify(say("theftStopped"), "warning")
	end
	-- That very one: they may have two, and it may have moved meanwhile.
	local ok, why = XEL.call("item.transfer", victim.citizenid, thief.citizenid, item.name, 1, { slot = item.slot, metadata = item.metadata or {}, inBag = item.inBag })
	if not ok then
		return thief:notify(Phone.why(why or "failed"), "error")
	end
	thief:notify(say("theftTaken", { item = called(item) }), "success")
	victim:notify(say("theftLost", { name = thief.fullname, item = called(item) }), "error")
	print(`{thief.fullname} (#{thief.source}) took {item.name} from {victim.fullname} (#{victim.source})`)
end

if RULES.enabled and (RULES.phones or RULES.sims) then
	XEL.registerAction("steal", {
		label = function() return say("theft") end,
		description = function() return say("theftAbout") end,
		icon = "phone",
		everyone = true,
		target = "player",
		when = "afoot",
		nearest = false,
		reach = RULES.reach,
		order = 55,
	}, function(thief, target)
		if not Phone.able(thief) then
			return
		end
		local victim = target or XEL.nearestPlayer(thief.source, RULES.reach + 0.5, helpless)
		if not victim or victim == thief or not can(thief, victim, RULES.reach + 0.5) then
			return thief:notify(say("theftNobody"), "warning")
		end
		XEL.once("theft:" .. victim.citizenid, function()
			take(thief, victim)
		end)
	end)
end
