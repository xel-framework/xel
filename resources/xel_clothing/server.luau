-- The clothes shop: a place of type "clothing". What one tries on is worn at once and
-- paid for at the end. The clothes are kept with the character, as hashes of this
-- server's own list: nothing a player's game sends is ever worn or charged.

local platform_player = player -- the platform's own record: {pos, car, ...}
local ORDER = { "top", "jacket", "whole", "legs", "shoes", "hat", "eyes", "face", "wrist", "neck" }
-- What takes the place of what, when it is put on.
local INSTEAD = { whole = { "top", "legs" }, top = { "whole" }, legs = { "whole" } }

local able = {} -- player number -> their game can wear clothes; nil: not heard yet
local shopping = {} -- player number -> true

local function texts()
	return Config.text[XEL.language(Config.locale)] or Config.text.en
end

local function say(key: string, values): string
	return (((texts()[key] or Config.text.en[key] or key):gsub("{(%w+)}", values or {})))
end

local function named(kind: string, name: string): string
	return texts()[kind][name] or Config.text.en[kind][name] or name
end

-- sex -> slot -> {{type, number, colours = {hash}}}, and which slot a hash is for.
local styles, slot_of = { m = {}, f = {} }, { m = {}, f = {} }
for sex, slots in Clothes do
	for slot, types in slots do
		local list = {}
		for _, t in types do
			for i = 2, #t do
				local colours = t[i]:split(" ")
				table.insert(list, { type = t[1], number = i - 1, colours = colours })
				for _, hash in colours do
					slot_of[sex][hash] = slot
				end
			end
		end
		styles[sex][slot] = list
	end
end

local function sex_of(player): string
	return player.sex == "f" and "f" or "m"
end

local function same_model(a: any, b: string): boolean
	return type(a) == "string" and a:lower():gsub("^0+", "") == b:lower():gsub("^0+", "")
end

-- Any body can wear what is chosen: its own clothes come off first (FasterMP's replace).
local function dressable(player): boolean
	return type(player.model) == "string" and player.model:match("^%x+$") ~= nil
end

-- slot -> hash: only what this server still knows, for their sex.
local function worn(player)
	local saved, out = player:getMeta("clothes"), {}
	for slot, hash in type(saved) == "table" and saved or {} do
		if slot_of[sex_of(player)][hash] == slot then
			out[slot] = hash
		end
	end
	return out
end

-- What they wear is the whole look: the body's own clothes come off, so what was taken off
-- is gone too. `strip` is kept for the message's shape; the game takes off by itself now.
local function wear(player, clothes, strip: boolean)
	if not player.source or not dressable(player) then
		return
	end
	local items = {}
	for _, slot in ORDER do -- what is under, first
		if clothes[slot] then
			table.insert(items, clothes[slot])
		end
	end
	net.emit(player.source, "xel_clothing:wear", player.model, items, strip)
end

local function price_of(slot: string): number
	return Config.prices[slot] or 0
end

-- What has to be paid: what is worn now and wasn't before. Taking off is free, and so is
-- the plain outfit given to someone who came in their body's own clothes (`given`).
local function bill(before, draft, given): number
	local total = 0
	for slot, hash in draft do
		if before[slot] ~= hash and not (given and given[slot] == hash) then
			total += price_of(slot)
		end
	end
	return total
end

local function changed(before, draft): boolean
	for _, slot in ORDER do
		if before[slot] ~= draft[slot] then
			return true
		end
	end
	return false
end

local function near(player, place): boolean
	local p = player.source and platform_player(player.source)
	return p ~= nil
		and p.pos ~= nil
		and type(p.car) ~= "table"
		and not player.metadata.isDead
		and not player.metadata.cuffed
		and XEL.distance(p.pos, place) <= Config.reach
end

local function put_on(draft, slot: string, hash: string): boolean
	draft[slot] = hash
	local off = false
	for _, other in INSTEAD[slot] or {} do
		off = off or draft[other] ~= nil
		draft[other] = nil
	end
	return off
end

-- The colours of one style. Each is worn as it is chosen.
local function colours(player, place, draft, slot: string, style, title: string)
	local at = table.find(style.colours, draft[slot]) or 1
	while near(player, place) do
		local items = {}
		for i, hash in style.colours do
			items[i] = { label = say("colour", { n = i }), icon = draft[slot] == hash and "check" or nil, value = i }
		end
		local choice = player:menu({ title = title, subtitle = say("tryHint"), items = items, at = at })
		if not choice then
			return
		end
		at = choice
		wear(player, draft, put_on(draft, slot, style.colours[choice]))
	end
end

-- Everything for one part of the body.
local function part(player, place, draft, slot: string)
	local list = styles[sex_of(player)][slot]
	local at = nil
	while near(player, place) do
		local items = {}
		if draft[slot] then
			items[1] = { label = say("takeOff"), icon = "cross", value = "off" }
		end
		local first = #items
		for i, style in list do
			local mine = table.find(style.colours, draft[slot]) ~= nil
			if mine and not at then
				at = first + i
			end
			items[first + i] = {
				label = say("style", { type = named("types", style.type), n = style.number }),
				right = #style.colours > 1 and say("colours", { n = #style.colours }) or nil,
				icon = mine and "check" or nil,
				value = i,
			}
		end
		local choice = player:menu({ title = named("slots", slot), subtitle = XEL.money(price_of(slot)), items = items, at = at or 1 })
		if not choice or not near(player, place) then
			return
		end
		if choice == "off" then
			draft[slot] = nil
			wear(player, draft, true)
			at = nil
		else
			local style = list[choice]
			at = first + choice
			if not table.find(style.colours, draft[slot]) then
				wear(player, draft, put_on(draft, slot, style.colours[1]))
			end
			if #style.colours > 1 then
				colours(player, place, draft, slot, style, items[at].label)
			end
			at = (draft[slot] and 1 or 0) + choice
		end
	end
end

-- Pays and keeps it. True when they are done.
local function pay(player, before, draft, given): boolean
	local total = bill(before, draft, given)
	if total > 0 then
		local ways = {}
		for _, account in Config.accounts do
			table.insert(ways, { value = account, label = `{say(account)} ({XEL.money(player:getMoney(account))})` })
		end
		local form = player:input({
			title = say("pay", { price = XEL.money(total) }),
			fields = { { name = "account", label = say("payWith"), type = "select", options = ways, default = ways[1].value, required = true } },
		})
		if not form then
			return false
		end
		local ok, why = player:removeMoney(form.account, total, say("reason"))
		if not ok then
			player:notify(say(why == "not_enough_money" and "poor" or "failed"), "error")
			return false
		end
	end
	local ok, why = player:setMeta("clothes", next(draft) and draft or nil)
	if not ok then
		print(`clothes of {player.citizenid} not saved: {why}`)
		if total > 0 then
			player:addMoney("bank", total, say("refund"))
		end
		player:notify(say("failed"), "error")
		return false
	end
	player:notify(say("bought"), "success")
	return true
end

-- The plain clothes (first style and colour of each slot of Config.basic) for a sex.
local function basic(sex: string)
	local out = {}
	for _, slot in Config.basic do
		local list = styles[sex][slot]
		if list and list[1] then
			out[slot] = list[1].colours[1]
		end
	end
	return out
end

local function shop(player, place)
	if not dressable(player) then
		return player:notify(say("failed"), "error")
	end
	local before = worn(player)
	local draft = table.clone(before)
	-- In their body's own clothes: the first piece changed takes all of those off, so they
	-- start from plain clothes, free, instead of a bare body.
	local given = nil
	if next(before) == nil then
		given = basic(sex_of(player))
		draft = table.clone(given)
	end
	local at, kept = 1, false
	while near(player, place) do
		local items = {}
		if changed(before, draft) and not (given and not changed(given, draft)) then
			local total = bill(before, draft, given)
			table.insert(items, { label = total > 0 and say("pay", { price = XEL.money(total) }) or say("keep"), icon = "check", value = "pay" })
			table.insert(items, { label = say("undo"), icon = "cross", value = "undo" })
		end
		for _, slot in ORDER do
			if styles[sex_of(player)][slot] then
				table.insert(items, { label = named("slots", slot), right = draft[slot] and say("worn") or XEL.money(price_of(slot)), value = slot })
			end
		end
		local choice = player:menu({
			title = place.label,
			subtitle = say("purse", { cash = XEL.money(player:getMoney("cash")), bank = XEL.money(player:getMoney("bank")) }),
			items = items,
			at = math.min(at, #items),
		})
		if not choice then
			break
		elseif choice == "undo" then
			draft = table.clone(given or before)
			wear(player, draft, true)
			at = 1
		elseif choice == "pay" then
			if near(player, place) and pay(player, before, draft, given) then
				kept = true
				break
			end
		else
			part(player, place, draft, choice)
			at = 1
		end
	end
	if not kept and changed(given or before, draft) then
		wear(player, before, true)
		if player.source then
			player:notify(say("putBack"), "info")
		end
	end
end

XEL.registerPlaceType("clothing", {
	label = function() return say("shop") end,
	prompt = function() return say("shopPrompt") end,
	icon = "blip_store_clothes",
	ped = "s_f_x_aa_shopkeeperclothingmid_00", -- who stands there, where sixm can show them
	radius = 2,
}, function(player, place)
	local source = player.source
	if able[source] ~= true then
		return player:notify(say("old"), "warning")
	end
	if shopping[source] then
		return
	end
	shopping[source] = true
	local ok, why = pcall(shop, player, place)
	shopping[source] = nil
	if not ok then
		error(why, 0)
	end
end)

-- Their game is ready: what it can do, and what they wear.
net.on("xel_clothing:hello", function(source, can)
	able[source] = can == true
	local player = XEL.getPlayer(source)
	if player and XEL.cooldown(source, "clothes", 1) then
		wear(player, worn(player), false)
	end
end)

XEL.on("playerLoaded", function(player)
	wear(player, worn(player), false)
end)
XEL.on("playerUnloaded", function(_, _, source)
	shopping[source] = nil
	net.emit(source, "xel_clothing:wear", "", {}, false)
end)
on("player_left", function(p)
	able[p.id], shopping[p.id] = nil, nil
end)

-- The creator of xel_core dresses new characters from this list: what can be chosen, by sex,
-- for the parts of Config.creator, with names in the server's language. Sent at start and
-- whenever the core asks (it may start after this one).
local function catalogue()
	local out = {}
	for _, sex in { "m", "f" } do
		local slots = {}
		for _, slot in Config.creator do
			local list = styles[sex][slot]
			if list then
				local options = {}
				for i, style in list do
					options[i] = { label = say("style", { type = named("types", style.type), n = style.number }), colours = style.colours }
				end
				table.insert(slots, { id = slot, label = named("slots", slot), optional = table.find(Config.basic, slot) == nil, styles = options })
			end
		end
		out[sex] = { slots = slots, basic = basic(sex) }
	end
	return out
end

local sent = nil
local function offer()
	sent = sent or catalogue()
	emit("xel_clothing:catalogue", sent)
end
on("xel_clothing:catalogue_wanted", offer)
set_timeout(0, offer)
