-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Someone awake over the shoulder of another. The platform hangs one player on another for every game (`attach_player`) and
-- keeps the controls that would move them from the one carried; who may, who is asked and when it ends is decided here.
-- Someone down isn't for us: the game has its own pick-up for that, which xel_core lets through.

local record = player -- the platform's player(id): elsewhere `player` is a character
local english = Config.text.en
local able = type(attach_player) == "function" and type(detach_player) == "function"

local function say(key: string, values): string
	local text = Config.text[XEL.language(Config.locale)] or english
	return (((text[key] or english[key]):gsub("{(%w+)}", values or {})))
end

local function here(p): boolean
	return p.source ~= nil and XEL.getPlayer(p.source) == p
end

local function in_vehicle(p): boolean
	local r = record(p.source)
	return r ~= nil and type(r.car) == "table"
end

local function hands_up(p): boolean
	local gesture = call("xel_emotes", "gesture", p.source)
	return type(gesture) == "string" and gesture:sub(1, 7) == "handsup"
end

---------------------------------------------------------------------------
-- Who carries whom
---------------------------------------------------------------------------

local carrying, carried = {}, {} -- player number -> {carrier, target, from = carrier's number, id = target's number}
local busy = {} -- citizen id -> true: picking up, or being picked up or asked

provide("busy", function(source)
	return (carrying[source] or carried[source]) ~= nil
end)

local function tell(e, on_: boolean)
	local key = type(Config.key) == "string" and Config.key or ""
	if here(e.target) then
		net.emit(e.id, "xel_carry:held", on_ and "carried" or false, key, on_ and e.pose)
	end
	if here(e.carrier) then
		net.emit(e.from, "xel_carry:held", on_ and "carrier" or false, key, false)
	end
end

-- Ends it, here and in every game. `mine`, `theirs`: what the one who carried and the one carried read.
local function stop(e, mine: string, theirs: string)
	if carried[e.id] ~= e then
		return
	end
	carried[e.id], carrying[e.from] = nil, nil
	pcall(detach_player, e.id)
	tell(e, false)
	if here(e.carrier) then
		e.carrier:notify(say(mine, { name = e.target.fullname }))
	end
	if here(e.target) then
		e.target:notify(say(theirs, { name = e.carrier.fullname }))
	end
end

if able then
	-- The platform let go by itself: a vehicle, a death, apart, another zone, one of them gone.
	on("player_detached", function(id)
		local e = carried[id]
		if e then
			stop(e, "lost", "freed")
		end
	end)
	set_interval(500, function()
		for _, e in table.clone(carried) do
			local c, t = e.carrier, e.target
			if not here(c) or not here(t) or c.metadata.isDead or c.metadata.cuffed or t.metadata.isDead then
				stop(e, "lost", "freed")
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Picking up
---------------------------------------------------------------------------

-- Whether `player` may pick up `target` now; tells them why not. Asked before each wait and after it.
local function can(player, target): boolean
	if not here(player) then
		return false
	end
	local no
	if player.metadata.isDead or player.metadata.cuffed or carried[player.source] then
		no = "unable"
	elseif in_vehicle(player) then
		no = "inVehicle"
	elseif carrying[player.source] then
		no = "holding"
	elseif not here(target) or not table.find(XEL.nearbyPlayers(player.source, Config.reach), target) then
		no = "tooFar"
	elseif target.metadata.isDead then
		no = "isDown"
	elseif in_vehicle(target) then
		no = "inVehicle"
	elseif carried[target.source] or carrying[target.source] then
		no = "held"
	end
	if no then
		player:notify(say(no, { name = target.fullname }), "error")
	end
	return no == nil
end

-- Whether they have a say in it.
local function asks(target): boolean
	return not target.metadata.cuffed and (Config.askHandsUp or not hands_up(target))
end

local WHY = { ["already attached"] = "held", ["attached to someone"] = "unable", ["already holding someone"] = "holding", ["holding someone"] = "held", ["in a vehicle"] = "inVehicle" }

local function hang(player, target)
	local called, ok, why = false, nil, nil
	if Config.shoulder then
		-- The game's own carry. A platform that hasn't it raises: ours, then.
		called, ok, why = pcall(attach_player, target.source, player.source, { mode = "shoulder" })
	end
	-- Forbidden on this server (`native_carry(false)`, xel_core's Config.death.carry): ours too.
	local games = called and not (not ok and type(why) == "string" and why:find("forbidden", 1, true) ~= nil)
	if not games then
		local h = type(Config.hold) == "table" and Config.hold or {}
		called, ok, why = pcall(attach_player, target.source, player.source, { mode = "carry", bone = h.bone, offset = h.offset, rotation = h.rotation })
	end
	if not called or not ok then
		print(`carry: {if called then why else ok}`) -- a number of `hold` the platform doesn't take raises
		return player:notify(say(called and WHY[why] or "failed", { name = target.fullname }), "error")
	end
	local e = { carrier = player, target = target, from = player.source, id = target.source, pose = not games and Config.pose or false }
	carrying[e.from], carried[e.id] = e, e
	tell(e, true)
	local key = type(Config.key) == "string" and Config.key ~= "" and Config.key:upper() or nil
	player:notify(say(key and "carrying" or "carryingPlain", { name = target.fullname, key = key }), "success", 8000)
	target:notify(say(target.metadata.cuffed and "carriedTied" or key and "carried" or "carriedPlain", { name = player.fullname, key = key }), "warning", 8000)
end

local function lift(player, target)
	local name = target.fullname
	local willing = false
	if asks(target) then
		if not XEL.cooldown(player.source, "ask", Config.pause) or not XEL.cooldown(target.source, "asked", Config.askedPause) then
			return player:notify(say("slowDown"), "warning")
		end
		player:notify(say("asked", { name = name }))
		willing = target:input({
			title = say("askTitle"),
			text = say("askText", { name = player.fullname }),
			fields = {},
			timeout = Config.askSeconds,
		}) ~= nil
		if not willing then
			return player:notify(say("refused", { name = name }), "warning")
		elseif not can(player, target) then
			return
		end
	end
	if Config.ms > 0 and not player:progress({ label = say("lifting", { name = name }), ms = Config.ms }) then
		return player:notify(say("stopped"), "warning")
	end
	if not can(player, target) then
		return
	elseif not willing and asks(target) then
		return player:notify(say("refused", { name = name }), "warning") -- untied or hands down meanwhile, and nobody asked them
	end
	hang(player, target)
end

-- One of those close by. Nil when there is nobody, or the list was closed.
local function choose(player)
	local list = XEL.nearbyPlayers(player.source, Config.reach)
	if #list < 2 then
		return list[1] or player:notify(say("nobody"), "warning")
	end
	local items = {}
	for _, p in list do
		table.insert(items, { label = p.fullname, right = `#{p.source}`, icon = "person", value = p })
	end
	return (player:menu({ title = say("whom"), items = items, game = true }))
end

-- The command, the actions menu and the game's targeting: down with who they carry, or up with someone.
local function carry(player, target)
	if not XEL.cooldown(player.source, "carry", 0.5) then
		return
	elseif not able then
		return player:notify(say("old"), "error")
	end
	local e = carrying[player.source]
	if e then
		return stop(e, "putDown", "wasPutDown")
	elseif target == player then
		return player:notify(say("unable"), "error")
	end
	target = target or choose(player)
	if not target or not can(player, target) then
		return
	end
	local a, b = player.citizenid, target.citizenid
	if busy[a] or busy[b] then
		return player:notify(say("slowDown"), "warning")
	end
	busy[a], busy[b] = true, true
	local ok, why = pcall(lift, player, target)
	busy[a], busy[b] = nil, nil
	if not ok then
		error(why, 0)
	end
end

XEL.registerCommand("carry", {
	help = function() return say("help") end,
	playersOnly = true,
	args = { { name = "player", type = "player", optional = true } },
}, function(ctx, args)
	carry(ctx.player, args.player)
end)

XEL.registerAction("carry", {
	label = function() return say("action") end,
	description = function() return say("about") end,
	icon = "person",
	everyone = true,
	target = "player",
	when = { "up", "afoot", "loose" },
	nearest = false,
	reach = Config.reach,
	order = 60,
}, carry)

-- Its own line in the menu on a person. Elsewhere the one above does both.
local function put_down()
	if not XEL.shared.config or not XEL.shared.config.people then
		return
	end
	XEL.registerAction("putdown", {
		label = function() return say("putDownAction") end,
		icon = "person",
		everyone = true,
		target = "player",
		nearest = false,
		when = "carried",
		reach = Config.reach,
		order = 60,
	}, carry)
end
XEL.on("ready", put_down) -- the core's settings come with it
if XEL.isReady then
	put_down()
end

-- The key, from either of them.
net.on("xel_carry:down", function(source)
	local e = carrying[source]
	if e then
		return stop(e, "putDown", "wasPutDown")
	end
	e = carried[source]
	if not e or not XEL.cooldown(source, "carry_down", 1) then
		return
	elseif e.target.metadata.cuffed then
		return e.target:notify(say("tied"), "warning")
	end
	stop(e, "gotDown", "youGotDown")
end)
