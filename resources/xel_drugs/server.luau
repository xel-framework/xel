-- Dealers who sell, buyers who pay dirty money, and what a dose does. Made by BlckPhantom.
-- Everything is decided here: a player's game only says which row they chose, and it is
-- told what to show and what to set their health to.

local record = player -- the platform's player(id): elsewhere `player` is a character

local function texts()
	return Config.text[XEL.language(Config.locale)] or Config.text.en
end

local function say(key: string, values): string
	return (((texts()[key] or Config.text.en[key]):gsub("{(%w+)}", values or {})))
end

-- {name, effect} of a drug, and {name, description} of an item this resource makes.
local function drug_text(name: string)
	local list = texts().drugs or {}
	return list[name] or Config.text.en.drugs[name] or { name, name }
end

local function item_text(name: string)
	local list = texts().items or {}
	return list[name] or Config.text.en.items[name] or { name, "" }
end

local drugs = {} -- the enabled ones, in order
local by_name = {}
for _, d in Config.drugs do
	if d.enabled ~= false and type(d.item) == "string" then
		table.insert(drugs, d)
		by_name[d.name] = d
		if d.weight then
			XEL.registerItem(d.item, {
				label = function() return item_text(d.item)[1] end,
				description = function() return item_text(d.item)[2] end,
				weight = d.weight,
			})
		end
	end
end

local function label(d): string
	return drug_text(d.name)[1]
end

-- What players read when a change is refused.
local WORDS = {
	not_enough_items = "gone",
	not_enough_money = "poor",
	too_heavy = "heavy",
	no_room = "heavy",
}

local function failed(player, reason: string?)
	if not WORDS[reason] then
		print(`xel_drugs: {player.citizenid}: {reason}`)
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

-- Able, on foot and close to the place.
local function here(player, place): boolean
	local who = player.source and record(player.source)
	local reach = math.max(Config.reach, (tonumber(place.data and place.data.radius) or 0) + 3)
	return able(player) and who ~= nil and who.zone == 0 and type(who.car) ~= "table" and player:isNear(place, reach)
end

-- A number from 1 to `most`, or nil when they closed the form.
local function how_many(player, d, most: number): number?
	local form = player:input({
		title = label(d),
		text = say("howMany"),
		fields = { { name = "count", label = say("count"), type = "number", min = 1, max = most, default = 1, required = true } },
	})
	return form and XEL.int(form.count, 1, most) or nil
end

-- One deal at a time for each character: two menus open at once would count the same stock twice.
local busy = {}
local function once(fn)
	return function(player, place)
		local id = player.citizenid
		if busy[id] then
			return
		end
		busy[id] = true
		local ok, problem = pcall(fn, player, place)
		busy[id] = nil
		if not ok then
			error(problem, 0)
		end
	end
end

---------------------------------------------------------------------------
-- Dealers
---------------------------------------------------------------------------

local function today(): number
	return os.time() // 86400
end

-- What dealers still sell them today. Kept with the character: `{day, count}`; and here, because the
-- character's copy of it changes a moment after the purchase.
local days = {} -- citizen id -> {day, count}

local function stock_left(player): number
	if Config.dailyStock <= 0 then
		return math.huge
	end
	local mine = days[player.citizenid] or player.metadata.xel_drugs_day
	local bought = type(mine) == "table" and mine.day == today() and tonumber(mine.count) or 0
	return math.max(0, Config.dailyStock - bought)
end

-- How many more of `d` they may carry, by the limits of this resource. Weight is the core's business.
local function room(player, d): number
	local all = 0
	for _, other in drugs do
		all += player:itemCount(other.item)
	end
	local one = Config.maxPerDrug > 0 and Config.maxPerDrug - player:itemCount(d.item) or math.huge
	local total = Config.maxTotal > 0 and Config.maxTotal - all or math.huge
	return math.max(0, math.min(one, total))
end

local function buy(player, place, d, count: number)
	if not here(player, place) then
		return player:notify(say("walkedAway"), "warning")
	elseif not XEL.cooldown(player.source, "xel_drugs:deal", Config.pause) then
		return player:notify(say("slowDown"), "warning")
	end
	-- The form may have been open for minutes: counted again.
	local left = stock_left(player)
	if count > left then
		return player:notify(say("soldOut"), "warning")
	elseif count > room(player, d) then
		return player:notify(say("tooMany"), "warning")
	end
	local deal = {
		give = { { name = d.item, count = count } },
		money = -(d.price * count),
		account = Config.buyAccount,
	}
	local day = { day = today(), count = Config.dailyStock - left + count }
	if Config.dailyStock > 0 then
		deal.meta = { xel_drugs_day = day }
	end
	local ok, reason = player:exchange(deal, say("buyReason"))
	if not ok then
		return failed(player, reason)
	end
	days[player.citizenid] = day
	player:notify(say("bought", { count = count, item = label(d), price = XEL.money(d.price * count) }), "success")
end

local function dealer(player, place)
	while here(player, place) do
		local left = stock_left(player)
		if left <= 0 then
			return player:notify(say("soldOut"), "warning")
		end
		local items = {}
		for _, d in drugs do
			table.insert(items, {
				label = label(d),
				description = say("each", { price = XEL.money(d.price) }),
				right = XEL.money(d.price),
				icon = d.icon,
				value = d.name,
			})
		end
		local choice = player:menu({
			title = place.label,
			subtitle = Config.dailyStock > 0 and say("stockLeft", { count = left }) or nil,
			items = items,
		})
		local d = choice and by_name[choice]
		if not d then
			return
		elseif not here(player, place) then
			return player:notify(say("walkedAway"), "warning")
		end
		local most = math.min(Config.maxPerDeal, stock_left(player), room(player, d))
		if most <= 0 then
			player:notify(say("tooMany"), "warning")
		else
			local count = how_many(player, d, most)
			if count then
				buy(player, place, d, count)
			end
		end
	end
end

if Config.places.dealer ~= false then
	XEL.registerPlaceType("drug_dealer", {
		label = function() return say("dealer") end,
		prompt = function() return say("dealerPrompt") end,
		description = function() return say("dealerHelp") end,
		radius = 2,
		blip = false, -- found by word of mouth
		group = "drugs",
	}, once(dealer))
end

---------------------------------------------------------------------------
-- Buyers
---------------------------------------------------------------------------

local cold = {} -- citizen id -> when buyers talk to them again, after a no
local offers = {} -- citizen id .. drug -> {each, till}: saying no and asking again gets the same price

set_interval(600000, function()
	local t = now()
	for id, till in table.clone(cold) do
		if t >= till then
			cold[id] = nil
		end
	end
	for key, offer in table.clone(offers) do
		if t >= offer.till then
			offers[key] = nil
		end
	end
end)

local function is_cold(player): boolean
	local till = cold[player.citizenid]
	return till ~= nil and now() < till
end

local function price_of(player, d): number
	local key = player.citizenid .. ":" .. d.name
	local offer = offers[key]
	if not offer or now() >= offer.till then
		local low = math.max(0, math.floor(d.sell[1]))
		offer = { each = math.random(low, math.max(low, math.floor(d.sell[2] or low))), till = now() + 120 }
		offers[key] = offer
	end
	return offer.each
end

-- The law on duty hears of it. Where (the place's name, as the admin gave it), not who: a witness
-- doesn't know names.
local function call_it_in(seller, place)
	for _, p in XEL.getPlayers() do
		if p ~= seller and p.job and p.job.onDuty and table.find(Config.police.types, p.job.type) then
			p:notify(say("alert", { place = place.name or place.label }), "warning", 10000)
		end
	end
end

local function sell(player, place, d, count: number)
	if not here(player, place) then
		return player:notify(say("walkedAway"), "warning")
	elseif is_cold(player) then
		return player:notify(say("cold"), "warning")
	elseif not XEL.cooldown(player.source, "xel_drugs:deal", Config.pause) then
		return player:notify(say("slowDown"), "warning")
	end
	if math.random() < Config.buyer.refuse then
		cold[player.citizenid] = now() + Config.buyer.refuseMinutes * 60
		return player:notify(say("refused"), "error")
	end
	local total = price_of(player, d) * count
	if not player:confirm(say("offer", { count = count, item = label(d), price = XEL.money(total) }), say("offerText")) then
		return
	elseif not here(player, place) then
		return player:notify(say("walkedAway"), "warning")
	end
	local ok, reason = player:exchange({
		take = { { name = d.item, count = count } },
		money = total,
		account = Config.sellAccount,
	}, say("sellReason"))
	if not ok then
		return failed(player, reason)
	end
	offers[player.citizenid .. ":" .. d.name] = nil
	player:notify(say("sold", { price = XEL.money(total) }), "success")
	if math.random() < Config.buyer.heat then
		player:notify(say("seen"), "warning")
		call_it_in(player, place)
	end
end

local function buyer(player, place)
	while here(player, place) do
		if is_cold(player) then
			return player:notify(say("cold"), "warning")
		end
		local items = {}
		for _, d in drugs do
			local count = player:itemCount(d.item)
			if count > 0 then
				table.insert(items, {
					label = `{count} x {label(d)}`,
					description = say("range", { low = XEL.money(d.sell[1]), high = XEL.money(d.sell[2] or d.sell[1]) }),
					icon = d.icon,
					value = d.name,
				})
			end
		end
		if #items == 0 then
			return player:notify(say("nothing"), "warning")
		end
		local choice = player:menu({ title = place.label, items = items })
		local d = choice and by_name[choice]
		if not d then
			return
		elseif not here(player, place) then
			return player:notify(say("walkedAway"), "warning")
		end
		local most = math.min(Config.maxPerDeal, player:itemCount(d.item))
		local count = most > 0 and how_many(player, d, most)
		if count then
			sell(player, place, d, count)
		end
	end
end

if Config.places.buyer ~= false then
	XEL.registerPlaceType("drug_buyer", {
		label = function() return say("buyer") end,
		prompt = function() return say("buyerPrompt") end,
		description = function() return say("buyerHelp") end,
		radius = 2,
		blip = false,
		group = "drugs",
	}, once(buyer))
end

---------------------------------------------------------------------------
-- Doses
---------------------------------------------------------------------------

-- Toxicity, kept with the character as `{tox, at, last, lastAt}` (times in os.time()). It goes down
-- with time, so nothing needs writing until the next dose.
local minds = {} -- citizen id -> that table, once read or written this session

local function mind(player)
	local m = minds[player.citizenid]
	if not m then
		local saved = player.metadata.xel_drugs
		m = type(saved) == "table" and saved or {}
		minds[player.citizenid] = m
	end
	return m
end

local function tox_of(m): number
	local tox, at = tonumber(m.tox), tonumber(m.at)
	if not tox or not at then
		return 0
	end
	return math.max(0, tox - Config.toxicity.decay * math.max(0, os.time() - at) / 60)
end

local active = {} -- citizen id -> {player, drug, till, crash, carry}: while a dose or toxicity still acts

local function show(player, d)
	if player.source then
		if d then
			net.emit(player.source, "xel_drugs:fx", d.filter or false, d.strength or 0.5, d.stamina or false)
		else
			net.emit(player.source, "xel_drugs:fx", false)
		end
	end
end

-- Health up or down by `amount`, in the game's points. It never kills: only an overdose does.
-- The figures are their game's own claim, read on 197 and later; older servers have none and nothing happens.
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
	net.emit(player.source, "xel_drugs:health", to)
end

local function add_armour(player, amount: number)
	local who = player.source and record(player.source)
	local now_ = who and tonumber(who.armour)
	if not now_ then
		return
	end
	local to = math.min(now_ + amount, Config.maxArmour)
	if to > now_ then
		net.emit(player.source, "xel_drugs:armour", to)
	end
end

local function overdose(player)
	active[player.citizenid] = nil
	show(player, nil)
	player:notify(say("overdose"), "error")
	if player.source then
		net.emit(player.source, "xel_drugs:overdose") -- their game reports the death, and the core takes it from there
	end
end

set_interval(1000, function()
	local t = now()
	for id, s in table.clone(active) do
		local p = s.player
		if not p.source or XEL.getPlayer(p.source) ~= p or p.metadata.isDead then
			active[id] = nil
			continue
		end
		local tox = tox_of(mind(p))
		local rate = 0
		if s.drug then
			if t < s.till then
				rate += (s.drug.regen or 0) * s.strength
			else
				if not s.over then
					s.over = true
					show(p, nil)
				end
				if s.drug.crash and t < s.till + s.drug.crash[1] then
					rate -= s.drug.crash[2]
				end
			end
		end
		if tox >= Config.toxicity.drain then
			rate -= Config.toxicity.drainPerSecond
		end
		s.carry += rate
		local whole = if s.carry >= 0 then math.floor(s.carry) else math.ceil(s.carry)
		if whole ~= 0 then
			s.carry -= whole
			nudge(p, whole)
		end
		local crashing = s.drug and s.drug.crash and t < s.till + s.drug.crash[1]
		if (not s.drug or t >= s.till) and not crashing and tox < Config.toxicity.drain then
			active[id] = nil
		end
	end
end)

local using = {}

-- 0 to 100: what the item says, or `Config.purity` for one that says nothing.
local function purity_of(item): number
	local metadata = type(item) == "table" and item.metadata
	return type(metadata) == "table" and XEL.int(metadata.purity, 0, 100) or math.clamp(Config.purity, 0, 100)
end

local function take(player, d, item)
	if not able(player) then
		return player:notify(say("unable"), "error")
	elseif not XEL.cooldown(player.source, "xel_drugs:use", Config.pause) then
		return player:notify(say("slowDown"), "warning")
	end
	local done = player:progress({
		label = say("taking", { item = label(d) }),
		ms = math.max(0, Config.useSeconds) * 1000,
		stop = function() return not able(player) end,
	})
	if not done then
		return player:notify(say("stopped"))
	elseif not able(player) then
		return
	end
	local m = mind(player)
	local before = tox_of(m)
	local add = d.tox or 0
	local t = os.time()
	if m.last and m.last ~= d.name and t - (tonumber(m.lastAt) or 0) <= Config.toxicity.mixSeconds then
		add *= Config.toxicity.mix
	end
	local after = before + add
	local new = { tox = math.floor(after * 10 + 0.5) / 10, at = t, last = d.name, lastAt = t }
	-- The dose and what it leaves in them, in one step: no toxicity without the item gone, and the other way round.
	-- The stack they used, for its purity: another one may be purer or weaker.
	local slot = type(item) == "table" and XEL.int(item.slot, 1) or nil
	local pure = purity_of(item)
	local ok, reason = player:exchange({ take = { { name = d.item, count = 1, slot = slot } }, meta = { xel_drugs = new } }, label(d))
	if not ok then
		return failed(player, reason)
	end
	minds[player.citizenid] = new
	if after >= Config.toxicity.lethal then
		return overdose(player)
	end
	local strength = pure / 100
	if Config.effects then
		if (d.heal or 0) * strength >= 1 then
			nudge(player, math.floor(d.heal * strength))
		end
		if (d.armour or 0) * strength >= 1 then
			add_armour(player, math.floor(d.armour * strength))
		end
		active[player.citizenid] = { player = player, drug = d, till = now() + (d.seconds or 0), carry = 0, strength = strength }
		show(player, d)
	end
	player:notify(say("feel", { effect = drug_text(d.name)[2], purity = pure }), "info")
	if after >= Config.toxicity.warn and before < Config.toxicity.warn then
		player:notify(say("warn"), "warning")
	end
end

for _, d in drugs do
	XEL.registerUsableItem(d.item, function(player, item)
		local id = player.citizenid
		if using[id] then
			return
		end
		using[id] = true
		local ok, problem = pcall(take, player, d, item)
		using[id] = nil
		if not ok then
			error(problem, 0)
		end
	end)
end

---------------------------------------------------------------------------
-- Going down, and leaving
---------------------------------------------------------------------------

XEL.on("playerDown", function(player)
	active[player.citizenid] = nil
	show(player, nil)
	local lost = {}
	if Config.loseOnDeath > 0 then
		for _, d in drugs do
			local count = math.floor(player:itemCount(d.item) * math.min(Config.loseOnDeath, 100) / 100)
			if count > 0 then
				table.insert(lost, { name = d.item, count = count, drug = d })
			end
		end
	end
	-- Toxicity starts again from nothing, and what they lose goes in the same step.
	local ok, reason = player:exchange({ take = lost, meta = { xel_drugs = { tox = 0, at = os.time() } } }, say("lostReason"))
	if not ok then
		print(`xel_drugs: {player.citizenid} went down: {reason}`)
		return
	end
	minds[player.citizenid] = { tox = 0, at = os.time() }
	for _, line in lost do
		player:notify(say("lost", { count = line.count, item = label(line.drug) }), "warning")
	end
end)

XEL.on("playerUnloaded", function(player)
	active[player.citizenid] = nil
	minds[player.citizenid] = nil
	days[player.citizenid] = nil
	busy[player.citizenid] = nil
	using[player.citizenid] = nil
end)
