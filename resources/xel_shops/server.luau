-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Shops. A player's game only ever says "this line, that many": the item, its price
-- and whether they may have it are looked up here, and the core takes the money and
-- gives the items in one step.

-- The lines of Config.text, in the server's language unless this config names another.
local words = XEL.texts(Config.text, Config.locale)
local say = words.say

-- What dealership.luau needs too.
Shop = { say = say, why = words.why }

-- What something of the config is called: Shop.name("stock", "general").
function Shop.name(kind: string, id: string): string
	return words.get(kind, id) or id
end

-- Still connected, still this character, still in the shop.
function Shop.near(player, place): boolean
	return player:isStillAt(place, Config.reach)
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

-- A shelf's lines: those of the config, then what other resources bring (Config.brought), asked now, so that it goes with
-- them. An item the config has already keeps its price there. And the names of the sorts they bring.
local function lines_of(name: string, stock)
	local lines, there, sorts = {}, {}, {}
	for _, line in stock.items do
		table.insert(lines, line)
		there[line.name or ""] = true
	end
	for _, resource in Config.brought or { "xel_grow" } do -- nil: a config from before this setting
		local brought = call(resource, "shopLines", name)
		for _, line in type(brought) == "table" and brought or {} do
			local price = type(line) == "table" and type(line.name) == "string" and not there[line.name] and XEL.int(line.price, 0)
			if price then
				there[line.name] = true
				local group = type(line.group) == "string" and line.group or nil
				if group and type(line.groupLabel) == "string" then
					sorts[group] = line.groupLabel
				end
				table.insert(lines, { name = line.name, price = price, group = group })
			end
		end
	end
	return lines, sorts
end

-- What a shelf of the config sells: item name -> {price, licence?}. Nil when there is no such shelf.
provide("shelf", function(name)
	local stock = type(name) == "string" and Config.stock[name]
	if not stock or type(stock.items) ~= "table" then
		return nil
	end
	local list = {}
	for _, line in stock.items do
		if type(line.price) == "number" then
			list[line.name] = { price = line.price, licence = line.licence or stock.licence }
		end
	end
	return list
end)

-- Several of one thing: how many, and with what, in a form.
local function several(player, line, label: string)
	local ways = {}
	for _, account in Config.accounts do
		table.insert(ways, { value = account, label = `{say(account)} ({XEL.money(player:getMoney(account))})` })
	end
	return player:input({
		title = label,
		text = say("each", { price = XEL.money(line.price) }),
		fields = {
			{ name = "count", label = say("count"), type = "number", min = 1, max = line.max or Config.maxCount, default = 1, required = true },
			{ name = "account", label = say("payWith"), type = "select", options = ways, default = ways[1].value, required = true },
		},
	})
end

-- One, paid with a key; or several.
local function how(player, line, label: string)
	local ways, poor = {}, true
	for _, account in Config.accounts do
		local short = player:getMoney(account) < line.price
		poor = poor and short
		table.insert(ways, {
			label = say(account == "bank" and "payBank" or "payCash"),
			right = XEL.money(line.price),
			disabled = short,
			value = account,
		})
	end
	if (line.max or Config.maxCount) > 1 then
		table.insert(ways, { label = say("several"), disabled = poor, value = "several" })
	end
	local choice = player:menu({ title = label, subtitle = Shop.purse(player), items = ways, game = true })
	if choice == "several" then
		return several(player, line, label)
	end
	return choice and { count = 1, account = choice }
end

-- The colour of a line that has some: its data, and the item's name with it. Nil when they chose none.
local function colour_of(player, line, label: string)
	local pick = line.colours[1]
	if #line.colours > 1 then
		local items = {}
		for i, colour in line.colours do
			table.insert(items, { label = Shop.name("colours", colour[1]), right = XEL.money(line.price), value = i })
		end
		pick = line.colours[player:menu({ title = label, subtitle = Shop.purse(player), items = items, back = true, game = true })]
	end
	if not pick then
		return nil
	end
	local name = `{label}, {Shop.name("colours", pick[1])}`
	return { tint = pick[2], label = name }, name
end

local function buy(player, place, stock, title: string, line, label: string)
	local data = nil
	if type(line.colours) == "table" and #line.colours > 0 then
		data, label = colour_of(player, line, label)
		if not data or not Shop.here(player, place) then
			return
		end
	end
	local form = how(player, line, label)
	if not form or not Shop.here(player, place) or not Shop.ready(player) then
		return
	end
	-- The form may have been open while a licence was taken away.
	local licence = missing_licence(player, stock, line)
	if licence then
		return player:notify(say("needsLicence", { licence = Shop.name("licences", licence) }), "error")
	end
	local ok, reason = player:buy(
		{ { name = line.name, count = form.count, price = line.price, metadata = data } },
		form.account,
		say("shopReason", { shop = title, count = form.count, item = label })
	)
	if not ok then
		return player:notify(Shop.why(reason), "error")
	end
	emit("xel:sale", { type = "shop", total = line.price * form.count, place = place.id, x = place.x, y = place.y, z = place.z, buyer = player.citizenid })
	player:notify(
		say("bought", { count = form.count, item = label, price = XEL.money(line.price * form.count) }),
		"success"
	)
end

-- What another resource does at the counter: the row it gives, or nil without that resource.
local function service_of(line)
	local ok, row = pcall(call, line.service, "shopService")
	return ok and type(row) == "table" and row or nil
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
		if line.service then
			return service_of(line)
		end
		local item = XEL.shared.items[line.name]
		return item and not item.soon and item or nil
	end
	-- Many things: first which sort, then which one.
	local lines, sorts = lines_of(name, stock)
	local function sort_name(g: string): string
		return sorts[g] or Shop.name("groups", g)
	end
	local counts, groups, many = {}, {}, 0
	for _, line in lines do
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
	local rest = table.find(groups, "")
	if rest then
		table.insert(groups, table.remove(groups, rest)) -- what has no sort comes last
	end
	local sorted = many > 12 and #groups > 1 -- the game's own list takes 12
	local group = nil
	while Shop.near(player, place) do
		if sorted and not group then
			local items = {}
			for _, g in groups do
				table.insert(items, { label = if g == "" then say("otherThings") else sort_name(g), right = tostring(counts[g]), value = g })
			end
			local picked = player:menu({ title = title, subtitle = Shop.purse(player), items = items, game = true })
			if not picked or not Shop.here(player, place) then
				return
			end
			group = picked
		end
		local items = {}
		for i, line in lines do
			local item = sold(line)
			if item and (not sorted or (line.group or "") == group) then
				local licence = missing_licence(player, stock, line)
				table.insert(items, {
					label = item.label,
					description = licence and say("needsLicence", { licence = Shop.name("licences", licence) }) or item.description,
					right = if line.service then item.right else XEL.money(line.price),
					disabled = licence ~= nil,
					item = not line.service and line.name or nil,
					value = i,
				})
			end
		end
		if #items == 0 then
			return player:notify(say("closed"), "warning")
		end
		local choice, item = player:menu({
			title = if sorted and group ~= "" then sort_name(group) else title,
			subtitle = Shop.purse(player),
			items = items,
			back = sorted or nil,
			game = true,
		})
		if not Shop.here(player, place) then
			return
		elseif not choice then
			if not sorted or not player.source then
				return
			end
			group = nil -- one step back, to the sorts
		elseif lines[choice].service then
			pcall(call, lines[choice].service, "shopService", player.source, place)
			return
		else
			buy(player, place, stock, title, lines[choice], item.label)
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
	counter = true, -- the game's own person instead, where it has one
	prompt = function() return say("shopPrompt") end,
	radius = 2,
	group = "shops",
	need = true,
	fields = { stock = "what it sells: " .. table.concat(names, ", ") },
}, open)
