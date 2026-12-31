-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- A rod, a spot, a wait, a catch; and a market that buys it. Everything is decided
-- here: a player's game only says that the key was pressed, and when its bar is full.

local record = player -- the platform's player(id): elsewhere `player` is a character
local HOUR = 3600

local function texts()
	return Config.text[XEL.language(Config.locale)] or Config.text.en
end

local function say(key: string, values): string
	return (((texts()[key] or Config.text.en[key]):gsub("{(%w+)}", values or {})))
end

-- The name and the description of an item this resource makes.
local function item_text(name: string)
	local items = texts().items or {}
	return items[name] or Config.text.en.items[name] or { name, "" }
end

local function label_of(name: string): string
	local item = XEL.shared.items[name]
	return item and item.label or name
end

local total = 0 -- of all chances
for _, c in Config.catches do
	total += c.chance or 0
	if c.weight then
		XEL.registerItem(c.name, {
			label = function() return item_text(c.name)[1] end,
			description = function() return item_text(c.name)[2] end,
			weight = c.weight,
		})
	end
end

-- Still connected, still this character, still here.
local function here(player, place): boolean
	local who = player.source and record(player.source)
	local reach = math.max(Config.reach, (tonumber(place.data.radius) or 0) + 3)
	return who ~= nil and who.zone == 0 and XEL.getPlayer(player.source) == player and player:isNear(place, reach)
end

---------------------------------------------------------------------------
-- Fishing
---------------------------------------------------------------------------

-- By citizen id, not player number: leaving and coming back changes nothing.
local busy = {} -- true while their line is out
local tries = {} -- {count, till}

-- Standing, with free hands, and out of any car.
local function able(player): boolean
	local who = player.source and record(player.source)
	return who ~= nil and type(who.car) ~= "table" and not player.metadata.isDead and not player.metadata.cuffed
end

-- Minutes until they may fish again, or nil.
local function tired(citizenid: string): number?
	local t = tries[citizenid]
	if Config.perHour <= 0 or not t or now() >= t.till or t.count < Config.perHour then
		return nil
	end
	return math.ceil((t.till - now()) / 60)
end

local function count_try(citizenid: string)
	local t = tries[citizenid]
	if not t or now() >= t.till then
		t = { count = 0, till = now() + HOUR }
		tries[citizenid] = t
	end
	t.count += 1
end

set_interval(600000, function()
	for citizenid, t in table.clone(tries) do
		if now() >= t.till then
			tries[citizenid] = nil
		end
	end
end)

-- Whether anything at all would fit: asked before they wait for nothing.
local function has_room(player): boolean
	local lightest, least = nil, math.huge
	for _, c in Config.catches do
		local item = c.name and XEL.shared.items[c.name]
		if item and c.chance and item.weight < least then
			lightest, least = c.name, item.weight
		end
	end
	return lightest == nil or player:canCarry(lightest, 1) == true
end

-- The bar. False when they stopped it, walked away, went down or left.
local function wait_for_bite(player, place): boolean
	local over, left = false, false
	XEL.thread(function()
		while not over do
			XEL.wait(500)
			if not over and not (here(player, place) and able(player)) then
				over, left = true, true
				-- A newer bar closes the older: this one takes theirs off the screen.
				player:progress({ label = say("stopped"), ms = 100 })
			end
		end
	end)
	local ms = math.random(Config.minSeconds * 1000, math.max(Config.minSeconds, Config.maxSeconds) * 1000)
	local done = player:progress({ label = say("fishing"), ms = ms })
	over = true
	if not here(player, place) then
		player:notify(say("walkedAway"), "warning")
		return false
	elseif left then
		player:notify(say("unable"), "warning") -- down, in handcuffs, or in a car
		return false
	elseif not done then
		player:notify(say("stopped"))
		return false
	end
	return able(player)
end

local function draw()
	local n = math.random() * total
	for _, c in Config.catches do
		n -= c.chance or 0
		if n < 0 then
			return c
		end
	end
	return Config.catches[#Config.catches]
end

local function pocket(player, name: string)
	local ok, reason = player:addItem(name, 1)
	if ok then
		player:notify(say("caught", { item = label_of(name) }), "success")
	elseif reason == "too_heavy" or reason == "no_room" then
		player:notify(say("letGo", { item = label_of(name) }), "warning")
	else
		print(`{name}: {reason}`)
		player:notify(say("failed"), "error")
	end
end

local function fish(player, place)
	if not able(player) then
		return player:notify(say("unable"), "error")
	elseif not player:hasItem(Config.rod) then
		return player:notify(say("needRod"), "error")
	end
	local minutes = tired(player.citizenid)
	if minutes then
		return player:notify(say("enough", { minutes = minutes }), "warning")
	elseif not XEL.cooldown(player.source, "fish", Config.pause) then
		return player:notify(say("slowDown"), "warning")
	elseif not has_room(player) then
		return player:notify(say("pocketsFull"), "error")
	end
	if not wait_for_bite(player, place) then
		return
	end
	-- They may have handed the rod to someone meanwhile.
	if not player:hasItem(Config.rod) then
		return player:notify(say("needRod"), "error")
	end
	count_try(player.citizenid)
	XEL.cooldown(player.source, "fish", Config.pause)
	local catch = draw()
	if not catch.name then
		return player:notify(say("gotAway"))
	end
	pocket(player, catch.name)
end

XEL.registerPlaceType("fishing", {
	label = function() return say("spot") end,
	prompt = function() return say("spotPrompt") end,
	icon = "blip_activity_fishing",
	radius = 4,
	group = "fishing", -- as many spots as they like
}, function(player, place)
	local id = player.citizenid
	if busy[id] then
		return player:notify(say("busy"), "warning")
	end
	busy[id] = true
	local ok, reason = pcall(fish, player, place)
	busy[id] = nil -- also when something broke, or they could never fish again
	if not ok then
		error(reason, 0)
	end
end)

---------------------------------------------------------------------------
-- The game's own fishing: the player's game says what they hold up (xel_catch)
---------------------------------------------------------------------------

local ROD = "ccca787d" -- the game's rod, as the platform names what is in a hand

-- A script like xel_catch gets only the low 53 bits of a model.
local function short(model: string): string
	return string.format("%06x%s", tonumber(model:sub(1, 8), 16) % 2 ^ 21, model:sub(9):lower())
end

local caught_as = {} -- model, short -> item
for _, c in Config.catches do
	for _, model in c.name and c.models or {} do
		caught_as[short(model)] = c.name
	end
end

-- Nothing here can check that there was a fish: so the rod has to be theirs and in their hand, and what they get
-- in an hour is counted together with the spots.
net.limit("xel_catch:caught", 4, 10000)
net.on("xel_catch:caught", function(source, model)
	local name = Config.game and type(model) == "string" and caught_as[model]
	if not name then
		return -- a person they carry, or an animal we don't know
	end
	XEL.thread(function()
		local player, who = XEL.getPlayer(source), record(source)
		if not player or not who or who.zone ~= 0 or who.weapon ~= ROD or not able(player) then
			return
		elseif not player:hasItem(Config.rod) then
			return player:notify(say("needRod"), "error")
		end
		local minutes = tired(player.citizenid)
		if minutes then
			return player:notify(say("enough", { minutes = minutes }), "warning")
		elseif XEL.cooldown(source, "catch", Config.game.pause or 0) then
			count_try(player.citizenid)
			pocket(player, name)
		end
	end)
end)

---------------------------------------------------------------------------
-- The market: one for the whole server, however many places there are
---------------------------------------------------------------------------

local price_of = {} -- item -> price
for _, c in Config.catches do
	if c.name and c.price then
		price_of[c.name] = c.price
	end
end

local sold = {} -- item -> {count, at}: what was sold lately

local function lately(name: string): number
	local s = sold[name]
	return s and math.max(0, s.count - (now() - s.at) / 60 * Config.market.back) or 0
end

local function add_sold(name: string, count: number)
	sold[name] = { count = math.max(0, lately(name) + count), at = now() }
end

-- What `count` of them bring now: each one a little less than the one before.
local function worth(name: string, count: number): number
	local before, sum = lately(name), 0
	for i = 0, count - 1 do
		sum += price_of[name] * math.max(Config.market.lowest, 100 - Config.market.drop * (before + i)) / 100
	end
	return math.floor(sum + 0.001)
end

-- The fish they carry: {{name, count}}, and what it all brings.
local function carried(player, only: string?)
	local list, sum = {}, 0
	for _, c in Config.catches do
		local count = c.name and price_of[c.name] and player:itemCount(c.name) or 0
		if count > 0 and (not only or only == c.name) then
			count = math.min(count, 1000)
			local part = worth(c.name, count)
			table.insert(list, { name = c.name, count = count, worth = part })
			sum += part
		end
	end
	return list, sum
end

-- Fish first, then money; the fish come back if the money doesn't.
-- The company's part, on top of what they were paid. Waits.
local function for_company(player, paid: number)
	local company = Config.company
	local def = company and XEL.shared.jobs[company.job]
	local part = math.floor(paid * (company and company.percent or 0) / 100)
	if def and def.society and part > 0 and player.job.name == company.job and player.job.onDuty then
		local ok, problem = XEL.society.add(company.job, part, say("companyReason"))
		if not ok then
			print(`{company.job}: {part} not given to the company: {problem}`)
		end
	end
end

local function sell(player, list, sum: number)
	for _, line in list do
		add_sold(line.name, line.count) -- before any wait: the next seller sees it
	end
	local taken, why = {}, nil
	for _, line in list do
		local ok, reason = player:removeItem(line.name, line.count)
		if not ok then
			why = reason
			break
		end
		table.insert(taken, line)
	end
	local paid = false
	if not why then
		paid, why = player:addMoney("cash", sum, say("reason"))
		if paid then
			player:notify(say("sold", { price = XEL.money(sum) }), "success")
			return for_company(player, sum)
		elseif why == "timeout" then
			return player:notify(say("failed"), "error") -- not a no: the money may have arrived
		end
	end
	for _, line in list do
		add_sold(line.name, -line.count)
	end
	for _, line in taken do
		XEL.call("item.giveBack", player.citizenid, line.name, line.count)
	end
	local words = { not_enough_items = "gone", account_full = "accountFull" }
	player:notify(say(words[why] or "failed"), "error")
end

XEL.registerPlaceType("fish_market", {
	label = function() return say("market") end,
	prompt = function() return say("marketPrompt") end,
	icon = "blip_store_food",
	radius = 2,
	group = "fishing",
	need = true,
}, function(player, place)
	while here(player, place) do
		local list, sum = carried(player)
		if #list == 0 or sum == 0 then
			return player:notify(say("nothing"), "warning")
		end
		local items = { { label = say("sellAll"), right = XEL.money(sum), icon = "cash", value = "*", worth = sum } }
		for _, line in list do
			table.insert(items, {
				label = `{line.count} x {label_of(line.name)}`,
				description = say("each", { price = XEL.money(worth(line.name, 1)) }),
				right = XEL.money(line.worth),
				icon = "fish",
				item = line.name,
				value = line.name,
				worth = line.worth,
			})
		end
		local choice, row = player:menu({ title = place.label, items = items, game = true })
		if not choice then
			return
		elseif not here(player, place) then
			return player:notify(say("walkedAway"), "warning")
		elseif player.metadata.isDead or player.metadata.cuffed then
			return player:notify(say("unable"), "error")
		end
		-- The menu may have been open for minutes: counted again, at today's price.
		list, sum = carried(player, choice ~= "*" and choice or nil)
		if not XEL.cooldown(player.source, "sell", 1) then
			player:notify(say("slowDown"), "warning")
		elseif sum < row.worth then
			player:notify(say("lower"), "warning")
		elseif sum > 0 then
			sell(player, list, sum)
			if #(carried(player)) == 0 then
				return
			end
		end
	end
end)
