-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Dealerships. player:buyVehicle takes the money and writes the papers in one step.
--
-- Anyone buys at the counter, at the price of vehicles.luau. A car dealer on duty sells too:
-- to himself at that price, or to the person nearest him with a bill at a price he sets
-- above it. The buyer pays the bill and gets the papers in that same one step; then the
-- company gets the margin and its share, and the seller his part of that.

local say = Shop.say
local Sale = Config.dealership.sale

-- The garage the new vehicle is stored in: the one the place names, else the nearest
-- one anybody may use. Nil when the map has none.
local function delivery(place)
	local wanted = place.data.garage and tostring(place.data.garage)
	local garages = XEL.getPlaces("garage") or {}
	for _, p in garages do
		if p.name == wanted then
			return p
		end
	end
	if wanted then
		print(`dealership "{place.name}": no garage called "{wanted}", the nearest one instead`)
	end
	return (XEL.nearest(garages, place, nil, function(p)
		return not p.data.job
	end))
end

-- A garage anybody may use has this name, or this name before "-2", "-3"...
local function at_garage(name: string): boolean
	local base = name:match("^(.+)%-%d+$")
	for _, p in XEL.getPlaces("garage") or {} do
		if (p.name == name or p.name == base) and not p.data.job then
			return true
		end
	end
	return false
end

local OWN = 100 -- metres: a spot further away that has the dealership's name is a garage's, numbered from 1 like it
local told = {} -- dealerships whose missing spot is in the log already

-- Waits. Puts a vehicle just bought where its buyer can drive it away, when the settings
-- say so, and tells them where it is.
local function hand_over(player, place, garage, bought, vehicle)
	local here, why = false, nil
	if Config.dealership.handOver and player.source then
		local spots, close = {}, {}
		for _, p in XEL.getPlaces("vehiclespawn") or {} do
			local second = p.name == place.name .. "-2"
			local far = XEL.distance(p, place)
			if (second or p.name == place.name) and far <= OWN then
				table.insert(spots, second and #spots + 1 or 1, { at = p, heading = tonumber(p.data.heading) or p.heading })
			elseif far <= (Config.dealership.spotReach or 0) and at_garage(p.name) then
				table.insert(close, { at = p, heading = tonumber(p.data.heading) or p.heading })
			end
		end
		-- Its own spots first, then those of a garage close by, the nearest first.
		table.sort(close, function(a, b)
			return XEL.distance(a.at, place) < XEL.distance(b.at, place)
		end)
		table.move(close, 1, #close, #spots + 1, spots)
		-- Only on a spot put down for it: in front of the buyer is indoors at many dealerships, and a car made where
		-- there is no room for it can land on its roof. No spot free, or another one of theirs in use: the garage.
		if #spots > 0 then
			local car, reason = XEL.vehicles.takeOut(player, bought.id, { spots = spots })
			here, why = car ~= nil, reason
		else
			why = "no_spot"
			if not told[place.name] then
				told[place.name] = true
				print(`dealership "{place.name}": what is bought there goes to the garage. Stand where it should appear: /place add vehiclespawn dealer`)
			end
		end
	end
	local called = garage.label == garage.name and garage.name or `{garage.label} ({garage.name})`
	player:notify(say(here and "boughtHere" or "boughtVehicle", { label = vehicle.label, garage = called }), "success", 8000)
	local reason = why == "no_space" and "noRoomHere" or why == "too_many_out" and "anotherOut"
	if reason and player.source then
		player:notify(say(reason), "info", 8000)
	end
end

-- The part of a sale at `price` that goes to the company: what is above the price of the
-- list, and `share` percent of that price.
local function company_part(vehicle, price: number): number
	return price - vehicle.price + math.floor(vehicle.price * Config.dealership.share / 100)
end

-- Waits. Pays the company its part of a sale. Whether it was paid.
local function pay_company(part: number, reason: string): boolean
	if part <= 0 then
		return false
	end
	local ok, why = XEL.society.add(Config.dealership.society, part, reason)
	if not ok then
		print(`dealership: {part} not paid to {Config.dealership.society}: {why}`)
	end
	return ok == true
end

local function buy(player, place, vehicle, account: string)
	local garage = delivery(place)
	if not garage then
		return player:notify(say("noGarage"), "error")
	end
	if not Shop.here(player, place) or not Shop.ready(player) then
		return
	end
	Shop.showroom.stop(player.source) -- back among the others: what they buy is handed over there
	local bought, reason = player:buyVehicle(vehicle.model, vehicle.price, account, { label = vehicle.label, garage = garage.name })
	if not bought then
		return player:notify(Shop.why(reason), "error")
	end
	hand_over(player, place, garage, bought, vehicle)
	pay_company(company_part(vehicle, vehicle.price), say("shareReason", { label = vehicle.label }))
end

-- At the counter: the price of the list, paid by who chose it.
local function counter(player, place, vehicle)
	local ways = {}
	for _, account in Config.accounts do
		local have = player:getMoney(account)
		table.insert(ways, {
			label = say(account == "bank" and "payBank" or "payCash"),
			right = XEL.money(have),
			disabled = have < vehicle.price,
			value = account,
			short = `{say(account == "bank" and "payBank" or "payCash")} ({XEL.money(vehicle.price)})`,
		})
	end
	-- The game's own list stands beside the player, whom they don't see in the showroom: there, one like the list before it.
	local account = player:menu({ title = vehicle.label, subtitle = XEL.money(vehicle.price), items = ways, game = not Shop.showroom.open(player.source) })
	if account and Shop.here(player, place) then
		buy(player, place, vehicle, account)
	end
end

---------------------------------------------------------------------------
-- Sales by a car dealer
---------------------------------------------------------------------------

local function company_name(): string
	local def = XEL.shared.jobs[Config.dealership.society]
	return def and def.label or Config.dealership.society
end

-- A car dealer on duty who may sell to others, still connected as the same character.
local function seller(player): boolean
	local job = player.job
	return player:isStillHere()
		and job.name == Config.dealership.society
		and job.onDuty == true
		and job.grade.level >= (Sale.grade or 0)
		and not player.metadata.isDead
		and not player.metadata.cuffed
end

-- The other player nearest them within reach, as the server sees everyone; nil: nobody.
local function nearest(player)
	return (XEL.nearestPlayer(player.source, Sale.reach, function(p)
		return not p.metadata.isDead
	end))
end

-- Still there for the sale: connected as the same character, near the seller and the dealership.
local function buyer_here(buyer, player, place): boolean
	return buyer:isStillHere()
		and table.find(XEL.nearbyPlayers(player.source, Sale.reach), buyer) ~= nil
		and Shop.near(buyer, place)
end

-- Never below the price of the list: the company would pay for it.
local low_margin = math.max(0, XEL.int(Sale.minMargin) or 0)
local high_margin = math.max(low_margin, XEL.int(Sale.maxMargin) or low_margin)

-- The lowest and highest price a seller may ask for this vehicle.
local function bounds(vehicle): (number, number)
	return vehicle.price + math.floor(vehicle.price * low_margin / 100), vehicle.price + math.floor(vehicle.price * high_margin / 100)
end

-- Waits. The price the seller asks, within the bounds; nil when he steps back. Each row and
-- each form gives a margin or a price; the price is worked out here from the list.
local function ask_price(player, place, vehicle): number?
	local low, high = bounds(vehicle)
	while seller(player) and Shop.near(player, place) do
		local items = {}
		for _, margin in Sale.margins or {} do
			local price = vehicle.price + math.floor(vehicle.price * margin / 100)
			if price >= low and price <= high then
				table.insert(items, {
					label = margin == 0 and say("basePrice") or say("margin", { margin = margin }),
					right = XEL.money(price),
					value = price,
				})
			end
		end
		table.insert(items, { label = say("otherMargin"), icon = "plus", value = "margin" })
		table.insert(items, { label = say("otherPrice"), icon = "cash", value = "price" })
		local choice = player:menu({
			title = say("priceTitle", { label = vehicle.label }),
			subtitle = say("priceBase", { price = XEL.money(vehicle.price), low = XEL.money(low), high = XEL.money(high) }),
			items = items,
		})
		if not choice then
			return nil
		elseif type(choice) == "number" then
			return choice
		end
		local field
		if choice == "margin" then
			field = {
				name = "value", label = say("marginField"), type = "number", required = true,
				min = low_margin, max = high_margin, default = math.clamp(Sale.margins and Sale.margins[2] or 0, low_margin, high_margin),
			}
		else
			field = { name = "value", label = say("priceField"), type = "number", required = true, min = low, max = high, default = low }
		end
		local form = player:input({
			title = say("priceTitle", { label = vehicle.label }),
			text = say("priceBase", { price = XEL.money(vehicle.price), low = XEL.money(low), high = XEL.money(high) }),
			fields = { field },
		})
		if form then
			local price = choice == "margin" and vehicle.price + math.floor(vehicle.price * form.value / 100) or XEL.int(form.value)
			if price and price >= low and price <= high then
				return price
			end
		end
	end
	return nil
end

local asking = {} -- citizen id -> true: a sale is in front of them

-- Waits. The bill in front of the buyer; the vehicle is theirs only once it is paid.
local function bill(player, place, vehicle, buyer, price: number)
	local garage = delivery(place)
	if not garage then
		return player:notify(say("noGarage"), "error")
	end
	local items = {}
	for _, account in Config.accounts do
		local have = buyer:getMoney(account)
		table.insert(items, {
			label = say(account == "bank" and "payBank" or "payCash"),
			right = XEL.money(have),
			icon = account,
			disabled = have < price,
			value = account,
		})
	end
	table.insert(items, { label = say("refuse"), icon = "cross", value = "refuse" })
	player:notify(say("asked", { name = buyer.fullname }))
	local account = buyer:menu({
		title = say("billTitle", { price = XEL.money(price) }),
		subtitle = say("billFrom", { label = vehicle.label, name = player.fullname, company = company_name() }),
		items = items,
		timeout = Sale.wait,
	})
	if not account or account == "refuse" then
		player:notify(say("refused", { name = buyer.fullname }), "warning")
		return buyer.source and buyer:notify(say("youRefused"))
	end
	-- The bill was open a while: everyone still there, the seller still selling.
	if not seller(player) or not buyer_here(buyer, player, place) or not Shop.near(player, place) then
		player:notify(say("saleOff"), "warning")
		return buyer.source and buyer:notify(say("saleOff"), "warning")
	end
	local bought, reason = buyer:buyVehicle(vehicle.model, price, account, { label = vehicle.label, garage = garage.name })
	if not bought then
		player:notify(say("notPaid", { name = buyer.fullname }), "error")
		return buyer:notify(Shop.why(reason), "error")
	end
	hand_over(buyer, place, garage, bought, vehicle)
	local part = company_part(vehicle, price)
	local paid = pay_company(part, say("saleReason", { label = vehicle.label, name = buyer.fullname }))
	player:notify(say("sold", { name = buyer.fullname, label = vehicle.label, price = XEL.money(price), part = XEL.money(part) }), "success", 8000)
	local mine = paid and math.floor(part * math.clamp(Sale.sellerShare or 0, 0, 100) / 100) or 0
	if mine > 0 then
		-- Also when he has left meanwhile.
		local who, why = XEL.getCharacter(player.citizenid)
		local ok = false
		if who then
			ok, why = XEL.society.withdraw(Config.dealership.society, who, "bank", mine, say("sellerReason", { label = vehicle.label }))
		end
		if ok then
			player:notify(say("earned", { amount = XEL.money(mine) }), "success")
		else
			print(`dealership: share of {mine} not paid to {player.fullname} {player.citizenid}: {why}`)
		end
	end
end

-- A car dealer on duty chose a vehicle: for himself at the counter price, or for the person
-- nearest him, with a bill. True once a bill was given: the catalogue is done with.
local function sell(player, place, vehicle): boolean?
	local buyer = nearest(player)
	local items = {
		{ label = say("forMe"), description = say("forMeHelp", { price = XEL.money(vehicle.price) }), icon = "person", value = "me" },
		buyer and {
			label = say("forThem", { name = buyer.fullname }),
			description = say("forThemHelp"),
			icon = "paper",
			value = "them",
		} or { label = say("forSomeone"), description = say("nobodyNear"), icon = "paper", disabled = true },
	}
	local choice = player:menu({ title = say("sellTitle", { label = vehicle.label }), subtitle = XEL.money(vehicle.price), items = items })
	if not choice or not Shop.here(player, place) then
		return
	elseif choice == "me" then
		return counter(player, place, vehicle)
	elseif not seller(player) then
		return player:notify(say("notSeller"), "error")
	end
	local price = ask_price(player, place, vehicle)
	if not price or not Shop.here(player, place) then
		return
	elseif not seller(player) then
		return player:notify(say("notSeller"), "error")
	elseif not buyer_here(buyer, player, place) then
		return player:notify(say("tooFar", { name = buyer.fullname }), "warning")
	elseif asking[buyer.citizenid] then
		return player:notify(say("busy", { name = buyer.fullname }), "warning")
	elseif not XEL.cooldown(player.source, "sale", Sale.pause) then
		return player:notify(say("slowDown"), "warning")
	end
	asking[buyer.citizenid] = true
	local ok, problem = pcall(bill, player, place, vehicle, buyer, price)
	asking[buyer.citizenid] = nil
	if not ok then
		error(problem, 0)
	end
	return true
end

local function confirm(player, place, vehicle): boolean?
	if seller(player) then
		return sell(player, place, vehicle)
	end
	counter(player, place, vehicle)
	return nil
end

-- With a showroom they see the vehicle of the row they are on. Not a dealer at work: he is there for his customer, who
-- stays in the world they are both in.
local function view(player, place, vehicle, soon): boolean
	if seller(player) or not Shop.showroom.start(player, place) then
		return false
	end
	Shop.showroom.see(player, vehicle, soon)
	return true
end

-- The vehicles around row `at`, those below first: people go down a list.
local function around(vehicles, at: number)
	local out = {}
	for _, step in { 1, 2, 3, -1, -2 } do
		table.insert(out, vehicles[at + step])
	end
	return out
end

-- The first of each category around this one, then what comes next in it.
local function around_category(at: number)
	local out = {}
	for _, step in { 1, 2, -1 } do
		local category = Config.vehicles[at + step]
		table.insert(out, category and category.vehicles[1])
	end
	return table.move(around(Config.vehicles[at].vehicles, 1), 1, 3, #out + 1, out)
end

-- True when a sale ended it all.
local function browse(player, place, category): boolean?
	local at = 1
	while Shop.near(player, place) do
		local items = {}
		for i, vehicle in category.vehicles do
			items[i] = { label = vehicle.label, right = XEL.money(vehicle.price), value = i }
		end
		local seen = view(player, place, category.vehicles[at], around(category.vehicles, at))
		local choice = player:menu({
			title = Shop.name("categories", category.id), subtitle = Shop.purse(player), items = items, at = at,
			timeout = seen and Config.dealership.showroomTime or nil,
			moved = seen and function(i)
				Shop.showroom.see(player, category.vehicles[i], around(category.vehicles, i))
			end or nil,
		})
		if not choice or not Shop.here(player, place) then
			return nil
		end
		at = choice
		Shop.showroom.see(player, category.vehicles[at])
		if confirm(player, place, category.vehicles[at]) then
			return true
		end
	end
	return nil
end

local function catalogue(player, place)
	-- `category` in the place's data: a dealership that sells only those.
	local only = place.data.category
	local items = {}
	for i, category in Config.vehicles do
		if only == category.id then
			return browse(player, place, category)
		end
		items[i] = { label = Shop.name("categories", category.id), right = tostring(#category.vehicles), value = i }
	end
	if only then
		print(`dealership "{place.name}": no category called "{only}" in vehicles.luau`)
	end
	local at = 1
	while Shop.near(player, place) do
		-- The first vehicle of the category they are on.
		local seen = view(player, place, Config.vehicles[at].vehicles[1], around_category(at))
		local choice = player:menu({
			title = place.label, subtitle = Shop.purse(player), items = items, at = at,
			timeout = seen and Config.dealership.showroomTime or nil,
			moved = seen and function(i)
				Shop.showroom.see(player, Config.vehicles[i].vehicles[1], around_category(i))
			end or nil,
		})
		if not choice or not Shop.here(player, place) then
			return
		end
		at = choice
		if browse(player, place, Config.vehicles[at]) then
			return
		end
	end
end

local function open(player, place)
	local source = player.source
	local ok, problem = pcall(catalogue, player, place)
	Shop.showroom.stop(source) -- whatever ended it
	if not ok then
		error(problem, 0)
	end
end

local ids = {}
for _, category in Config.vehicles do
	table.insert(ids, category.id)
end

XEL.registerPlaceType("dealership", {
	label = function() return say("dealership") end,
	prompt = function() return say("dealershipPrompt") end,
	icon = "blip_tips_car",
	next = "showroom",
	ped = "s_m_x_aa_shopkeepercarsales_00",
	counter = true, -- the game's own person instead, where it has one
	radius = 3,
	group = "garages",
	need = true,
	jobs = { Config.dealership.society }, -- in the checklist of the job that gets a part of each sale
	public = true, -- yet everyone buys there
	fields = {
		category = "to sell only one: " .. table.concat(ids, ", "),
		garage = "the garage its vehicles are stored in, else the nearest: <garage>",
	},
}, open)

-- In the job menu (F6) of the car dealer: the catalogue of the dealership they stand at.
XEL.registerAction("sell", {
	label = function() return say("sell") end,
	description = function() return say("sellHelp") end,
	icon = "car",
	jobs = { Config.dealership.society },
	grade = Sale.grade or 0,
	order = 20,
}, function(player)
	if not seller(player) then
		return player:notify(say("notSeller"), "error")
	end
	for _, place in XEL.getPlaces("dealership") or {} do
		if Shop.near(player, place) then
			return open(player, place)
		end
	end
	player:notify(say("notAtDealership"), "warning")
end)
