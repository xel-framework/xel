-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Ambulance work: getting people back on their feet, and treating wounds.
-- The command is /rescue because /revive is the staff's, in the core.

local say = Jobs.say
local MEDICAL = "medical" -- job type

-- The first item of the list they carry; tells them what they need when there is none.
local function tool_of(medic, rule)
	local names = {}
	for _, tool in rule.items do
		if medic:hasItem(tool.name) then
			return tool
		end
		table.insert(names, Jobs.item(tool.name))
	end
	medic:notify(say("needItem", { items = table.concat(names, " / ") }), "error")
	return nil
end

-- `down`: for someone who is down (revive), or for someone standing (heal).
function Jobs.care(medic, patient, rule, down: boolean)
	local name = patient.fullname
	local function allowed(): boolean
		if not Jobs.can(medic, MEDICAL, rule.grade, patient) then
			return false
		end
		if (patient.metadata.isDead == true) ~= down then
			medic:notify(say(down and "notDown" or "isDown", { name = name }), "warning")
			return false
		end
		return true
	end
	if not allowed() or not tool_of(medic, rule) then
		return
	end

	local alone = Jobs.once("care:" .. patient.citizenid, function()
		if patient ~= medic then
			patient:notify(say("beingHelped", { name = medic.fullname }), "info")
		end
		if not medic:progress({ label = say(down and "rescuing" or "treating", { name = name }), ms = rule.ms }) then
			return medic:notify(say("stopped"), "warning")
		end
		if not allowed() then
			return
		end
		local tool = tool_of(medic, rule)
		if not tool then
			return
		end
		-- The item first, then the care; the item comes back if the care didn't happen.
		local ok, reason
		if not tool.keep then
			ok, reason = medic:removeItem(tool.name, 1)
			if not ok then
				return medic:notify(Jobs.why(reason), "error")
			end
		end
		if down then
			ok, reason = patient:revive()
		else
			ok, reason = patient:heal()
		end
		if not ok then
			if not tool.keep then
				XEL.call("item.giveBack", medic.citizenid, tool.name, 1)
			end
			return medic:notify(Jobs.why(reason), "error")
		end
		medic:notify(say(down and "rescued" or "treated", { name = name }), "success")
	end)
	if not alone then
		medic:notify(say("somebodyElse"), "warning")
	end
end

local function rescue(medic, patient)
	if not patient then
		-- Nobody named: the closest person who is down.
		local least = math.huge
		for _, p in XEL.nearbyPlayers(medic.source, Config.reach) do
			local d = XEL.distance(medic:position(), p:position())
			if p.metadata.isDead and d < least then
				patient, least = p, d
			end
		end
	end
	if not patient then
		return medic:notify(say("nobodyDown"), "warning")
	end
	Jobs.care(medic, patient, Config.rescue, true)
end
Jobs.rescue = rescue

XEL.registerCommand("rescue", {
	help = function() return say("helpRescue") end,
	playersOnly = true,
	args = { { name = "player", type = "player", optional = true } },
}, function(ctx, args)
	rescue(ctx.player, args.player)
end)

XEL.registerCommand("treat", {
	help = function() return say("helpTreat") end,
	playersOnly = true,
	args = { { name = "player", type = "player" } },
}, function(ctx, args)
	Jobs.care(ctx.player, args.player, Config.treat, false)
end)

-- Using a defibrillator from one's pockets does the same as /rescue.
XEL.registerUsableItem("defib", function(medic)
	rescue(medic, nil)
end)
