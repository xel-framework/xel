-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Who may take whose bag is worked out here, from where everyone stands and looks. A player's game only says that the
-- key was pressed.

local platform_player = player

local function say(key: string, words): string
	local own = Config.text[XEL.language(Config.locale)] or Config.text.en
	local text = own[key] or Config.text.en[key] or key
	return (text:gsub("{(%w+)}", words or {}))
end

-- The name of the bag they carry, or nil.
local function bag_of(p): string?
	for name in p.items or {} do
		local def = XEL.shared.items[name]
		if def and def.holds and p:hasItem(name) then
			return name
		end
	end
	return nil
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
	local gesture = call("xel_emotes", "gesture", p.source)
	return type(gesture) == "string" and gesture:sub(1, 7) == "handsup"
end

-- How far in front of who looks `heading` something is: 1 straight ahead, -1 right behind. The game's headings: 0 is
-- north, and they turn left.
local function ahead(heading: any, from, to): number
	local h, x, y = math.rad(tonumber(heading) or 0), to.x - from.x, to.y - from.y
	local d = math.sqrt(x * x + y * y)
	return if d < 0.01 then 1 else (-math.sin(h) * x + math.cos(h) * y) / d
end

-- "helpless", "snatch" or nil, and why not: "away" or "seen".
local function way(thief, victim, reach: number): (string?, string?)
	local a, b = stands(thief), stands(victim)
	if not a or not b or a.zone ~= b.zone or XEL.distance(a.pos, b.pos) > reach then
		return nil, "away"
	elseif Config.helpless and helpless(victim) then
		return "helpless"
	elseif not Config.snatch or ahead(b.heading, b.pos, a.pos) > -0.3 then
		return nil, "seen"
	end
	return "snatch"
end

local function free(p): boolean
	return not p.metadata.isDead and not p.metadata.cuffed
end

---------------------------------------------------------------------------
-- The prompt
---------------------------------------------------------------------------

local offers = {} -- source -> {victim = source, how}
local busy = {} -- source -> true, who takes one now
local spared = {} -- source -> until when nobody can pull at their bag

-- Everyone who carries a bag and stands on their feet.
local function holders()
	local with = {}
	for _, p in XEL.getPlayers() do
		if bag_of(p) and stands(p) then
			table.insert(with, p)
		end
	end
	return with
end

-- Whom `thief` may take a bag from now, within `reach`: {victim, how}, or nil and why not ("away", "seen", "soon" or
-- nil: no bag). `named` is the one their game picked, looked at; without one, the nearest in front of them.
local function choose(thief, with, named, reach: number): (any, string?)
	local at = stands(thief)
	if not at then
		return nil, "away"
	end
	local best, least, why = nil, reach, nil
	for _, victim in if named then { named } else with do
		local there = victim ~= thief and victim.source ~= thief.source and bag_of(victim) and stands(victim)
		local d = there and XEL.distance(at.pos, there.pos)
		-- And they look at them: the key may be for something else in front of them.
		if d and d <= least and (named or ahead(at.heading, at.pos, there.pos) > 0.4) then
			local how, no = way(thief, victim, reach)
			if how and how == "snatch" and now() < (spared[victim.source] or 0) then
				how, no = nil, "soon"
			end
			if how then
				best, least = { victim = victim.source, how = how }, d
			else
				why = why or no
			end
		end
	end
	return best, if best then nil else why
end

local function offer(source: number, to)
	local old = offers[source]
	if (old and old.victim) ~= (to and to.victim) or (old and old.how) ~= (to and to.how) then
		net.emit(source, "xel_bag:offer", to and say(if to.how == "snatch" then "pull" else "take") or false)
	end
	offers[source] = to
end

-- Whether xel_core wants no prompts of its own: Config.interaction = "menus". The action below is all there is then.
local function menus(): boolean
	local config = XEL.shared and XEL.shared.config
	return config ~= nil and config.interaction == "menus"
end

local function look()
	if menus() then
		for source in table.clone(offers) do
			offer(source, nil)
		end
		return
	end
	local with = holders()
	for _, p in XEL.getPlayers() do
		local best = nil
		if #with > 0 and free(p) and not busy[p.source] then
			best = choose(p, with, nil, Config.reach)
		end
		offer(p.source, best)
	end
end
set_interval(400, look)

net.on("xel_bag:hello", function(source)
	offers[source] = nil -- their script was started again: it shows nothing yet
end)

---------------------------------------------------------------------------
-- Taking it
---------------------------------------------------------------------------

local function act(p, clip)
	if p.source and type(clip) == "table" then
		net.emit(p.source, "xel_bag:act", clip[1], clip[2], clip[3])
	end
end

local function take(thief, victim, how: string)
	local name = bag_of(victim)
	if not name then
		return
	elseif bag_of(thief) then
		return thief:notify(say("full"), "warning")
	elseif not XEL.cooldown(thief.source, "xel_bag", Config.pause) then
		return thief:notify(say("soon"), "warning")
	end
	local snatch = how == "snatch"
	if snatch then
		victim:notify(say("warned"), "warning")
	end
	act(thief, if victim.metadata.isDead then Config.searches else Config.takes)
	-- While it lasts, a moment is enough for them to get out of it.
	local why = nil
	local done = thief:progress({
		label = say("taking"),
		ms = if snatch then Config.snatchMs else Config.helplessMs,
		cancel = true,
		stop = function()
			if not victim.source or not free(thief) then
				why = "away"
			else
				local now_, no = way(thief, victim, Config.reach + 0.8)
				why = not now_ and (no or "away") or nil
			end
			return why ~= nil
		end,
	})
	-- Everything may be different now.
	if not thief.source or not victim.source then
		return
	end
	if done and not why then
		local still, no = way(thief, victim, Config.reach + 0.8)
		why = not still and (no or "away") or nil
	end
	if not done or why or not free(thief) then
		if snatch then
			spared[victim.source] = now() + Config.spared
		end
		return thief:notify(say(why or if not done then "stopped" else "failed"), "warning")
	end
	local ok, reason = victim:giveItem(thief, name, 1)
	if not ok then
		return thief:notify(say(if reason == "one_bag" then "full" else "failed"), "error")
	end
	if not victim.metadata.isDead and not victim.metadata.cuffed then
		act(victim, Config.gives)
	end
	thief:notify(say("taken"), "success")
	victim:notify(if snatch then say("lostUnseen") else say("lost", { name = thief.fullname }), "error")
	print(`{thief.fullname} (#{thief.source}) took the bag of {victim.fullname} (#{victim.source}), {how}`)
end

local function run(thief, victim, how: string)
	local source = thief.source
	busy[source] = true
	offer(source, nil)
	local ok, problem = pcall(take, thief, victim, how)
	busy[source] = nil
	if not ok then
		print("error: " .. tostring(problem))
	end
end

-- The prompt's key.
net.on("xel_bag:take", function(source)
	local to = offers[source]
	if not to or busy[source] or menus() then
		return
	end
	XEL.thread(function()
		local thief, victim = XEL.getPlayer(source), XEL.getPlayer(to.victim)
		if not thief or not victim or not free(thief) then
			return
		end
		local how = way(thief, victim, Config.reach + 0.5)
		if not how then
			return thief:notify(say("away"), "warning")
		end
		run(thief, victim, how)
	end)
end)

-- The same on the interaction layer: the game's targeting (the one looked at), and the actions menu (F5), where fn picks
-- the one in reach itself (nearest = false) as the prompt does. Every check stays in choose and take.
XEL.registerAction("take", {
	label = function() return say("take") end,
	description = function() return say("about") end,
	icon = "bag",
	everyone = true,
	target = "player",
	when = { "bag", "up", "afoot" },
	nearest = false,
	reach = Config.reach,
	order = 50,
}, function(thief, target)
	if busy[thief.source] or not free(thief) then
		return
	end
	local to, why = choose(thief, holders(), target, Config.reach + 0.5)
	if not to then
		return thief:notify(say(why or "nobag"), "warning")
	end
	local victim = XEL.getPlayer(to.victim)
	if victim then
		run(thief, victim, to.how)
	end
end)

---------------------------------------------------------------------------
-- On the back, where the platform can
---------------------------------------------------------------------------

local worn = {} -- source -> {prop, name}

local function take_off(source: number)
	local w = worn[source]
	worn[source] = nil
	if w then
		pcall(props.detach, w.prop)
	end
end

-- What they are seen with becomes what they have.
local function dress(p)
	local back = Config.back
	if type(back) ~= "table" or type(props) ~= "table" or type(props.attach) ~= "function" or not p.source then
		return
	end
	local name, w = bag_of(p), worn[p.source]
	if w and w.name ~= name then
		take_off(p.source)
	end
	if name and not worn[p.source] then
		local called, prop
		local wear = if type(props.wear) == "function" then props.wear else props.carry -- one or the other, by platform
		if type(wear) == "function" then
			called, prop = pcall(wear, p.source, back.model) -- as the game carries its own
		else
			called, prop = pcall(props.attach, p.source, back.model, back.bone, back.offset, back.rotation)
		end
		worn[p.source] = called and prop and { prop = prop, name = name } or nil
	end
end

-- At once when a bag comes or goes, as the hand of the gesture gets there; and all of them now and then, for one the
-- platform didn't hang (too many things on somebody).
XEL.on("playerUpdated", function(p, key)
	local w = worn[p.source]
	if key == "items" and bag_of(p) ~= (w and w.name) then
		set_timeout(Config.handMs or 650, function()
			dress(p)
		end)
	end
end)
set_interval(5000, function()
	local here = {}
	for _, p in XEL.getPlayers() do
		here[p.source] = true
		dress(p)
	end
	for source in table.clone(worn) do
		if not here[source] then
			take_off(source) -- back at their characters
		end
	end
end)

-- They put it down with the game's own wheel: it lies where their game says, and is theirs no more. When it can't lie there,
-- the platform puts it back on them after a moment.
net.on("xel_bag:down", function(source, prop, x, y, z)
	local w = worn[source]
	if w and w.prop == prop and XEL.cooldown(source, "xel_bag_down", 0.5) and call("xel_core", "dropBag", source, { x = x, y = y, z = z }) then
		take_off(source)
	end
end)

on("player_left", function(p)
	offers[p.id], busy[p.id], spared[p.id], worn[p.id] = nil, nil, nil, nil
end)
