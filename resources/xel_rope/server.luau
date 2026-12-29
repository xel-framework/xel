-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Someone tied up has the mark of handcuffs, `cuffed`, with "rope" in it instead of true.
-- So every script that keeps people in handcuffs from something does it for them too, and
-- one value says which it is: nothing here ever touches a `true`.

local ROPE = "rope"
local record = player -- the platform's player(id): elsewhere `player` is a character
local english = Config.text.en

local function say(key: string, values): string
	local text = Config.text[XEL.language(Config.locale)] or english
	return (((text[key] or english[key]):gsub("{(%w+)}", values or {})))
end

-- Still connected, and still playing this character.
local function here(player): boolean
	return player.source ~= nil and XEL.getPlayer(player.source) == player
end

local function in_vehicle(player): boolean
	local who = record(player.source)
	return who ~= nil and type(who.car) == "table"
end

-- Runs `fn` unless someone is tying or untying this person already.
local busy = {}
local function once(player, target, fn)
	local key = target.citizenid
	if busy[key] then
		return player:notify(say("busy", { name = target.fullname }), "warning")
	end
	busy[key] = true
	local ok, reason = pcall(fn)
	busy[key] = nil
	if not ok then
		error(reason, 0)
	end
end

-- Whether `player` may work on `target` now; tells them why not. Asked before each wait
-- and after it: either may have moved, left, gone down or been tied up meanwhile.
local function can(player, target): boolean
	if not here(player) then
		return false
	end
	local no
	if player.metadata.isDead or player.metadata.cuffed then
		no = "unable"
	elseif in_vehicle(player) then
		no = "inVehicle"
	elseif not here(target) or not table.find(XEL.nearbyPlayers(player.source, Config.range), target) then
		no = "tooFar"
	end
	if no then
		player:notify(say(no, { name = target.fullname }), "error")
	end
	return no == nil
end

-- One of `list`, chosen by the player. Nil when they close it.
local function choose(player, title: string, list)
	local items = {}
	for _, p in list do
		table.insert(items, {
			label = p.fullname,
			description = p.metadata.isDead and say("down") or nil,
			right = `#{p.source}`,
			icon = "person",
			value = p,
			short = p.metadata.isDead and `{p.fullname} ({say("down")})` or nil,
		})
	end
	return (player:menu({ title = say(title), items = items, game = true }))
end

local function near(player, check)
	local list = {}
	for _, p in XEL.nearbyPlayers(player.source, Config.range) do
		if check(p) then
			table.insert(list, p)
		end
	end
	return list
end

---------------------------------------------------------------------------
-- Tying
---------------------------------------------------------------------------

local may_try = {} -- citizen id -> when they may struggle: only for those here and tied up

local function can_tie(player, target): boolean
	if not can(player, target) then
		return false
	end
	local no
	if target.metadata.cuffed then
		no = "already"
	elseif in_vehicle(target) then
		no = "inVehicle"
	elseif not player:hasItem(Config.item) then
		no = "needRope"
	end
	if no then
		player:notify(say(no, { name = target.fullname }), "error")
	end
	return no == nil
end

-- The rope leaves the pockets first, and comes back if it wasn't used.
local function bind(player, target)
	local ok, reason = player:removeItem(Config.item, 1)
	if not ok then
		return player:notify(say(reason == "timeout" and "failed" or "needRope"), "error")
	end
	ok, reason = false, "changed"
	if here(target) and not target.metadata.cuffed then
		ok, reason = target:setMeta("cuffed", ROPE)
	end
	if ok then
		may_try[target.citizenid] = now() + Config.struggle.after
		player:notify(say("tied", { name = target.fullname }), "success")
		target:notify(say("youTied", { name = player.fullname }), "warning", 8000)
		return print(`{player.fullname} ties up {target.fullname}`)
	end
	-- After a timeout nobody knows whether they are tied: the rope isn't given twice.
	if reason ~= "timeout" then
		XEL.call("item.giveBack", player.citizenid, Config.item, 1)
	end
	player:notify(say("failed"), "error")
end

local function tie(player)
	if not XEL.cooldown(player.source, "open", 0.5) then
		return
	end
	local list = near(player, function(p)
		return not p.metadata.cuffed
	end)
	if #list == 0 then
		return player:notify(say("nobody"), "warning")
	end
	local target = choose(player, "tieWhom", list)
	if not target or not can_tie(player, target) then
		return
	end
	local name = target.fullname
	once(player, target, function()
		-- The server knows who is down. It can't see raised hands, so others are asked.
		local willing = false
		if not target.metadata.isDead then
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
			elseif not can_tie(player, target) then
				return
			end
		end
		if not player:progress({ label = say("tying", { name = name }), ms = Config.ms }) then
			return player:notify(say("stopped"), "warning")
		end
		if not can_tie(player, target) then
			return
		elseif not willing and not target.metadata.isDead then
			return player:notify(say("refused", { name = name }), "warning") -- up again, and nobody asked them
		end
		bind(player, target)
	end)
end

XEL.registerUsableItem(Config.item, function(player)
	if player.metadata.isDead or player.metadata.cuffed then
		return player:notify(say("unable"), "error")
	elseif in_vehicle(player) then
		return player:notify(say("inVehicle"), "error")
	end
	tie(player)
end)

---------------------------------------------------------------------------
-- Untying
---------------------------------------------------------------------------

local function has_knife(player): boolean
	for _, name in Config.knives do
		if player:hasItem(name) then
			return true
		end
	end
	return false
end

local function can_untie(player, target): boolean
	if not can(player, target) then
		return false
	end
	local state = target.metadata.cuffed
	if state ~= ROPE then
		player:notify(say(state and "handcuffs" or "notTied", { name = target.fullname }), "warning")
	end
	return state == ROPE
end

local function untie(player, target)
	if not can_untie(player, target) then
		return
	end
	local name = target.fullname
	once(player, target, function()
		local cut = has_knife(player)
		if not player:progress({ label = say(cut and "cutting" or "untying", { name = name }), ms = cut and Config.cutMs or Config.untieMs }) then
			return player:notify(say("stopped"), "warning")
		end
		if not can_untie(player, target) then
			return
		elseif cut and not has_knife(player) then
			return player:notify(say("failed"), "error") -- gave it away meanwhile
		end
		local ok = target:setMeta("cuffed", false)
		if not ok then
			return player:notify(say("failed"), "error")
		end
		may_try[target.citizenid] = nil
		player:notify(say("untied", { name = name }), "success")
		target:notify(say("youUntied", { name = player.fullname }), "success")
		print(`{player.fullname} unties {name}`)
		if Config.comesBack and not cut and player:addItem(Config.item, 1) then
			player:notify(say("ropeBack"))
		end
	end)
end

XEL.registerCommand("untie", {
	help = function() return say("helpUntie") end,
	playersOnly = true,
	args = { { name = "player", type = "player", optional = true } },
}, function(ctx, args)
	local player, target = ctx.player, args.player
	if not XEL.cooldown(player.source, "open", 0.5) then
		return
	elseif target == player then
		return player:notify(say("unable"), "error")
	end
	if not target then
		local list = near(player, function(p)
			return p.metadata.cuffed == ROPE
		end)
		if #list == 0 then
			return player:notify(say("noneTied"), "warning")
		end
		target = #list == 1 and list[1] or choose(player, "untieWhom", list)
	end
	if target then
		untie(player, target)
	end
end)

---------------------------------------------------------------------------
-- Struggling
---------------------------------------------------------------------------

local pulling = {} -- citizen id -> true

-- Nil while this one may struggle, else what to say.
local function objection(player): string?
	local state = player.metadata.cuffed
	if state ~= ROPE then
		return state and "yourHandcuffs" or "youNotTied"
	end
	return player.metadata.isDead and "unable" or nil
end

local function tell_near(player, key: string)
	for _, p in XEL.nearbyPlayers(player.source, Config.range * 2) do
		p:notify(say(key, { name = player.fullname }), "warning")
	end
end

XEL.registerCommand("struggle", { help = function() return say("helpStruggle") end, playersOnly = true }, function(ctx)
	local player, rule = ctx.player, Config.struggle
	local id = player.citizenid
	local no = objection(player)
	if no then
		return player:notify(say(no), "warning")
	elseif pulling[id] then
		return
	end
	-- Not set: this resource was restarted, or another script tied them.
	may_try[id] = may_try[id] or now() + rule.after
	local left = may_try[id] - now()
	if left > 0 then
		return player:notify(say("wait", { seconds = math.ceil(left) }), "warning")
	end
	may_try[id] = now() + rule.ms / 1000 + rule.every
	pulling[id] = true
	tell_near(player, "struggles")
	local done = player:progress({ label = say("struggling"), ms = rule.ms })
	pulling[id] = nil
	if not here(player) then
		return
	elseif not done then
		return player:notify(say("stopped"), "warning")
	end
	no = objection(player) -- untied meanwhile, or handcuffed over the rope
	if no then
		return player:notify(say(no), "warning")
	elseif math.random() >= rule.chance then
		return player:notify(say("holds"), "warning")
	elseif not player:setMeta("cuffed", false) then
		return player:notify(say("failed"), "error")
	end
	may_try[id] = nil
	player:notify(say("youFree"), "success")
	tell_near(player, "gotFree")
	print(`{player.fullname} gets out of the rope`)
end)

-- The mark is saved with the character. The wait isn't: it starts again.
XEL.on("playerLoaded", function(player)
	if player.metadata.cuffed == ROPE then
		may_try[player.citizenid] = now() + Config.struggle.after
	end
end)
XEL.on("playerUnloaded", function(player)
	may_try[player.citizenid] = nil
end)
