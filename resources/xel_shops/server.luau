-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Shops. A player's game only ever says "this line, that many": the item, its price
-- and whether they may have it are looked up here, and the core takes the money and
-- gives the items in one step.

local english = Config.text.en
-- The server's language, unless this config names another. Known once the core has
-- answered, so it is looked up each time.
local mine = setmetatable({}, {
	__index = function(_, key)
		return (Config.text[XEL.language(Config.locale)] or english)[key]
	end,
})

-- What dealership.luau needs too.
Shop = {}

-- A line of Config.text, English where the translation lacks it.
local function say(key: string, values): string
	local text = mine[key] or english[key] or key
	if values then
		text = text:gsub("{(%w+)}", values)
	end
	return text
end
Shop.say = say

-- The core's short reason, in words.
function Shop.why(reason): string
	local code = tostring(reason)
	local list = mine.reasons or english.reasons
	local text = list[code] or english.reasons[code]
	if not text then
		print("refused: " .. code) -- one config.luau has no words for: the owner should see it
		text = list.other or english.reasons.other
	end
	return text
end

-- What something of the config is called: Shop.name("stock", "general").
function Shop.name(kind: string, id: string): string
	return (mine[kind] and mine[kind][id]) or english[kind][id] or id
end

-- How far one may be: further when the place itself was made bigger.
local function reach(place): number
	return math.max(Config.reach, (tonumber(place.data.radius) or 0) + 3)
end

-- Still connected, still this character, still in the shop.
function Shop.near(player, place): boolean
	return player.source ~= nil and XEL.getPlayer(player.source) == player and player:isNear(place, reach(place))
end

-- The same, and tells them. Asked again after every wait.
function Shop.here(player, place): boolean
	if Shop.near(player, place) then
		return true
	end
	player:notify(say("walkedAway"), "warning")
	return false
end

function Shop.ready(player): boolean
	if XEL.cooldown(player.source, "buy", Config.pause) then
		return true
	end
	player:notify(say("slowDown"), "warning")
	return false
end

function Shop.purse(player): string
	return say("purse", { cash = XEL.money(player:getMoney("cash")), bank = XEL.money(player:getMoney("bank")) })
end

-- The licence a line asks for and this player lacks, or nil.
local function missing_licence(player, stock, line): string?
	local needed = line.licence or stock.licence
	local held = player:getMeta("licences")
	if needed and not (type(held) == "table" and held[needed]) then
		return needed
	end
	return nil
end

-- What the shops of this server ask for an item, the cheapest, and the licence it takes: {price, licence?}, or nil.
provide("sells", function(name)
	local best = nil
	for _, stock in Config.stock do
		for _, line in type(stock.items) == "table" and stock.items or {} do
			if line.name == name and type(line.price) == "number" and (not best or line.price < best.price) then
				best = { price = line.price, licence = line.licence or stock.licence }
			end
		end
	end
	return best
end)

local function buy(player, place, stock, title: string, line, label: string)
	local ways = {}
	for _, account in Config.accounts do
		table.insert(ways, { value = account, label = `{say(account)} ({XEL.money(player:getMoney(account))})` })
	end
	local form = player:input({
		title = label,
		text = say("each", { price = XEL.money(line.price) }),
		fields = {
			{ name = "count", label = say("count"), type = "number", min = 1, max = line.max or Config.maxCount, default = 1, required = true },
			{ name = "account", label = say("payWith"), type = "select", options = ways, default = ways[1].value, required = true },
		},
	})
	if not form or not Shop.here(player, place) or not Shop.ready(player) then
		return
	end
	-- The form may have been open while a licence was taken away.
	local licence = missing_licence(player, stock, line)
	if licence then
		return player:notify(say("needsLicence", { licence = Shop.name("licences", licence) }), "error")
	end
	local ok, reason = player:buy(
		{ { name = line.name, count = form.count, price = line.price } },
		form.account,
		say("shopReason", { shop = title, count = form.count, item = label })
	)
	if not ok then
		return player:notify(Shop.why(reason), "error")
	end
	player:notify(
		say("bought", { count = form.count, item = label, price = XEL.money(line.price * form.count) }),
		"success"
	)
end

local function open(player, place)
	local name = place.data.stock or "general"
	local stock = Config.stock[name]
	if not stock then
		print(`shop "{place.name}": no stock called "{name}" in config.luau`)
		return player:notify(say("closed"), "warning")
	end
	-- A place nobody gave a label to is called what it sells.
	local plain = place.label == say("shop") or place.label == "shop"
	local title = plain and Shop.name("stock", name) or place.label
	-- What is for sale: not what the owner took out of the core's list, nor a gun nobody could hold yet.
	local function sold(line)
		local item = XEL.shared.items[line.name]
		return item and not item.soon and item or nil
	end
	-- Many things: first which sort, then which one.
	local counts, groups, many = {}, {}, 0
	for _, line in stock.items do
		if sold(line) then
			many += 1
			local g = line.group or ""
			if not counts[g] then
				counts[g] = 0
				table.insert(groups, g)
			end
			counts[g] += 1
		end
	end
	local sorted = many > 14 and #groups > 1
	local group = nil
	while Shop.near(player, place) do
		if sorted and not group then
			local items = {}
			for _, g in groups do
				table.insert(items, { label = if g == "" then say("otherThings") else Shop.name("groups", g), right = tostring(counts[g]), value = g })
			end
			local picked = player:menu({ title = title, subtitle = Shop.purse(player), items = items })
			if not picked or not Shop.here(player, place) then
				return
			end
			group = picked
		end
		local items = {}
		for i, line in stock.items do
			local item = sold(line)
			if item and (not sorted or (line.group or "") == group) then
				local licence = missing_licence(player, stock, line)
				table.insert(items, {
					label = item.label,
					description = licence and say("needsLicence", { licence = Shop.name("licences", licence) }) or item.description,
					right = XEL.money(line.price),
					disabled = licence ~= nil,
					value = i,
				})
			end
		end
		if #items == 0 then
			return player:notify(say("closed"), "warning")
		end
		local choice, item = player:menu({
			title = if sorted and group ~= "" then Shop.name("groups", group) else title,
			subtitle = Shop.purse(player),
			items = items,
			back = sorted or nil,
		})
		if not Shop.here(player, place) then
			return
		elseif not choice then
			if not sorted or not player.source then
				return
			end
			group = nil -- one step back, to the sorts
		else
			buy(player, place, stock, title, stock.items[choice], item.label)
		end
	end
end

local names = {}
for name in Config.stock do
	table.insert(names, name)
end
table.sort(names)

-- `fields`: the settings /place tells admins about when they put one down.
XEL.registerPlaceType("shop", {
	label = function() return say("shop") end,
	icon = "blip_store_convenience",
	ped = "s_m_x_aa_shopkeeperbodega_00", -- who stands there, where the platform can show them
	prompt = function() return say("shopPrompt") end,
	radius = 2,
	group = "shops",
	need = true,
	fields = { stock = "what it sells: " .. table.concat(names, ", ") },
}, open)
