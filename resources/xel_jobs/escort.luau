-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Leading someone in handcuffs: the officer walks, they follow at their side. The server decides
-- who leads whom and when it ends; it looks twice a second and lets go as soon as it no longer may.
--
-- the platform after build 196 hangs one player on another for every game (attach_player): used when
-- there. On build 196 the led person's own game keeps them a step from the officer by moving them
-- (teleport.to with exact), which the handcuff hold allows: it only keeps the controls from them.

local say = Jobs.say
local record = player -- the platform's player(id): elsewhere `player` is a character
local rule = Config.escort
local LAW = "law"

local native = type(attach_player) == "function" and type(detach_player) == "function"

local led = {} -- citizen id of the one led -> {officer, target, native}
local leading = {} -- citizen id of the officer -> the entry of `led`

local function in_vehicle(p): boolean
	local r = p.source and record(p.source)
	return r ~= nil and type(r.car) == "table"
end

-- Why it has to end now, as a key of Config.text.escortWhy; nil while it may go on.
local function why_not(e): string?
	local officer, target = e.officer, e.target
	if not Jobs.here(target) or not Jobs.here(officer) then
		return "left"
	elseif officer.job.type ~= LAW or not officer.job.onDuty or officer.job.grade.level < rule.grade
		or officer.metadata.isDead or officer.metadata.cuffed
	then
		return "unable"
	elseif not target.metadata.cuffed then
		return "freed"
	elseif target.metadata.isDead then
		return "down"
	elseif in_vehicle(officer) or in_vehicle(target) then
		return "vehicle"
	end
	local a, b = record(officer.source), record(target.source)
	if not a or not b or not a.pos or not b.pos or a.zone ~= b.zone or XEL.distance(a.pos, b.pos) > rule.far then
		return "far"
	end
	return nil
end

-- Ends it in every game. `why`: told to both (a key of escortWhy), or nil to say nothing.
local function stop(e, why: string?)
	if led[e.target.citizenid] ~= e then
		return
	end
	led[e.target.citizenid] = nil
	leading[e.officer.citizenid] = nil
	if e.target.source then
		if e.native then
			pcall(detach_player, e.target.source)
		else
			net.emit(e.target.source, "xel_jobs:escort", 0, nil)
		end
	end
	if why then
		local reason = Jobs.name("escortWhy", why)
		if Jobs.here(e.officer) then
			e.officer:notify(say(why == "stopped" and "escortStopped" or "escortLost", { name = e.target.fullname, why = reason }),
				why == "stopped" and "info" or "warning")
		end
		if Jobs.here(e.target) then
			e.target:notify(say("youReleased", { name = e.officer.fullname }), "info")
		end
	end
end

set_interval(500, function()
	for _, e in table.clone(led) do
		local why = why_not(e)
		if why then
			stop(e, why)
		end
	end
end)

-- The platform let go by itself (apart, a vehicle, a death, a zone): forget it too.
if native then
	on("player_detached", function(id, _, why)
		for _, e in table.clone(led) do
			if e.native and e.target.source == id then
				local known = { apart = "far", vehicle = "vehicle", died = "down", left = "left", zone = "far" }
				stop(e, known[why] or "unable")
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Asking the led person's game, on build 196
---------------------------------------------------------------------------

local answers = {} -- ticket -> {source, said}
local tickets = 0

net.on("xel_jobs:escorting", function(source, ticket, said)
	local a = type(ticket) == "number" and answers[ticket]
	if a and a.source == source and type(said) == "string" then
		a.said = said:sub(1, 40)
	end
end)

-- "ok", "missing" (a game too old to be led) or nil when it didn't answer.
local function ask_game(target, officer): string?
	tickets += 1
	local ticket, a = tickets, { source = target.source, said = nil }
	answers[ticket] = a
	net.emit(target.source, "xel_jobs:escort", ticket, officer.source)
	local till = now() + 3
	while not a.said and now() < till and Jobs.here(target) do
		XEL.wait(100)
	end
	answers[ticket] = nil
	return a.said
end

---------------------------------------------------------------------------
-- What the command, the job menu and any other way in call
---------------------------------------------------------------------------

local function may(officer, target): boolean
	if target == officer then
		officer:notify(say("notYourself"), "error")
		return false
	elseif not Jobs.can(officer, LAW, rule.grade, target) then
		return false
	elseif not target.metadata.cuffed then
		officer:notify(say("cuffsFirst", { name = target.fullname }), "warning")
		return false
	elseif target.metadata.isDead then
		officer:notify(say("escortIsDown", { name = target.fullname }), "warning")
		return false
	elseif in_vehicle(officer) or in_vehicle(target) then
		officer:notify(say("escortOnFoot"), "warning")
		return false
	end
	local mine = leading[officer.citizenid]
	if mine then
		officer:notify(say("escortAlready", { name = mine.target.fullname }), "warning")
		return false
	elseif led[target.citizenid] then
		officer:notify(say("somebodyElse"), "warning")
		return false
	end
	return true
end

-- `officer` starts leading `target`, someone in handcuffs next to them. Every check is here.
function Jobs.escort(officer, target)
	if not may(officer, target) then
		return
	end
	local alone = Jobs.once("escort:" .. target.citizenid, function()
		local e = { officer = officer, target = target, native = native }
		if native then
			local ok, why = attach_player(target.source, officer.source, { mode = "escort" })
			if not ok then
				print(`escort: {why}`)
				return officer:notify(say("escortFailed", { name = target.fullname }), "error")
			end
		else
			local said = ask_game(target, officer)
			-- The world may have changed while their game answered.
			if said ~= "ok" or not Jobs.here(target) or not may(officer, target) then
				if Jobs.here(target) then
					net.emit(target.source, "xel_jobs:escort", 0, nil)
				end
				if said == "missing" then
					officer:notify(say("escortMissing", { name = target.fullname }), "error")
				elseif said ~= "ok" and Jobs.here(target) then
					officer:notify(say("escortFailed", { name = target.fullname }), "error")
				end
				return
			end
		end
		led[target.citizenid], leading[officer.citizenid] = e, e
		officer:notify(say("escorting", { name = target.fullname }), "success")
		target:notify(say("youEscorted", { name = officer.fullname }), "warning")
	end)
	if not alone then
		officer:notify(say("somebodyElse"), "warning")
	end
end

-- The officer lets go of whoever they lead.
function Jobs.stopEscort(officer)
	local e = leading[officer.citizenid]
	if not e then
		return officer:notify(say("escortNone"), "warning")
	end
	stop(e, "stopped")
end

-- Whoever leads `target` lets go, without a word: something else takes them over (a vehicle).
function Jobs.releaseEscort(target)
	local e = led[target.citizenid]
	if e then
		stop(e, nil)
	end
end

-- Who leads `target`, or nil. For other files of this resource.
function Jobs.escortOf(target)
	local e = led[target.citizenid]
	return e and e.officer or nil
end

-- The job menu's line: the nearest one in handcuffs, on foot, not whoever stands nearest.
function Jobs.escortNearest(officer)
	if not Jobs.can(officer, LAW, rule.grade) then
		return
	end
	local mine = leading[officer.citizenid]
	if mine then
		return officer:notify(say("escortAlready", { name = mine.target.fullname }), "warning")
	end
	local target = Jobs.nearest(officer, Config.reach, function(_, p)
		return p.metadata.cuffed and not p.metadata.isDead and not in_vehicle(p) and not led[p.citizenid] or false
	end)
	if not target then
		return officer:notify(say("nobodyToLead"), "warning")
	end
	Jobs.escort(officer, target)
end

XEL.registerCommand("escort", {
	help = function() return say("helpEscort") end,
	playersOnly = true,
	args = { { name = "player", type = "player", optional = true } },
}, function(ctx, args)
	local officer, target = ctx.player, args.player
	local mine = leading[officer.citizenid]
	if not target or (mine and mine.target == target) then
		return Jobs.stopEscort(officer)
	end
	Jobs.escort(officer, target)
end)
