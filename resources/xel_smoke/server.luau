-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Cigarettes, cigars, pipes, joints and blunts. Made by BlckPhantom.
-- Everything is decided here: a player's game only says which item they used or which row they chose, and it is
-- told what to show and what to set their health to.

local record = player -- the platform's player(id): elsewhere `player` is a character

local function texts()
	return Config.text[XEL.language(Config.locale)] or Config.text.en
end

local function say(key: string, values): string
	return (((texts()[key] or Config.text.en[key] or key):gsub("{(%w+)}", values or {})))
end

local function pair(group: string, name: string)
	local list = texts()[group] or {}
	return list[name] or Config.text.en[group][name] or { name, "" }
end

local function smoke_label(s): string
	return pair("smokes", s.name)[1]
end

local function item_label(name: string): string
	local own = (texts().items or {})[name] or Config.text.en.items[name]
	if own then
		return own[1]
	end
	-- Another resource's, or the core's: the lighter, the weed.
	local item = XEL.shared and XEL.shared.items and XEL.shared.items[name]
	return item and item.label or name
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------

local smokes = {} -- the enabled ones, in order
local made = {} -- the items this resource registers
for _, s in Config.smokes do
	if s.enabled ~= false and type(s.item) == "string" and (tonumber(s.seconds) or 0) > 0 then
		table.insert(smokes, s)
		if s.weight and not made[s.item] then
			made[s.item] = { weight = s.weight }
		end
	end
end
for name, def in Config.items do
	made[name] = def
end
for name, def in made do
	XEL.registerItem(name, {
		label = function() return item_label(name) end,
		description = function()
			local own = (texts().items or {})[name] or Config.text.en.items[name]
			return own and own[2] or ""
		end,
		weight = def.weight,
		stack = def.stack,
	})
end

-- What a weed item carries over from xel_grow: purity 0 to 100, and its mixer's effects.
local function weed_data(metadata)
	local m = type(metadata) == "table" and metadata or {}
	local data = { purity = XEL.int(m.purity, 0, 100) or math.clamp(Config.purity, 0, 100) }
	if type(m.mix) == "string" and m.mix ~= "" then
		data.mix = m.mix
	end
	if type(m.effects) == "string" and m.effects ~= "" then
		data.effects = m.effects
	end
	return data
end

local function effects_words(data): string
	return data and data.effects and ", " .. data.effects or ""
end

-- WORDS: what players read when a change is refused.
local WORDS = {
	not_enough_items = "gone",
	not_enough_money = "poor",
	too_heavy = "heavy",
	no_room = "heavy",
}

local function failed(player, reason: string?)
	if not WORDS[reason] then
		print(`xel_smoke: {player.citizenid}: {reason}`)
	end
	player:notify(say(WORDS[reason] or "failed"), "error")
end

-- Up, free, and still the character the server knows by this number.
local function able(player): boolean
	return player.source ~= nil
		and XEL.getPlayer(player.source) == player
		and not player.metadata.isDead
		and not player.metadata.cuffed
end

-- One thing at a time for each character: two bars at once would light two, or roll the same weed twice.
local busy = {}
local function once(fn)
	return function(player, ...)
		local id = player.citizenid
		if busy[id] then
			return
		end
		busy[id] = true
		local ok, problem = pcall(fn, player, ...)
		busy[id] = nil
		if not ok then
			error(problem, 0)
		end
	end
end

-- The weed stacks they carry with at least `least` in them: {slot, count, metadata}.
local function weed_stacks(player, least: number)
	local pockets = player:getInventory()
	local list = {}
	for _, item in pockets and pockets.items or {} do
		if item.name == Config.weed and (tonumber(item.count) or 0) >= least then
			table.insert(list, item)
		end
	end
	return list
end

-- One of them: the only one, or the one they pick by purity. nil when there's none, or they closed the menu.
local function pick_weed(player, least: number, title: string)
	local stacks = weed_stacks(player, least)
	if #stacks <= 1 then
		return stacks[1]
	end
	local rows = {}
	for i, item in stacks do
		local data = weed_data(item.metadata)
		table.insert(rows, {
			label = say("purityRow", { purity = data.purity, effects = effects_words(data) }),
			right = `x {item.count}`,
			icon = "leaf",
			value = i,
		})
	end
	local choice = player:menu({ title = title, items = rows })
	return choice and stacks[choice]
end

---------------------------------------------------------------------------
-- The habit
---------------------------------------------------------------------------

-- Kept with the character as `xel_smoke`: {habit, at, last} (times in os.time()). It goes down with time, so nothing
-- needs writing until the next smoke.
local habits = {} -- citizen id -> that table, once read or written this session

local function habit_of(player)
	local h = habits[player.citizenid]
	if not h then
		local saved = player.metadata.xel_smoke
		h = type(saved) == "table" and table.clone(saved) or {}
		habits[player.citizenid] = h
	end
	return h
end

local function level(h): number
	local n, at = tonumber(h.habit), tonumber(h.at)
	if not n or not at then
		return 0
	end
	return math.max(0, n - Config.habit.fall * math.max(0, os.time() - at) / 3600)
end

-- The habit after a smoke of `s`, to write in the same step as the item.
local function after_smoke(player, s)
	local t = os.time()
	local add = Config.habit.enabled ~= false and (tonumber(s.nicotine) or 0) or 0
	return { habit = math.floor(math.min(100, level(habit_of(player)) + add) * 10 + 0.5) / 10, at = t, last = t }
end

local function craving(player): boolean
	if Config.habit.enabled == false then
		return false
	end
	local h = habit_of(player)
	return level(h) >= Config.habit.craves and os.time() - (tonumber(h.last) or 0) >= Config.habit.minutes * 60
end

---------------------------------------------------------------------------
-- What burns
---------------------------------------------------------------------------

-- citizen id -> {player, s, strength, traits, data, since, till, paid, heal, armour, prop}: while something burns.
local lit = {}
-- citizen id -> {player, s, strength, traits, till}: after a smoke of weed, while the screen stays changed.
local highs = {}
local shown = {} -- citizen id -> what their screen was last told, so it is told only of changes
local reminded = {} -- citizen id -> when they were last told they crave one

-- The traits of xel_grow's effects on it, merged: {heal, hunger, strength, stamina}.
local function traits_of(data)
	local out = { heal = 1, hunger = 1, strength = 0, stamina = nil }
	if not data or type(data.mix) ~= "string" then
		return out
	end
	for key in data.mix:gmatch("[^+]+") do
		local t = Config.traits[key]
		if t then
			out.heal *= tonumber(t.heal) or 1
			out.hunger *= tonumber(t.hunger) or 1
			out.strength += tonumber(t.strength) or 0
			if tonumber(t.stamina) then
				out.stamina = (out.stamina or 1) * t.stamina
			end
		end
	end
	return out
end

-- What their screen and stamina should be now: a smoke that burns, then a high, then a craving.
local function fx_of(id: string, player)
	local s = lit[id] or highs[id]
	local filter, strength, stamina = false, 0, false
	if s then
		if s.s.filter then
			filter = s.s.filter
			strength = math.clamp((tonumber(s.s.strength) or 0.5) * math.max(s.strength, 0.25) + s.traits.strength, 0, 1)
		end
		local base = tonumber(s.s.stamina)
		if base or s.traits.stamina then
			stamina = (base or 1) * (s.traits.stamina or 1)
		end
	end
	if not lit[id] and craving(player) then
		stamina = Config.habit.stamina
	end
	return filter, strength, stamina
end

local function show(id: string, player)
	if not player.source then
		return
	end
	local filter, strength, stamina = fx_of(id, player)
	local key = `{filter}:{strength}:{stamina}`
	if shown[id] ~= key then
		shown[id] = key
		net.emit(player.source, "xel_smoke:fx", filter, strength, stamina)
	end
end

-- Health up by `amount`, in the game's points. The figures are their game's own claim, read on FasterMP 197 and later;
-- older servers have none and nothing happens.
local function nudge(player, amount: number)
	local who = player.source and record(player.source)
	local hp, most = who and tonumber(who.health), who and tonumber(who.max_health)
	if not hp or not most or most <= 0 or hp <= 0 then
		return
	end
	local to = math.clamp(math.floor(hp + amount + 0.5), 1, most)
	if to == hp then
		return
	end
	if to > hp and type(anticheat) == "table" and type(anticheat.note_heal) == "function" then
		pcall(anticheat.note_heal, player.source) -- a heal of ours, not a cheat
	end
	net.emit(player.source, "xel_smoke:health", to)
end

local function add_armour(player, amount: number)
	local who = player.source and record(player.source)
	local now_ = who and tonumber(who.armour)
	if not now_ then
		return
	end
	local to = math.min(now_ + amount, Config.maxArmour)
	if to > now_ then
		net.emit(player.source, "xel_smoke:armour", to)
	end
end

local function gesture(player, s)
	local g = s.gesture and Config.gestures[s.gesture]
	local who = player.source and record(player.source)
	if g and who and type(who.car) ~= "table" then
		net.emit(player.source, "xel_smoke:act", g[1], g[2])
	end
end

local function hold(player, l)
	local p = l.s.prop
	if type(p) == "table" and type(p.model) == "string" and player.source and type(props) == "table" then
		local ok, id = pcall(props.attach, player.source, p.model, p.bone or "right_hand", p.offset, p.rotation)
		l.prop = ok and id or nil
	end
end

local function let_go(player, l)
	if l.prop and type(props) == "table" then
		pcall(props.detach, l.prop)
		l.prop = nil
	end
	if player.source then
		net.emit(player.source, "xel_smoke:act", false)
	end
end

-- The police smell it: where, not who.
local function smelled(player)
	if Config.police.smell <= 0 or not player.source then
		return
	end
	for _, p in XEL.nearbyPlayers(player.source, Config.police.smell) do
		if p.job and p.job.onDuty and table.find(Config.police.types, p.job.type) then
			p:notify(say("smell"), "warning", 8000)
		end
	end
end

-- Starts it burning for `player`, for `seconds` of it.
local function burn(player, s, data, seconds: number)
	local id = player.citizenid
	local strength = s.weed and (data and data.purity or Config.purity) / 100 or 1
	local l = {
		player = player,
		s = s,
		data = data,
		strength = strength,
		traits = s.weed and traits_of(data) or traits_of(nil),
		since = now(),
		till = now() + seconds,
		paid = now(), -- up to when its health and armour were given
		heal = 0, -- what is owed of each: less than a whole point
		armour = 0,
	}
	highs[id] = nil
	lit[id] = l
	gesture(player, s)
	hold(player, l)
	show(id, player)
	return l
end

-- Out: burnt down, put out, passed on, or they went down. What was smoked of it makes them hungry.
local function out(id: string, why: string?)
	local l = lit[id]
	if not l then
		return
	end
	lit[id] = nil
	local p = l.player
	let_go(p, l)
	if why ~= "passed" and (tonumber(l.s.high) or 0) > 0 and why ~= "down" then
		highs[id] = { player = p, s = l.s, strength = l.strength, traits = l.traits, till = now() + l.s.high }
	end
	show(id, p)
	local hunger = (tonumber(l.s.hunger) or 0) * l.strength * l.traits.hunger
	-- What they smoked of it themselves: one passed it on, the other got the rest.
	local smoked = math.clamp((math.min(now(), l.till) - l.since) / math.max(1, l.s.seconds), 0, 1)
	local take = math.floor(hunger * smoked + 0.5)
	if why ~= "down" and take > 0 and p.source then
		XEL.thread(function()
			if p.source and p:addMeta("hunger", -take, 0, 100) then
				p:notify(say("munchies"), "info")
			end
		end)
	end
	if why == "burnt" then
		p:notify(say("burntOut", { item = smoke_label(l.s) }))
	elseif why == "put" then
		p:notify(say("putOut", { item = smoke_label(l.s) }))
	end
end

-- The health and the armour of the whole smoke, a little as it burns: put out early, it gives only what was smoked.
local function give(l, t: number)
	local part = math.max(0, math.min(t, l.till) - l.paid) / math.max(1, l.s.seconds) * l.strength
	l.paid = t
	l.heal += (tonumber(l.s.heal) or 0) * l.traits.heal * part
	l.armour += (tonumber(l.s.armour) or 0) * part
	-- A hair more: sixty sixtieths of 10 may add up to 9.9999.
	local heal, plates = math.floor(l.heal + 1e-6), math.floor(l.armour + 1e-6)
	if heal >= 1 then
		l.heal -= heal
		nudge(l.player, heal)
	end
	if plates >= 1 then
		l.armour -= plates
		add_armour(l.player, plates)
	end
end

set_interval(1000, function()
	local t = now()
	for id, l in table.clone(lit) do
		local p = l.player
		if not p.source or XEL.getPlayer(p.source) ~= p or p.metadata.isDead then
			out(id, "down")
			continue
		end
		give(l, t)
		if t >= l.till then
			out(id, "burnt")
		end
	end
	for id, h in table.clone(highs) do
		if t >= h.till or not h.player.source or XEL.getPlayer(h.player.source) ~= h.player then
			highs[id] = nil
			show(id, h.player)
		end
	end
end)

-- Cravings: once a minute, for everyone.
set_interval(60000, function()
	if Config.habit.enabled == false then
		return
	end
	local t = os.time()
	for _, p in XEL.getPlayers() do
		local id = p.citizenid
		if p.source and not lit[id] and not p.metadata.isDead then
			if craving(p) and t - (reminded[id] or 0) >= Config.habit.remind * 60 then
				reminded[id] = t
				p:notify(say("crave"), "warning")
			end
			show(id, p)
		end
	end
end)

---------------------------------------------------------------------------
-- Lighting up
---------------------------------------------------------------------------

local function has_fire(player): boolean
	return not Config.lighter or player:hasItem(Config.lighter)
end

-- Lights one of `s` from the stack `item` ({slot, metadata}).
local function light(player, s, item)
	local id = player.citizenid
	if not able(player) then
		return player:notify(say("unable"), "error")
	elseif lit[id] then
		return player:notify(say("already"), "warning")
	elseif not has_fire(player) then
		return player:notify(say("noLighter"), "warning")
	elseif s.tool and not player:hasItem(s.tool) then
		return player:notify(say("gone"), "error")
	elseif not XEL.cooldown(player.source, "xel_smoke:use", Config.pause) then
		return player:notify(say("slowDown"), "warning")
	end
	gesture(player, s)
	local done = player:progress({
		label = say("lighting", { item = smoke_label(s) }),
		ms = math.max(0, Config.lightMs),
		stop = function() return not able(player) end,
	})
	if not done then
		if player.source then
			net.emit(player.source, "xel_smoke:act", false)
		end
		return player:notify(say("stopped"))
	elseif not able(player) or lit[id] then
		return
	elseif not has_fire(player) or (s.tool and not player:hasItem(s.tool)) then
		return player:notify(say(has_fire(player) and "gone" or "noLighter"), "warning")
	end
	-- The item and the habit in one step: none without the other.
	local slot = type(item) == "table" and XEL.int(item.slot, 1) or nil
	local kept = type(item) == "table" and item.metadata or {}
	local data = s.weed and weed_data(kept) or nil
	local habit = after_smoke(player, s)
	local ok, reason = player:exchange({
		-- Exactly that weed: they may have put another in its slot during the bar.
		take = { { name = s.item, count = 1, slot = slot, metadata = data and slot and kept or nil } },
		meta = { xel_smoke = habit },
	}, smoke_label(s))
	if not ok then
		return failed(player, reason)
	end
	habits[id] = habit -- the character's own copy changes a moment later
	if not able(player) or lit[id] then
		return
	end
	reminded[id] = nil
	burn(player, s, data, s.seconds)
	local feel = pair("smokes", s.name)[2]
	if s.weed then
		player:notify(say("litWeed", { feel = feel, purity = data.purity, effects = effects_words(data) }), "info")
		smelled(player)
	else
		player:notify(say("lit", { feel = feel }), "info")
	end
end

-- The smokes lit straight from their item.
for _, s in smokes do
	if not s.tool and s.item ~= Config.weed then
		XEL.registerUsableItem(s.item, once(function(player, item)
			light(player, s, item)
		end))
	end
end

-- A tool (a pipe): they pick what to fill it with, of what they carry.
local tools = {}
for _, s in smokes do
	if s.tool then
		tools[s.tool] = tools[s.tool] or {}
		table.insert(tools[s.tool], s)
	end
end

for tool, fillings in tools do
	XEL.registerUsableItem(tool, once(function(player)
		if lit[player.citizenid] then
			return player:notify(say("already"), "warning")
		end
		local rows = {}
		for i, s in fillings do
			local count = player:itemCount(s.item)
			if count > 0 then
				table.insert(rows, { label = smoke_label(s), description = item_label(s.item), right = `x {count}`, icon = s.icon, value = i })
			end
		end
		if #rows == 0 then
			return player:notify(say("nothingFor"), "warning")
		end
		local choice = #rows == 1 and rows[1].value or player:menu({ title = say("fillWhat"), items = rows })
		local s = choice and fillings[choice]
		if not s then
			return
		end
		local item
		if s.weed and s.item == Config.weed then
			item = pick_weed(player, 1, say("fillWhat"))
			if not item then
				return
			end
		end
		light(player, s, item)
	end))
end

---------------------------------------------------------------------------
-- Rolling
---------------------------------------------------------------------------

local function roll(player, s, wrap)
	local need = math.max(1, XEL.int(s.roll.weed, 1) or 1)
	if not able(player) then
		return player:notify(say("unable"), "error")
	elseif not XEL.cooldown(player.source, "xel_smoke:use", Config.pause) then
		return player:notify(say("slowDown"), "warning")
	end
	local stack = pick_weed(player, need, say("rollWhat"))
	if not stack then
		if #weed_stacks(player, need) == 0 then
			player:notify(say("noWeed", { count = need, item = item_label(Config.weed) }), "warning")
		end
		return
	end
	local most = math.min(Config.maxRoll, player:itemCount(wrap), stack.count // need)
	if most < 1 then
		return player:notify(say("noWeed", { count = need, item = item_label(Config.weed) }), "warning")
	end
	local count = 1
	if most > 1 then
		local form = player:input({
			title = smoke_label(s),
			text = say("howMany"),
			fields = { { name = "count", label = say("count"), type = "number", min = 1, max = most, default = 1, required = true } },
		})
		count = form and XEL.int(form.count, 1, most)
		if not count then
			return
		end
	end
	local done = player:progress({
		label = say("rolling"),
		ms = math.max(0, Config.rollMs) * math.min(count, 4),
		stop = function() return not able(player) end,
	})
	if not done then
		return player:notify(say("stopped"))
	elseif not able(player) then
		return
	end
	-- The weed, the wraps and what they make in one step. Exactly the stack they
	-- picked: they may have put a weaker one in its slot since.
	local ok, reason = player:exchange({
		take = {
			{ name = wrap, count = count },
			{ name = Config.weed, count = count * need, slot = XEL.int(stack.slot, 1), metadata = stack.metadata or {} },
		},
		give = { { name = s.item, count = count, metadata = weed_data(stack.metadata) } },
	}, say("rolling"))
	if not ok then
		return failed(player, reason)
	end
	player:notify(say("rolled", { count = count, item = smoke_label(s) }), "success")
end

for _, s in smokes do
	if type(s.roll) == "table" and type(s.roll.wrap) == "string" then
		local wrap = s.roll.wrap
		XEL.registerUsableItem(wrap, once(function(player)
			roll(player, s, wrap)
		end))
	end
end

---------------------------------------------------------------------------
-- Packs
---------------------------------------------------------------------------

for name, def in Config.items do
	if type(def.gives) == "table" and type(def.gives[1]) == "string" then
		local into, count = def.gives[1], math.max(1, XEL.int(def.gives[2], 1) or 1)
		XEL.registerUsableItem(name, once(function(player, item)
			if not able(player) then
				return player:notify(say("unable"), "error")
			elseif not XEL.cooldown(player.source, "xel_smoke:use", Config.pause) then
				return player:notify(say("slowDown"), "warning")
			end
			local slot = type(item) == "table" and XEL.int(item.slot, 1) or nil
			local ok, reason = player:exchange({
				take = { { name = name, count = 1, slot = slot } },
				give = { { name = into, count = count } },
			}, item_label(name))
			if not ok then
				return failed(player, reason)
			end
			player:notify(say("opened", { count = count, item = item_label(into) }), "success")
		end))
	end
end

---------------------------------------------------------------------------
-- Putting it out, and passing it on
---------------------------------------------------------------------------

XEL.registerCommand("putout", {
	help = function() return say("putoutHelp") end,
	playersOnly = true,
}, function(ctx)
	local p = ctx.player
	if not p or not lit[p.citizenid] then
		return ctx.reply(say("notLit"))
	end
	out(p.citizenid, "put")
end)

-- To `target`, who says yes or no; what is left of it burns on for them.
local passing = {}
local function pass(player, target)
	local id = player.citizenid
	local l = lit[id]
	if not l then
		return player:notify(say("notLit"), "warning")
	elseif not target or not target.source or target == player then
		return player:notify(say("passNobody"), "warning")
	elseif passing[id] or passing[target.citizenid] then
		return
	elseif lit[target.citizenid] then
		return player:notify(say("passBusy"), "warning")
	elseif not able(player) or not able(target) or not player:isNear(target, Config.pass + 1) then
		return player:notify(say("passNobody"), "warning")
	elseif not XEL.cooldown(player.source, "xel_smoke:pass", Config.pause) then
		return player:notify(say("slowDown"), "warning")
	end
	passing[id], passing[target.citizenid] = true, true
	local ok, yes = pcall(target.confirm, target, say("passAsk", { name = player.firstname or player.name or "?", item = smoke_label(l.s) }), say("passAskText"))
	passing[id], passing[target.citizenid] = nil, nil
	if not ok then
		error(yes, 0)
	end
	-- They may have smoked it down, put it out, walked off or lit their own meanwhile.
	if lit[id] ~= l then
		return
	elseif not yes then
		return player:notify(say("passNo"), "info")
	elseif lit[target.citizenid] then
		return player:notify(say("passBusy"), "warning")
	elseif not able(player) or not able(target) or not player:isNear(target, Config.pass + 1) then
		return player:notify(say("passNobody"), "warning")
	end
	local left = l.till - now()
	if left < 1 then
		return out(id, "burnt")
	end
	out(id, "passed")
	burn(target, l.s, l.data, left)
	player:notify(say("passed", { item = smoke_label(l.s) }), "success")
	target:notify(say("got", { item = smoke_label(l.s) }), "success")
	if l.s.weed then
		smelled(target)
	end
end

if Config.pass > 0 then
	XEL.registerAction("xel_smoke_pass", {
		label = function() return say("passLabel") end,
		description = function() return say("passHelp") end,
		everyone = true,
		target = "player",
		reach = math.clamp(Config.pass, 1, 15),
		icon = "smoke",
	}, pass)

	XEL.registerCommand("pass", {
		help = function() return say("passCommandHelp") end,
		playersOnly = true,
	}, function(ctx)
		local p = ctx.player
		if not p or not p.source then
			return
		end
		local nearest, best = nil, math.huge
		local here = p:position()
		for _, other in XEL.nearbyPlayers(p.source, Config.pass) do
			local d = here and other:position() and XEL.distance(here, other:position()) or 0
			if d < best then
				nearest, best = other, d
			end
		end
		pass(p, nearest)
	end)
end

---------------------------------------------------------------------------
-- Tobacconists
---------------------------------------------------------------------------

local function here(player, place): boolean
	local who = player.source and record(player.source)
	local reach = math.max(Config.reach, (tonumber(place.data and place.data.radius) or 0) + 3)
	return able(player) and who ~= nil and type(who.car) ~= "table" and player:isNear(place, reach)
end

local function shop(player, place)
	while here(player, place) do
		local items = {}
		for i, line in Config.shop.items do
			table.insert(items, {
				label = item_label(line.name),
				right = XEL.money(line.price),
				icon = (line.name:find("pipe") or line.name:find("cig")) and "smoke" or "bag",
				value = i,
			})
		end
		local choice = player:menu({ title = place.label, items = items })
		local line = choice and Config.shop.items[choice]
		if not line then
			return
		elseif not here(player, place) then
			return player:notify(say("walkedAway"), "warning")
		end
		local form = player:input({
			title = item_label(line.name),
			text = say("howMany"),
			fields = { { name = "count", label = say("count"), type = "number", min = 1, max = 20, default = 1, required = true } },
		})
		local count = form and XEL.int(form.count, 1, 20)
		if count then
			if not here(player, place) then
				return player:notify(say("walkedAway"), "warning")
			end
			-- The price is ours, never the game's: they pay only if it fits, and get it only if they paid.
			local total, reason = player:buy({ { name = line.name, count = count, price = line.price } }, Config.shop.account, say("buyReason"))
			if not total then
				failed(player, reason)
			else
				player:notify(say("bought", { count = count, item = item_label(line.name), price = XEL.money(total) }), "success")
			end
		end
	end
end

XEL.registerPlaceType("tobacconist", {
	label = function() return say("shop") end,
	prompt = function() return say("shopPrompt") end,
	description = function() return say("shopHelp") end,
	radius = 2,
	icon = "smoke",
}, once(shop))

---------------------------------------------------------------------------
-- Going down, and leaving
---------------------------------------------------------------------------

XEL.on("playerDown", function(player)
	local id = player.citizenid
	out(id, "down")
	highs[id] = nil
	show(id, player)
end)

XEL.on("playerUnloaded", function(player, _, source)
	local id = player.citizenid
	-- `player.source` is empty by now. Back at the list, their next character must not get this one's screen or gesture.
	net.emit(source, "xel_smoke:fx", false, 0, false)
	net.emit(source, "xel_smoke:act", false)
	local l = lit[id]
	if l then
		lit[id] = nil
		let_go(player, l)
	end
	highs[id] = nil
	habits[id] = nil
	shown[id] = nil
	reminded[id] = nil
	busy[id] = nil
	passing[id] = nil
end)
