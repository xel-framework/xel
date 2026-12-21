-- Sentences. One is kept with the character: {left = seconds, reason, by, jail = place id}.
-- The time goes down only while the server sees them inside, so a game that won't be brought
-- back gains nothing by it.

local record = player -- the platform's player(id): below, `player` is a character
local KEY = "xel_jail" -- the metadata a sentence is kept in
local SAVE = 15 -- seconds of a sentence between two writes
local AGAIN = 5 -- seconds between two times someone is brought back
local FISTS = "5595784f" -- what the platform calls an empty hand

-- citizen id -> {left, reason, by, jail, saved, last, again, tries, told, leaving}
local prisoners = {}
local sending = {} -- citizen id -> true while they are being sent there
local jails, exits = {}, {}

local function say(key: string, values): string
	local text = Config.text[XEL.language(Config.locale)] or Config.text.en
	return (((text[key] or Config.text.en[key]):gsub("{(%w+)}", values or {})))
end

for type_, label in { jail = "jail", jail_exit = "exit" } do
	XEL.registerPlaceType(type_, {
		label = function() return say(label) end,
		prompt = function() return say(label) end,
		hidden = true, -- nobody presses a key there
		blip = false,
		group = "prison",
		need = type_ == "jail",
		next = type_ == "jail" and "jail_exit" or nil,
		fields = type_ == "jail" and { range = "metres a prisoner may go from here" } or nil,
	}, function() end)
end

---------------------------------------------------------------------------
-- Places
---------------------------------------------------------------------------

-- Waits. What can't be read stays as it was.
local function read_places()
	jails = XEL.getPlaces("jail") or jails
	exits = XEL.getPlaces("jail_exit") or exits
end

XEL.on("ready", read_places)
set_interval(10000, function()
	if XEL.isReady then
		XEL.thread(read_places)
	end
end)

local function nearest(list, at)
	local best, least = list[1], math.huge
	for _, place in list do
		local d = at and XEL.distance(place, at) or math.huge
		if d < least then
			best, least = place, d
		end
	end
	return best
end

-- The one they were sent to, or the nearest if that one is gone.
local function jail_of(s, at)
	for _, place in jails do
		if place.id == s.jail then
			return place
		end
	end
	return nearest(jails, at)
end

local function range_of(jail): number
	return math.max(3, tonumber(jail.data.range) or Config.range)
end

---------------------------------------------------------------------------
-- Serving it
---------------------------------------------------------------------------

local function minutes(s): number
	return math.max(1, math.ceil(s.left / 60))
end

local function pack(s)
	return { left = math.max(0, math.ceil(s.left)), reason = s.reason, by = s.by, jail = s.jail }
end

local function admit(player, sentence)
	prisoners[player.citizenid] = {
		left = sentence.left,
		reason = tostring(sentence.reason),
		by = tostring(sentence.by),
		jail = sentence.jail,
		saved = sentence.left,
		last = now(),
		again = now() + AGAIN,
		tries = 0,
		told = math.ceil(sentence.left / 60),
	}
	return prisoners[player.citizenid]
end

-- Waits. False: it has to be tried again.
local function release(player, s): boolean
	if s.leaving then
		return false
	end
	s.leaving = true
	-- First the sentence, then the way out: never the other way round.
	if not player:setMeta(KEY, false) then
		s.leaving = nil
		return false
	end
	if prisoners[player.citizenid] == s then
		prisoners[player.citizenid] = nil
	end
	local at = player:position()
	local exit = nearest(exits, jail_of(s, at) or at)
	if exit and player.source then
		set_zone(player.source, 0)
		player:teleport({ x = exit.x, y = exit.y, z = exit.z })
	end
	print(`{player.fullname} {player.citizenid} is out of jail`)
	if player.source then
		call("xel_core", "fillWheel", player.source) -- what was taken out of their hands in there
	end
	return true
end

-- They aren't where they should be: back, every few seconds. Someone who is down stays
-- where they lie until they are up.
local function bring_back(player, s, jail, who)
	s.again = now() + AGAIN
	s.tries += 1
	if who.zone ~= 0 then
		set_zone(player.source, 0)
	end
	player:teleport({ x = jail.x, y = jail.y, z = jail.z })
	player:notify(say("back"), "warning")
	if s.tries == 4 then -- their game doesn't do as asked
		print(`{player.fullname} {player.citizenid} can't be brought back to jail`)
		for _, p in XEL.getPlayers() do
			if p ~= player and p.job.type == Config.type and p.job.onDuty then
				p:notify(say("escaped", { name = player.fullname }), "warning", 10000)
			end
		end
	end
end

-- What their game says is in their hand. The item stays in their pockets: they take it out
-- again once they are free. `take_weapon` came after build 193.
local function empty_hand(player, s, who)
	local hand = type(who.weapon) == "string" and who.weapon:sub(-8):lower() or FISTS
	if hand ~= FISTS and tonumber(hand, 16) ~= 0 and type(take_weapon) == "function" and now() >= (s.asked or 0) then
		s.asked = now() + 2
		take_weapon(player.source, hand)
	end
end

-- Once a second.
local function look(player, s)
	local t = now()
	local passed = math.min(t - s.last, 3)
	s.last = t
	local who = record(player.source)
	if not who or not who.pos or s.leaving then
		return
	end
	if not Config.weapons then
		empty_hand(player, s, who)
	end
	local jail = jail_of(s, who.pos)
	local inside = not jail or (who.zone == 0 and XEL.distance(who.pos, jail) <= range_of(jail))
	if not inside then
		if t >= s.again and not player.metadata.isDead then
			bring_back(player, s, jail, who)
		end
		return
	end
	s.tries = 0
	s.left -= passed
	if s.left <= 0 then
		-- Someone who is down goes once they are up: the way out is a move.
		if not player.metadata.isDead and release(player, s) then
			player:notify(say("over"), "success", 10000)
		end
		return
	end
	local m = minutes(s)
	if m ~= s.told then
		s.told = m
		if m == 1 or (Config.tell > 0 and m % Config.tell == 0) then
			player:notify(say("left", { minutes = m, reason = s.reason }))
		end
	end
	if s.saved - s.left >= SAVE then
		s.saved = s.left
		player:setMeta(KEY, pack(s))
	end
end

set_interval(1000, function()
	for citizenid, s in table.clone(prisoners) do
		local player = XEL.getPlayerByCitizenId(citizenid)
		if player then
			XEL.thread(look, player, s)
		end
	end
end)

-- A weapon that is still in their hand hurts nobody. Asked for every hit: kept quick.
on("impact", function(from, hit)
	if Config.weapons or hit.kind == "vehicle" or hit.kind == "push" then
		return
	end
	local player = XEL.getPlayer(from)
	if not player or not prisoners[player.citizenid] then
		return
	end
	local bare = hit.weapon == 0 or hit.weapon == tonumber(FISTS, 16)
	if not (hit.kind == "melee" and bare) then
		return false
	end
end)

---------------------------------------------------------------------------
-- Coming and going
---------------------------------------------------------------------------

-- Also when this resource or the core restarts.
XEL.on("playerLoaded", function(player)
	local sentence = player:getMeta(KEY)
	if type(sentence) ~= "table" or type(sentence.left) ~= "number" or prisoners[player.citizenid] then
		return
	end
	local s = admit(player, sentence)
	s.again = now() + 2 * AGAIN -- their game is still putting them where they were
	player:notify(say("left", { minutes = minutes(s), reason = s.reason }), "warning", 10000)
end)

XEL.on("playerUnloaded", function(player)
	local s = prisoners[player.citizenid]
	prisoners[player.citizenid] = nil
	if s and not s.leaving then
		player:setMeta(KEY, pack(s))
	end
end)

on("resource_stopping", function()
	for citizenid, s in prisoners do
		local player = XEL.getPlayerByCitizenId(citizenid)
		if player and not s.leaving then
			player:setMeta(KEY, pack(s), function() end) -- nobody is left to wait for the answer
		end
	end
end)

---------------------------------------------------------------------------
-- Commands
---------------------------------------------------------------------------

local function refuse(player, key: string, values): boolean
	player:notify(say(key, values), "error")
	return false
end

local function police(player, grade: number): boolean
	if not player.source or XEL.getPlayer(player.source) ~= player then
		return false
	elseif player.job.type ~= Config.type then
		return refuse(player, "notYourJob")
	elseif not player.job.onDuty then
		return refuse(player, "offDuty")
	elseif player.job.grade.level < grade then
		return refuse(player, "lowGrade")
	elseif player.metadata.isDead or player.metadata.cuffed or prisoners[player.citizenid] then
		return refuse(player, "unable")
	end
	return true
end

-- Asked before the wait and after it.
local function may_jail(officer, target): boolean
	if not police(officer, Config.grade) then
		return false
	end
	local name = { name = target.fullname }
	if target == officer then
		return refuse(officer, "notYourself")
	elseif not table.find(XEL.nearbyPlayers(officer.source, Config.reach), target) then
		return refuse(officer, "tooFar", name)
	elseif prisoners[target.citizenid] then
		return refuse(officer, "already", { name = target.fullname, minutes = minutes(prisoners[target.citizenid]) })
	elseif not target.metadata.cuffed then
		return refuse(officer, "notCuffed", name)
	elseif target.metadata.isDead then
		return refuse(officer, "isDown", name)
	end
	return true
end

local function send(officer, target, length: number, reason: string)
	read_places()
	if not may_jail(officer, target) then
		return
	end
	local jail = nearest(jails, officer:position())
	if not jail then
		return refuse(officer, "noJail")
	end
	local sentence = { left = length * 60, reason = reason, by = officer.fullname, jail = jail.id }
	local ok, problem = target:setMeta(KEY, sentence)
	if not ok then
		print(`{target.fullname} {target.citizenid} isn't in jail: {problem}`)
		return refuse(officer, "failed")
	end
	print(`{officer.fullname} {officer.citizenid} sends {target.fullname} {target.citizenid} to jail, {length} min: {reason}`)
	officer:notify(say("done", { name = target.fullname, minutes = length }), "success")
	if not target.source then
		return -- gone meanwhile: it waits for them
	end
	admit(target, sentence)
	target:teleport({ x = jail.x, y = jail.y, z = jail.z })
	target:notify(say("youJailed", { name = officer.fullname, minutes = length, reason = reason }), "warning", 10000)
	if Config.uncuff then
		target:setMeta("cuffed", false)
	end
end

XEL.registerCommand("jail", {
	help = function() return say("helpJail") end,
	playersOnly = true,
	args = {
		{ name = "player", type = "string", optional = true, help = "left out: who is in handcuffs next to you" },
		{ name = "minutes", type = "string", optional = true },
		{ name = "reason", type = "text", optional = true },
	},
}, function(ctx, args)
	local officer = ctx.player
	if not police(officer, Config.grade) then
		return
	end
	-- Two numbers: the first is a player. One: there is no player.
	local who, length, reason = args.player, tonumber(args.minutes), args.reason
	if not length then
		who, length = nil, tonumber(args.player)
		reason = args.minutes and args.minutes .. (args.reason and " " .. args.reason or "")
	end
	reason = reason and XEL.trim((reason:gsub("%c", " "))) or ""
	-- A number is no reason: "/jail 12 5" is a player and a length, with the reason forgotten.
	if not length or reason == "" or tonumber(reason) then
		return refuse(officer, "usage")
	elseif length % 1 ~= 0 or length < Config.min or length > Config.max then
		return refuse(officer, "minutesHow", { min = Config.min, max = Config.max })
	elseif (utf8.len(reason) or math.huge) > Config.length then
		return refuse(officer, "tooLong", { max = Config.length })
	end
	local target
	if who then
		target = XEL.findPlayer(who)
		if not target then
			return refuse(officer, "noPlayer")
		end
	else
		local at, least = officer:position(), math.huge
		for _, p in XEL.nearbyPlayers(officer.source, Config.reach) do
			local d = XEL.distance(at, p:position())
			if p.metadata.cuffed and not prisoners[p.citizenid] and d < least then
				target, least = p, d
			end
		end
		if not target then
			return refuse(officer, "nobodyCuffed")
		end
	end
	if not may_jail(officer, target) then
		return
	elseif sending[target.citizenid] or not XEL.cooldown(officer.source, "jail", Config.pause) then
		return refuse(officer, "slowDown")
	end
	local id = target.citizenid
	sending[id] = true
	local ok, problem = pcall(send, officer, target, length, reason)
	sending[id] = nil
	if not ok then
		error(problem, 0)
	end
end)

XEL.registerCommand("unjail", {
	help = function() return say("helpUnjail") end,
	args = { { name = "player", type = "player" } },
}, function(ctx, args)
	local player, target = ctx.player, args.player
	local staff = ctx.isConsole or player:can(Config.permission)
	if not staff and not police(player, Config.releaseGrade) then
		return
	end
	local function tell(key: string)
		local text = say(key, { name = target.fullname })
		if player then
			player:notify(text, key == "letOut" and "success" or "error")
		else
			print(text)
		end
	end
	local s = prisoners[target.citizenid]
	if not s then
		return tell("notInJail")
	elseif not release(target, s) then
		return tell("failed")
	end
	print(`let out by {player and player.fullname or "the console"}`)
	tell("letOut")
	target:notify(say("youLetOut", { name = staff and say("staff") or player.fullname }), "success", 10000)
end)

XEL.registerCommand("jailtime", { help = function() return say("helpTime") end, playersOnly = true }, function(ctx)
	local s = prisoners[ctx.player.citizenid]
	ctx.player:notify(s and say("left", { minutes = minutes(s), reason = s.reason }) or say("notYou"))
end)
