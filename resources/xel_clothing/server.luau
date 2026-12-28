-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The clothes shop: a place of type "clothing". What one tries on is worn at once and
-- paid for at the end. The clothes are kept with the character, as hashes of this
-- server's own list: nothing a player's game sends is ever worn or charged.

local platform_player = player -- the platform's own record: {pos, car, ...}
local ORDER = { "top", "jacket", "whole", "legs", "socks", "shoes", "gloves", "hat", "eyes", "face", "wrist", "neck" }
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

-- Only the bodies of Config.bodies can wear what is chosen.
local function dressable(player): boolean
	return same_model(player.model, Config.bodies[sex_of(player)])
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

-- `strip`: something came off, and the game only puts on. Their body is set again first.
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
	net.emit(player.source, "xel_clothing:wear", Config.bodies[sex_of(player)], items, strip)
end

local LIKE = { gloves = "wrist", socks = "face", vest = "jacket", belt = "wrist", badge = "wrist", bag = "jacket", teeth = "neck" } -- an older configuration has no price for them
local function price_of(slot: string): number
	return Config.prices[slot] or Config.prices[LIKE[slot] or ""] or 0
end

-- What has to be paid: what is worn now and wasn't before. Taking off is free.
local function bill(before, draft): number
	local total = 0
	for slot, hash in draft do
		if before[slot] ~= hash then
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
local function pay(player, place, before, draft): boolean
	local total = bill(before, draft)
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
	if total > 0 then
		emit("xel:sale", { type = "clothing", total = total, place = place.id, x = place.x, y = place.y, z = place.z, buyer = player.citizenid })
	end
	player:notify(say("bought"), "success")
	return true
end

-- Someone with a face of their own is dressed by xel_character, on its screen. True when it took them.
local PARTS = {
	jacket = "jacket", top = "top", dress = "whole", legs = "legs", socks = "socks", shoes = "shoes", gloves = "gloves", hat = "hat", glasses = "eyes",
	mask = "face", neck = "neck", piercing = "neck", watch = "wrist", bracelet = "wrist", ring = "wrist",
	vest = "vest", belt = "belt", badge = "badge", bag = "bag", teeth = "teeth", grillz = "teeth", -- only on that screen
}
local function on_screen(player, place): boolean
	local prices = {}
	for part, slot in PARTS do
		prices[part] = price_of(slot)
	end
	local there, opened = pcall(call, "xel_character", "shop", player.source, prices, { id = place.id, type = place.type, x = place.x, y = place.y, z = place.z })
	if not there and type(call) == "function" and not tostring(opened):find("xel_character", 1, true) then
		print(`the character screen: {opened}`)
	end
	if there and opened == false then
		player:notify(say("failed"), "error")
	end
	return there and opened ~= nil
end

local function shop(player, place)
	if on_screen(player, place) then
		return
	end
	-- The looks of people of the street are sewn on: another body first.
	if not dressable(player) then
		if not player:confirm(say("bodyTitle"), say("bodyText")) or not near(player, place) then
			return
		end
		local ok = player:setModel(Config.bodies[sex_of(player)])
		if not ok then
			return player:notify(say("failed"), "error")
		end
		XEL.wait(1500)
	end
	local before = worn(player)
	local draft = table.clone(before)
	local at, kept = 1, false
	while near(player, place) do
		local items = {}
		if changed(before, draft) then
			local total = bill(before, draft)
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
			draft = table.clone(before)
			wear(player, draft, true)
			at = 1
		elseif choice == "pay" then
			if near(player, place) and pay(player, place, before, draft) then
				kept = true
				break
			end
		else
			part(player, place, draft, choice)
			at = 1
		end
	end
	if not kept and changed(before, draft) then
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
	ped = "s_f_x_aa_shopkeeperclothingmid_00", -- who stands there, where the platform can show them
	counter = true, -- the game's own person instead, where it has one
	radius = 2,
	group = "clothes",
	need = true,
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
