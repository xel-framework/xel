-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Taking the products, from the inventory. The doses, the toxicity that decays, the mix that counts more, the warning,
-- the drain and the overdose, the heal, armour, regen and crash, the screen and the stamina: from #46 by BlackPhantomm
-- (xel_drugs), put on this resource's products. What changes here: a dose goes with the purity and the effects kept
-- with the item, as the bench, the table and the mixer write them.
-- Everything is decided here: a player's game is only told what to show and what to set its health to.

local say, label_of = Grow.say, Grow.label_of
local record = player -- the platform's player(id): elsewhere `player` is a character
local KEY = "xel_grow_use" -- the character's toxicity: {tox, at, last, lastAt}, times in os.time()

-- Up, free, and still the character the server knows by this number. In a car too, as in #46.
local function able(player): boolean
	return player.source ~= nil
		and XEL.getPlayer(player.source) == player
		and not player.metadata.isDead
		and not player.metadata.cuffed
end

local function on_foot(player): boolean
	local r = player.source and record(player.source)
	return r ~= nil and type(r.car) ~= "table"
end

-- The stack in `slot` now, if it is still `name`: they may have moved stacks about during the bar.
local function stack_in(player, name: string, slot: number?)
	if not slot then
		return nil
	end
	local inventory = player:getInventory()
	for _, item in inventory and inventory.items or {} do
		if item.slot == slot then
			return item.name == name and item or nil
		end
	end
	return nil
end

-- 0 to 100: what the item says, or Config.use.purity for one that says nothing.
local function purity_of(item): number
	local metadata = type(item) == "table" and item.metadata
	local pure = type(metadata) == "table" and tonumber(metadata.purity)
	if not pure or pure ~= pure then
		pure = Config.use.purity
	end
	return math.clamp(math.floor(pure), 0, 100)
end

local function round(n: number, places: number): number
	local f = 10 ^ places
	return math.floor(n * f + 0.5) / f
end

-- What a dose of `name` does, with these effects (a set of keys of Config.effects) at this purity: the product's own
-- numbers, the effects' on top, then the purity. Nil for a product that can't be taken.
local function dose_of(name: string, set, purity: number)
	local d = Config.doses[name]
	if not d then
		return nil
	end
	local p = math.clamp(purity, 0, 100) / 100
	local scale = Config.use.lowest + (1 - Config.use.lowest) * p
	local heal, armour, tox, longer = d.heal or 0, d.armour or 0, d.tox or 0, 0
	local stamina, pace = d.stamina or 1, 1
	local filter, strength = d.filter, d.filter and (d.strength or 0.5) or 0
	local keys = {}
	for key in set do
		table.insert(keys, key)
	end
	table.sort(keys) -- the same effects give the same dose, whatever order they came in
	for _, key in keys do
		local f = Config.felt[key]
		if f then
			heal += f.heal or 0
			armour += f.armour or 0
			tox += f.tox or 0
			longer += f.longer or 0
			stamina *= f.stamina or 1
			pace *= f.pace or 1
			if f.filter and (f.strength or 0.5) > strength then
				filter, strength = f.filter, f.strength or 0.5
			end
		end
	end
	return {
		name = name,
		heal = math.max(0, math.floor(heal * p)),
		armour = math.max(0, math.floor(armour * p)),
		regen = math.max(0, (d.regen or 0) * p),
		tox = round(math.max(0, tox) * (1 + Config.use.dirty * (1 - p)), 1),
		seconds = math.max(0, math.floor((d.seconds or 0) * math.max(0, 1 + longer) * scale + 0.5)),
		crash = d.crash,
		filter = filter or false,
		strength = filter and round(math.clamp(strength * scale, 0, 1), 2) or 0,
		stamina = stamina ~= 1 and round(math.clamp(stamina, 0, 3), 2) or false,
		pace = pace ~= 1 and round(math.clamp(pace, 0.5, 1.15), 2) or false,
		gesture = d.gesture,
	}
end

---------------------------------------------------------------------------
-- Toxicity
---------------------------------------------------------------------------

local minds = {} -- citizen id -> {tox, at, last, lastAt}, once read or written this session

local function mind(player)
	local m = minds[player.citizenid]
	if not m then
		local saved = player.metadata[KEY]
		m = type(saved) == "table" and saved or {}
		minds[player.citizenid] = m
	end
	return m
end

-- It goes down with time, so nothing needs writing until the next dose.
local function tox_of(m): number
	local tox, at = tonumber(m.tox), tonumber(m.at)
	if not tox or not at then
		return 0
	end
	return math.max(0, tox - Config.use.toxicity.decay * math.max(0, os.time() - at) / 60)
end

---------------------------------------------------------------------------
-- What their game shows
---------------------------------------------------------------------------

local active = {} -- citizen id -> {player, dose, till, over, carry}: while a dose or toxicity still acts

local function show(player, d)
	if not player.source then
		return
	elseif d then
		net.emit(player.source, "xel_grow:dose", d.filter, d.strength, d.stamina, d.pace)
	else
		net.emit(player.source, "xel_grow:dose", false)
	end
end

-- Health up or down by `amount`, in the game's points. It never kills: only an overdose does. The figures are their
-- game's own claim (platform build 197 and later); without them nothing happens.
local function nudge(player, amount: number)
	local r = player.source and record(player.source)
	local hp, most = r and tonumber(r.health), r and tonumber(r.max_health)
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
	net.emit(player.source, "xel_grow:health", to)
end

local function add_armour(player, amount: number)
	-- Armour is what a bulletproof vest has, where xel_character looks after it: a dose adds to that for a while.
	local asked, theirs = pcall(call, "xel_character", "armour", player.source, amount)
	if asked and theirs ~= nil then
		return
	end
	local r = player.source and record(player.source)
	local now_ = r and tonumber(r.armour)
	if not now_ then
		return
	end
	local to = math.min(now_ + amount, Config.use.maxArmour)
	if to > now_ then
		net.emit(player.source, "xel_grow:armour", to)
	end
end

local function overdose(player)
	active[player.citizenid] = nil
	show(player, nil)
	player:notify(say("overdose"), "error")
	if player.source then
		net.emit(player.source, "xel_grow:overdose") -- their game reports the death, and the core takes it from there
	end
end

set_interval(1000, function()
	local t = now()
	local tox_cfg = Config.use.toxicity
	for id, s in table.clone(active) do
		local p = s.player
		if not p.source or XEL.getPlayer(p.source) ~= p or p.metadata.isDead then
			active[id] = nil
			continue
		end
		local tox = tox_of(mind(p))
		local d = s.dose
		local rate = 0
		local crashing = d.crash ~= nil and t >= s.till and t < s.till + d.crash[1]
		if t < s.till then
			rate += d.regen
		else
			if not s.over then
				s.over = true
				show(p, nil)
			end
			if crashing then
				rate -= d.crash[2]
			end
		end
		if tox >= tox_cfg.drain then
			rate -= tox_cfg.drainPerSecond
		end
		s.carry += rate
		local whole = if s.carry >= 0 then math.floor(s.carry) else math.ceil(s.carry)
		if whole ~= 0 then
			s.carry -= whole
			nudge(p, whole)
		end
		if t >= s.till and not crashing and tox < tox_cfg.drain then
			active[id] = nil
		end
	end
end)

---------------------------------------------------------------------------
-- A dose
---------------------------------------------------------------------------

local function effects_words(name: string, item, set): string
	local metadata = type(item) == "table" and item.metadata
	if type(metadata) == "table" and type(metadata.effects) == "string" and metadata.effects ~= "" then
		return metadata.effects .. ". "
	end
	local words = {}
	for key in set do
		table.insert(words, Grow.effect_label(key))
	end
	table.sort(words)
	return #words > 0 and table.concat(words, ", ") .. ". " or ""
end

local function take(player, name: string, item)
	if not able(player) then
		return player:notify(say("unable"), "error")
	elseif not XEL.cooldown(player.source, "xel_grow:use", Config.use.pause) then
		return player:notify(say("slowDown"), "warning")
	end
	local metadata = type(item) == "table" and item.metadata or nil
	local set = Grow.effects_of(name, metadata)
	local pure = purity_of(item)
	local d = dose_of(name, set, pure)
	if not d then
		return
	end
	local gesture = d.gesture and on_foot(player)
	if gesture then
		Grow.gesture(player, d.gesture)
	end
	local done = player:progress({
		label = say("taking", { item = label_of(name) }),
		ms = math.max(0, Config.use.seconds) * 1000,
		stop = function() return not able(player) end,
	})
	if gesture and player.source then
		net.emit(player.source, "xel_grow:act", false)
	end
	if not done then
		return player:notify(say("putAway"))
	elseif not able(player) then
		return
	end
	-- After the wait: the dose of the stack that is there now, the one the exchange takes from.
	local slot = type(item) == "table" and XEL.int(item.slot, 1) or nil
	local now_item = stack_in(player, name, slot)
	if slot and not now_item then
		return player:notify(Grow.why_not("not_enough_items"), "error")
	elseif now_item then
		item = now_item
		set = Grow.effects_of(name, item.metadata)
		pure = purity_of(item)
		d = dose_of(name, set, pure) :: any
	end
	local m = mind(player)
	local before = tox_of(m)
	local add = d.tox
	local t = os.time()
	if m.last and m.last ~= name and t - (tonumber(m.lastAt) or 0) <= Config.use.toxicity.mixSeconds then
		add *= Config.use.toxicity.mix
	end
	local after = before + add
	local new = { tox = round(after, 1), at = t, last = name, lastAt = t }
	-- The dose and what it leaves in them, in one step: no toxicity without the item gone, and the other way round. The
	-- stack they used, for its purity and its effects: another one may be purer, or mixed otherwise.
	local ok, reason = player:exchange({ take = { { name = name, count = 1, slot = slot } }, meta = { [KEY] = new } }, label_of(name))
	if not ok then
		return player:notify(Grow.why_not(reason), "error")
	end
	minds[player.citizenid] = new
	if after >= Config.use.toxicity.lethal then
		return overdose(player)
	end
	if Config.use.body then
		if d.heal >= 1 then
			nudge(player, d.heal)
		end
		if d.armour >= 1 then
			add_armour(player, d.armour)
		end
		active[player.citizenid] = { player = player, dose = d, till = now() + d.seconds, carry = 0 }
		show(player, d)
	end
	local feelings = Grow.texts().feelings or Config.text.en.feelings
	player:notify(say("feel", {
		feeling = feelings[name] or Config.text.en.feelings[name] or label_of(name),
		effects = effects_words(name, item, set),
		purity = pure,
	}), "info")
	if after >= Config.use.toxicity.warn and before < Config.use.toxicity.warn then
		player:notify(say("warn"), "warning")
	end
end

local using = {}
for name in Config.doses do
	XEL.registerUsableItem(name, function(player, item)
		local id = player.citizenid
		if using[id] then
			return
		end
		using[id] = true
		local ok, problem = pcall(take, player, name, item)
		using[id] = nil
		if not ok then
			error(problem, 0)
		end
	end)
end

-- Down, the effects end and the toxicity starts again from nothing.
XEL.on("playerDown", function(player)
	active[player.citizenid] = nil
	show(player, nil)
	local fresh = { tox = 0, at = os.time() }
	minds[player.citizenid] = fresh
	local ok, reason = player:setMeta(KEY, fresh)
	if not ok then
		print(`xel_grow: {player.citizenid} went down: {reason}`)
	end
end)

XEL.on("playerUnloaded", function(player)
	active[player.citizenid] = nil
	minds[player.citizenid] = nil
	using[player.citizenid] = nil
end)

-- For the tests and other scripts: what a dose of `product` does with these effects (keys joined by `+`, nil for its
-- own) at this purity (nil: Config.use.purity). Nothing is taken.
provide("dosePreview", function(product: string, effects: string?, purity: number?)
	if not Config.products[product] and not Config.doses[product] then
		return nil
	end
	local set = Grow.effects_of(product, effects and { mix = effects } or nil)
	return dose_of(product, set, tonumber(purity) or Config.use.purity)
end)
