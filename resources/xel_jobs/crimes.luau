-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Crimes the game's own people see. The game decides who saw it and whether they call: not everybody does, and whoever
-- stops the one calling stops the call. The player's game says so (client_crimes.luau), and only a word: where it was is
-- what this server saw. The police on duty get an alert; with nobody on duty, nothing.

local say = Jobs.say
local rule = Config.dispatch.crimes

local CALL = 120 -- seconds a call may take, from the crime to the police
local began = {} -- source -> {x, y, z, at}: where they were when somebody began to call

local function place(source: number)
	local p = player(source)
	return p and p.pos and { x = p.pos.x, y = p.pos.y, z = p.pos.z, at = now() } or nil
end

net.on("xel_jobs:crime", function(source, stage)
	local p = XEL.getPlayer(source)
	if not rule.on or not p or not p.job then
		return
	end
	if stage == "calling" then
		-- The first one: a second witness calls about the same crime.
		local b = began[source]
		if not b or now() - b.at > CALL then
			began[source] = place(source)
		end
		return
	elseif stage == "stopped" then
		began[source] = nil
		return
	elseif stage ~= "reported" and not (stage == "heard" and rule.heard) then
		return
	end
	local b = began[source]
	began[source] = nil
	local at = b and now() - b.at <= CALL and b or place(source)
	if not at or (p.job.type == "law" and p.job.onDuty) or not XEL.cooldown(source, "crime", rule.pause) then
		return
	end
	-- The alarm of a hold-up, or another witness, has told them already.
	if Jobs.alertNear(at.x, at.y, rule.apart) then
		return
	end
	-- Not to the metre: a witness says about where.
	local a, d = math.random() * 2 * math.pi, math.random() * rule.radius / 2
	Jobs.alert({
		x = at.x + math.cos(a) * d, y = at.y + math.sin(a) * d, z = at.z,
		place = say("crimePlace"),
		text = say(if stage == "heard" then "crimeHeard" else "crimeSeen"),
		label = say("crimeLabel"),
		icon = rule.icon, colour = rule.colour, radius = rule.radius, seconds = rule.seconds,
		jobs = rule.jobs,
	})
end)

-- Their game asks as it starts: does the game's own star stay, and is anybody listening for crimes?
net.limit("xel_jobs:stars", 5, 5000)
net.on("xel_jobs:stars", function(source)
	net.emit(source, "xel_jobs:stars", rule.stars == true, rule.on == true)
end)

on("player_left", function(p)
	began[type(p) == "table" and p.id or p] = nil
end)
