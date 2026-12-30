-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Fuel for vehicles, owned or taken in the street. With `Config.native` the tank is the game's own: what its gauge
-- loses is lost, and what it gains by itself is put back, for only a driver's own game says it. It gains by what was
-- poured here, and by what was paid at a pump of the game's. Without it, or with a game that says no gauge, the tank is
-- emptied by the way the server sees the driver go.
--
-- The core has no room for data of others in a vehicle's papers, so the levels are in this
-- resource's own database, by the number of the vehicle. The plate is kept beside it: the
-- number of a vehicle that was deleted can be given to a new one, which then starts fresh.

local record = player -- the platform's player(id): below, `player` is a character
local english = Config.text.en

local function texts()
	return Config.text[XEL.language(Config.locale)] or english
end

local function say(key: string, values): string
	return ((texts()[key] or english[key]):gsub("{(%w+)}", values or {}))
end

-- The core's short reason, in words.
local function why(reason): string
	local list = texts().reasons or english.reasons
	return list[tostring(reason)] or english.reasons[tostring(reason)] or list.other
end

---------------------------------------------------------------------------
-- Tanks
---------------------------------------------------------------------------

local native = Config.native ~= false and type(car_set_fuel) == "function" and type(object) == "function"

local cars = {} -- shared car number -> papers of the owned vehicle it is; `position` is kept fresh
local tanks = {} -- vehicle id -> {plate, level, saved}
local reading = {} -- vehicle id -> true while its tank is read

db.run("CREATE TABLE IF NOT EXISTS xel_fuel(id INTEGER PRIMARY KEY, plate TEXT NOT NULL, level DOUBLE PRECISION NOT NULL)", {}, function(_, problem)
	if problem then
		print("the levels can't be kept: " .. tostring(problem))
	end
end)

-- What the gauge of the game says, in litres: that of whoever drives it, or drove it last. Nil: none was read.
local function said(v): number?
	local o = native and object(v.object)
	local share = o and o.fuel
	return type(share) == "number" and share == share and math.clamp(share, 0, 1) * Config.tank or nil
end

-- Puts the level on the car's own gauge. The driver's game takes a moment to say so: until then what it says is from
-- before (follow). Whoever drives it next gets it too.
local function put(v, tank, tries: number?)
	tank.object = v.object
	if native and v.object and car_set_fuel(v.object, math.clamp(tank.level / Config.tank, 0, 1)) then
		tank.put, tank.rose = { was = said(v), tries = tries or 0 }, nil
	end
end

-- The tank of a vehicle once it is read; nil until then.
local function tank_of(v)
	local tank = tanks[v.id]
	if tank or reading[v.id] then
		return tank
	end
	if v.street then
		-- The game gave it some, as every car it makes. A gauge that isn't read has something at random.
		local low, high = Config.street.low, Config.street.high
		tanks[v.id] = { plate = "", level = said(v) or Config.tank * math.random(low, high) / 100, street = true }
		return tanks[v.id]
	end
	reading[v.id] = true
	db.all("SELECT plate, level FROM xel_fuel WHERE id = ?", { v.id }, function(rows, problem)
		reading[v.id] = nil
		if problem or not rows then
			return print(`the tank of vehicle {v.id} can't be read: {problem}`) -- asked again in a second
		end
		local row = rows[1]
		local level = if row and row.plate == v.plate then tonumber(row.level) else nil
		tanks[v.id] = {
			plate = v.plate,
			level = math.clamp(level or Config.tank * Config.fresh / 100, 0, Config.tank),
			saved = level,
		}
		put(v, tanks[v.id])
	end)
	return nil
end

-- Writes those that changed, 50 at a time: the platform takes 64 in one go.
local function save(only: number?)
	local batch, now_saved = {}, {}
	local function flush()
		if #batch == 0 then
			return
		end
		local done = now_saved
		db.transaction(batch, function(ok, problem)
			if not ok then
				return print(`levels not saved: {problem}`) -- and tried again with the next ones
			end
			for id, level in done do
				if tanks[id] then
					tanks[id].saved = level
				end
			end
		end)
		batch, now_saved = {}, {}
	end
	for id, tank in tanks do
		if not tank.street and (only == nil or only == id) and (not tank.saved or math.abs(tank.level - tank.saved) > 0.01) then
			table.insert(batch, {
				query = "INSERT INTO xel_fuel(id, plate, level) VALUES(?, ?, ?) ON CONFLICT(id) DO UPDATE SET plate = excluded.plate, level = excluded.level",
				values = { id, tank.plate, tank.level },
			})
			now_saved[id] = tank.level
			if #batch == 50 then
				flush()
			end
		end
	end
	flush()
end

local function learn(v)
	if v.state == "out" and v.object and not Config.without[v.model:lower()] then
		local tank = tanks[v.id]
		cars[v.object] = v
		if tank and tank.object ~= v.object then
			put(v, tank) -- out again as another car of the game's, which came with a gauge of its own
		end
		tank_of(v)
	end
end

-- Waits. False once the vehicle isn't that car any more: stored, fetched, gone.
local function still_out(object: number): boolean
	local old = cars[object]
	if not old then
		return false
	end
	if old.street then
		if car_model(object) == old.model then
			return true
		end
		cars[object], tanks[old.id] = nil, nil
		return false
	end
	local v, reason = XEL.vehicles.get(old.id)
	if (v and v.object == object) or (not v and reason ~= "not_found") then
		return true
	end
	cars[object] = nil
	return false
end

---------------------------------------------------------------------------
-- Driving
---------------------------------------------------------------------------

local trips = {} -- player number -> {object, pos, zone, at, held, warned}
local drivers = {} -- shared car number -> player number: one driver counts, whatever others say

local function leave(source: number)
	local trip = trips[source]
	if not trip then
		return
	end
	trips[source] = nil
	if drivers[trip.object] == source then
		drivers[trip.object] = nil
	end
	if trip.held then
		net.emit(source, "xel_fuel:hold", false)
	end
	local v = cars[trip.object]
	if v then
		save(v.id)
	end
end

local function liters(level: number): string
	return string.format("%d", math.floor(level + 0.5))
end

-- A car nobody owns, driven for two seconds: by then the core has said whose it is, if anyone's.
local since = {} -- player number -> {object, at}
local function stranger(source: number, object: number)
	local s = since[source]
	if not s or s.object ~= object then
		since[source] = { object = object, at = now() }
	elseif now() - s.at >= 2 and type(car_model) == "function" then
		local model = car_model(object)
		if model and not Config.without[model:lower()] then
			-- A shared number is never the number of a papers' row: below zero, they can't meet.
			cars[object] = { id = -object, street = true, object = object, model = model, plate = "" }
		end
	end
end

local NEAR = 0.05 -- of a tank: closer than that, the gauge is where it was put
local TAKES = 8 -- seconds a driver's game has to take a level before it is put again, and a rise to be paid for
local TRIES = 3

-- What the driver's gauge says of the tank. Falling is burning. Rising by itself is their game's word only: put back.
local function heed(v, tank, level: number)
	local set = tank.put
	if level < Config.tank * 0.001 then
		level = 0 -- the gauge stops a hair above
	end
	if not set then
		if level <= tank.level + Config.tank * NEAR then
			tank.level, tank.rose = math.min(tank.level, level), nil
		else
			-- At a pump of the game's it rises before the money is asked for.
			tank.rose = tank.rose or now()
			if now() - tank.rose >= TAKES then
				put(v, tank)
			end
		end
	elseif math.abs(level - tank.level) <= Config.tank * NEAR then
		tank.level, tank.put = math.min(tank.level, level), nil
	elseif level ~= set.was then
		set.since = set.since or now()
		if now() - set.since < TAKES then
			return
		elseif set.tries + 1 < TRIES then
			put(v, tank, set.tries + 1)
		else
			tank.level, tank.put = math.min(tank.level, level), nil -- it doesn't take it: what is less counts
		end
	end
end

local function follow(player)
	local source = player.source
	local p = record(source)
	local object = p and p.pos and type(p.car) == "table" and p.car.driver == true and p.car.object or nil
	local trip = trips[source]
	if trip and trip.object ~= object then
		leave(source)
		trip = nil
	end
	if object and not cars[object] and Config.street then
		stranger(source, object)
	end
	local v = object and cars[object]
	if not v or (drivers[object] and drivers[object] ~= source) then
		return
	end
	drivers[object] = source
	if not trip then
		trip = { object = object, pos = p.pos, zone = p.zone, at = now() }
		trips[source] = trip
	end
	local tank = tank_of(v)
	local way, time = XEL.distance(p.pos, trip.pos), now() - trip.at
	local gauge = tank and said(v)
	if gauge then
		heed(v, tank, gauge)
	elseif tank and p.zone == trip.zone and way <= Config.fastest * time + 5 then
		tank.level = math.max(0, tank.level - way / 1000 * Config.perKm)
	end
	trip.pos, trip.zone, trip.at = p.pos, p.zone, now()
	v.position, v.zone = p.pos, p.zone
	if not tank then
		return
	end

	local empty = tank.level <= 0
	if empty then
		if trip.warned ~= "empty" then
			trip.warned = "empty"
			player:notify(say("empty"), "error")
		end
	elseif tank.level > Config.tank * Config.low / 100 then
		trip.warned = nil
	elseif not trip.warned then
		trip.warned = "low"
		player:notify(say("low", { level = liters(tank.level) }), "warning")
	end
	-- Again every second: a game that let go between two seats takes it up again.
	if empty or trip.held then
		trip.held = empty
		net.emit(source, "xel_fuel:hold", empty)
	end
end

-- The gauge on the screen of everyone in the vehicle: told to the core when it moves by a percent. "game": theirs reads
-- the car's own.
local gauges = {} -- player number -> the last percent they were shown
local function gauge(source: number)
	local p = record(source)
	local v = p and type(p.car) == "table" and cars[p.car.object] or nil
	local tank = v and tanks[v.id]
	-- The last drops are still something: 0 is an empty tank.
	local level = if tank and not said(v) then math.ceil(tank.level / Config.tank * 100) elseif native then "game" else false
	if gauges[source] ~= level and type(call) == "function" then
		gauges[source] = level
		call("xel_core", "vehicleHud", source, { fuel = level })
	end
end

set_interval(1000, function()
	for _, player in XEL.getPlayers() do
		follow(player)
		gauge(player.source)
	end
end)

set_interval(30000, function()
	save()
end)

-- Forgets the vehicles that went back to their garage.
set_interval(60000, function()
	XEL.thread(function()
		local out = {}
		for object, v in table.clone(cars) do
			if still_out(object) then
				out[v.id] = true
			end
		end
		for id, tank in table.clone(tanks) do
			if not out[id] and (tank.street or tank.saved == tank.level) then
				tanks[id] = nil
			end
		end
	end)
end)

XEL.on("vehicleEntered", function(_, v)
	if not cars[v.object] or cars[v.object].street then
		learn(v)
	end
end)

-- After a restart of this resource, those already out are known by their owners.
XEL.on("playerLoaded", function(player)
	for _, v in player:getVehicles() or {} do
		if v.object and (not cars[v.object] or cars[v.object].street) then
			learn(v)
		end
	end
end)

-- The core started again: every vehicle is back in its garage.
XEL.on("ready", function()
	table.clear(cars)
	table.clear(gauges)
end)

on("resource_stopping", function()
	save()
	for source in gauges do
		call("xel_core", "vehicleHud", source, { fuel = native and "game" or false })
	end
end)

XEL.on("playerUnloaded", function(_, _, source)
	leave(source)
	gauges[source] = nil
end)

net.on("xel_fuel:old", function(source)
	local player = XEL.getPlayer(source)
	if player and XEL.cooldown(source, "old", 60) then
		player:notify(say("old"), "error", 10000)
	end
end)

---------------------------------------------------------------------------
-- Filling
---------------------------------------------------------------------------

local function able(player): boolean
	return player.source ~= nil
		and XEL.getPlayer(player.source) == player
		and not player.metadata.isDead
		and not player.metadata.cuffed
end

-- The owned vehicle they drive, or nil and what to tell them. "noCar": they are on foot.
local function driven(player)
	local p = player.source and record(player.source)
	if not p or type(p.car) ~= "table" then
		return nil, "noCar"
	elseif not p.car.driver then
		return nil, "notDriver"
	end
	local v = cars[p.car.object]
	if not v then
		return nil, "noFuel"
	end
	return v
end

local filling = {} -- vehicle id -> true: one thing at a time goes into a tank

-- Runs `fn` with the tank for itself, let go of even if it fails.
local function alone(player, v, fn)
	if filling[v.id] then
		return player:notify(say("busy"), "warning")
	end
	filling[v.id] = true
	local ok, problem = pcall(fn)
	filling[v.id] = nil
	if not ok then
		error(problem, 0)
	end
end

local function pour(v, tank, litres: number)
	tank.level = math.min(Config.tank, tank.level + litres)
	tanks[v.id] = tank
	put(v, tank)
	save(v.id)
end

-- Waits. How they pay, or nil.
local function account_for(player, title: string, price: number): string?
	local ways = {}
	for _, account in Config.accounts do
		local have = player:getMoney(account)
		table.insert(ways, { label = say(account), right = XEL.money(have), disabled = have < price, value = account, short = `{say(account)} ({XEL.money(price)})` })
	end
	return (player:menu({ title = title, subtitle = XEL.money(price), items = ways, game = true }))
end

local function at_pump(player, place): boolean
	local no
	if not able(player) then
		no = "unable"
	elseif not player:isNear(place, math.max(Config.pump.reach, (tonumber(place.data.radius) or 0) + 3)) then
		no = "walkedAway"
	end
	if no then
		player:notify(say(no), "warning")
	end
	return no == nil
end

-- Waits, as buy_can does. False when they step back to the menu before.
local function fill(player, place, v, litres: number, price: number): boolean?
	local total = math.ceil(litres * price)
	local title = say("fill", { litres = litres })
	local account = account_for(player, title, total)
	if not account then
		return false
	elseif not at_pump(player, place) then
		return
	end
	alone(player, v, function()
		local from = record(player.source).pos
		if not player:progress({ label = say("filling"), ms = math.max(1500, litres * Config.pump.ms) }) then
			return player:notify(say("stopped"), "warning")
		end
		if not at_pump(player, place) then
			return
		end
		if driven(player) ~= v or XEL.distance(record(player.source).pos, from) > 2 then
			return player:notify(say("moved"), "warning")
		end
		local tank = tank_of(v)
		if not tank or Config.tank - tank.level < litres then
			return player:notify(say("full"), "warning")
		end
		local ok, reason = player:removeMoney(account, total, say("reason"))
		if not ok then
			return player:notify(why(reason), "error")
		end
		-- Paid. Nobody else can fill this tank meanwhile, so it still fits.
		pour(v, tank, litres)
		player:notify(say("filled", { litres = litres, price = XEL.money(total) }), "success")
	end)
end

local function buy_can(player, place): boolean?
	local price = Config.jerrycan.price
	local account = account_for(player, say("buyCan"), price)
	if not account then
		return false
	elseif not at_pump(player, place) then
		return
	end
	local ok, reason = player:buy({ { name = "jerrycan", count = 1, price = price } }, account, say("can"))
	player:notify(ok and say("bought") or why(reason), ok and "success" or "error")
end

-- Waits. False when they step back from what they chose: then it is asked again.
local function serve(player, place): boolean?
	local price = tonumber(place.data.price)
	if not price or price ~= price or price <= 0 or price > 1000000 then
		price = Config.pump.price
	end
	local v, no = driven(player)
	local tank = v and tank_of(v)
	if v and not tank then
		return player:notify(say("wait"), "warning")
	end
	local items = {}
	if tank then
		local room = math.floor(Config.tank - tank.level)
		if room >= 1 then
			table.insert(items, { label = say("fill", { litres = room }), right = XEL.money(math.ceil(room * price)), icon = "fuel", value = room })
			table.insert(items, { label = say("some"), icon = "drop", value = "some" })
		else
			table.insert(items, { label = say("full"), disabled = true })
		end
	end
	if Config.jerrycan.price then
		table.insert(items, { label = say("buyCan"), right = XEL.money(Config.jerrycan.price), value = "can" })
	end
	if #items == 0 or (no and no ~= "noCar") then
		return player:notify(say(no or "full"), "warning")
	end
	-- What a litre costs, with the cents a place may ask.
	local each = if price % 1 == 0 then XEL.money(price) else (XEL.shared.config.currency or "$") .. string.format("%.2f", price)
	local gauge = tank and say("gauge", { level = liters(tank.level), tank = Config.tank }) .. " " or ""
	local choice = player:menu({ title = place.label, subtitle = gauge .. say("priceHelp", { price = each }), items = items, game = true })
	if not choice or not at_pump(player, place) then
		return
	end
	if choice == "can" then
		return buy_can(player, place)
	end
	local litres = choice
	if choice == "some" then
		local room = math.floor(Config.tank - tank.level)
		if room < 1 then
			return player:notify(say("full"), "warning")
		end
		local form = player:input({
			title = say("some"),
			fields = { { name = "litres", label = say("litres", { price = each }), type = "number", min = 1, max = room, default = math.min(10, room), required = true } },
		})
		if not form then
			return false
		elseif not at_pump(player, place) then
			return
		end
		litres = form.litres
	end
	return fill(player, place, v, litres, price)
end

XEL.registerPlaceType("fuel", {
	label = function() return say("place") end,
	prompt = function() return say("prompt") end,
	icon = "blip_store_gas_station",
	radius = 6,
	group = "fuel", -- as many stations as they like
	fields = { price = "what a litre costs here (else pump.price)" },
}, function(player, place)
	while serve(player, place) == false do
	end
end)

---------------------------------------------------------------------------
-- The game's own pumps
---------------------------------------------------------------------------

-- The "Refuel" row of the game's menu, where the platform hands it to us. The price is the game's: `pump.game` for an empty
-- tank. It takes no word of their game but the choice: the car, its level and the money are the server's.
net.on("xel_fuel:pump", function(source)
	XEL.thread(function()
		local player = XEL.getPlayer(source)
		if not player or not able(player) then
			return
		end
		local v, no = driven(player)
		local tank = v and tank_of(v)
		if not tank then
			return player:notify(say(if v then "wait" else no), "warning")
		end
		local litres = Config.tank - tank.level
		if litres < 0.5 then
			return player:notify(say("full"), "warning")
		end
		local price = math.max(1, math.ceil(litres / Config.tank * Config.pump.game))
		local account
		for _, one in Config.accounts do
			if player:getMoney(one) >= price then
				account = one
				break
			end
		end
		if not account then
			return player:notify(why("not_enough_money"), "error")
		end
		alone(player, v, function()
			local from = record(source).pos
			if not player:progress({ label = say("filling"), ms = math.max(1500, litres * Config.pump.ms) }) then
				return player:notify(say("stopped"), "warning")
			elseif not able(player) or driven(player) ~= v or XEL.distance(record(source).pos, from) > 2 then
				return player:notify(say("moved"), "warning")
			end
			local ok, reason = player:removeMoney(account, price, say("reason"))
			if not ok then
				return player:notify(why(reason), "error")
			end
			pour(v, tanks[v.id] or tank, litres)
			player:notify(say("filled", { litres = liters(litres), price = XEL.money(price) }), "success")
		end)
	end)
end)

-- Where it isn't handed to us, their game fills the car and takes the money, which the core books (`money.game`). How much
-- went in: their game reads it off the car, and what was paid says how much it can be. No answer: what was paid.
local LENIENT = 4 -- times what the money buys at `pump.game`: some vehicles have a smaller tank
local paid = {} -- player number -> {v, amount, from}

local function filled(source: number, share: any)
	local p = paid[source]
	if not p then
		return
	end
	paid[source] = nil
	local tank = tanks[p.v.id]
	if not tank or cars[p.v.object] ~= p.v then
		return
	end
	local bought = Config.tank * p.amount / Config.pump.game
	-- A level that didn't rise is no answer either: their game was still to pour.
	local level = if type(share) == "number" and share == share and share * Config.tank > p.from + 0.005 * Config.tank
		then math.min(math.clamp(share, 0, 1) * Config.tank, p.from + bought * LENIENT)
		else p.from + bought
	level = math.max(math.min(level, Config.tank), tank.level)
	tank.level = if level >= Config.tank * 0.97 then Config.tank else level
	put(p.v, tank)
	save(p.v.id)
end

-- The car beside them, or the one they are in.
local function at_hand(source: number)
	local p = record(source)
	if not p or not p.pos then
		return nil
	elseif type(p.car) == "table" and p.car.object then
		return cars[p.car.object]
	end
	local best, least = nil, Config.pump.reach
	for _, one in cars do
		local d = one.position and XEL.distance(one.position, p.pos) or math.huge
		if d <= least and (one.zone or 0) == p.zone then
			best, least = one, d
		end
	end
	return best
end

if native then
	on("xel:moneyChanged", function(source, _, _, delta, reason)
		if reason ~= "the game: petrol" or type(delta) ~= "number" or delta >= 0 then
			return
		end
		local v = at_hand(source)
		local tank = v and tanks[v.id]
		local before = paid[source]
		if not tank then
			return
		elseif before and before.v == v then
			before.amount -= delta -- in two parts: cash, then the bank
			return
		elseif before then
			filled(source) -- another car already
		end
		local p = { v = v, amount = -delta, from = tank.level }
		paid[source] = p
		net.emit(source, "xel_fuel:read", v.object)
		set_timeout(9000, function()
			if paid[source] == p then
				filled(source)
			end
		end)
	end)
	net.on("xel_fuel:read", function(source, object, share)
		local p = paid[source]
		if p and p.v.object == object then
			filled(source, share)
		end
	end)
	on("player_left", function(p)
		filled(type(p) == "table" and p.id or p)
	end)
end

---------------------------------------------------------------------------
-- The jerrycan
---------------------------------------------------------------------------

XEL.registerItem("jerrycan", {
	label = function() return say("can") end,
	description = function() return say("canHelp", { litres = Config.jerrycan.litres }) end,
	weight = Config.jerrycan.weight,
})

-- The vehicle they drive, or the closest one beside them; nil and what to tell them.
local function beside(player)
	if not able(player) then
		return nil, "unable"
	end
	local v, no = driven(player)
	if v or no ~= "noCar" then
		return v, no
	end
	local me = record(player.source)
	local best, least = nil, Config.jerrycan.reach
	for _, one in cars do
		local d = XEL.distance(one.position, me.pos)
		if d <= least and (one.zone or 0) == me.zone then
			best, least = one, d
		end
	end
	return best, "noCar"
end

XEL.registerUsableItem("jerrycan", function(player)
	local rule = Config.jerrycan
	local v, no = beside(player)
	if not v then
		return player:notify(say(no), "warning")
	end
	-- Its place in the list may be old: it can have gone home since.
	if not still_out(v.object) then
		return player:notify(say("noCar"), "warning")
	end
	alone(player, v, function()
		local tank = tank_of(v)
		if not tank then
			return player:notify(say("wait"), "warning")
		elseif Config.tank - tank.level < rule.litres then
			return player:notify(say("full"), "warning")
		end
		local spot = v.position
		if not player:progress({ label = say("filling"), ms = rule.ms }) then
			return player:notify(say("stopped"), "warning")
		end
		if not still_out(v.object) or beside(player) ~= v or XEL.distance(v.position, spot) > 2 then
			return player:notify(say("moved"), "warning")
		end
		-- First the can, then what is in it.
		local ok, reason = player:removeItem("jerrycan", 1)
		if not ok then
			return player:notify(why(reason), "error")
		end
		pour(v, tank, rule.litres)
		player:notify(say("poured", { litres = rule.litres }), "success")
	end)
end)

---------------------------------------------------------------------------
-- The gauge
---------------------------------------------------------------------------

XEL.registerCommand(Config.command, { help = function() return say("help") end, playersOnly = true }, function(ctx)
	local p = record(ctx.source)
	local v = p and type(p.car) == "table" and cars[p.car.object]
	local tank = v and tank_of(v)
	if not tank then
		return ctx.player:notify(say("noFuel"), "info")
	end
	ctx.player:notify(say("gauge", { level = liters(tank.level), tank = Config.tank }), "info")
end)
