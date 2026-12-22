-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Garages and the impound. A dealership delivers what it sold into a garage.
-- The core keeps the papers of every vehicle and makes the cars; this decides who
-- may ask for which one, and where.

local record = player -- the platform's player(id): below, `player` is a character
local english = Config.text.en
-- The server's language, unless this config names another. Known once the core has
-- answered, so it is looked up each time.
local mine = setmetatable({}, {
	__index = function(_, key)
		return (Config.text[XEL.language(Config.locale)] or english)[key]
	end,
})

-- A line of Config.text, English where the translation lacks it.
local function say(key: string, values): string
	local text = mine[key] or english[key] or key
	if values then
		text = text:gsub("{(%w+)}", values)
	end
	return text
end

-- The core's short reason, in words.
local function why(reason): string
	local code = tostring(reason)
	local list = mine.reasons or english.reasons
	local text = list[code] or english.reasons[code]
	if not text then
		print("refused: " .. code) -- one config.luau has no words for: the owner should see it
		text = list.other or english.reasons.other
	end
	return text
end

-- How far one may be: further when the place itself was made bigger.
local function reach(place): number
	return math.max(Config.reach, (tonumber(place.data.radius) or 0) + 3)
end

-- Still connected, still this character, up and with their hands free, still at the place.
local function near(player, place): boolean
	return player.source ~= nil and XEL.getPlayer(player.source) == player and not player.metadata.isDead
		and not player.metadata.cuffed and player:isNear(place, reach(place))
end

-- The same, and tells them. Asked again after every wait.
local function here(player, place): boolean
	if near(player, place) then
		return true
	end
	player:notify(say("walkedAway"), "warning")
	return false
end

-- A place with `job` in its data is for that job only, and from `grade` up. The core
-- looks at the job when the key is pressed; not at the grade, and not again later.
local function allowed(player, place): boolean
	local data = place.data
	if not data.job or player:hasJob(data.job, tonumber(data.grade)) then
		return true
	end
	player:notify(say("jobOnly"), "error")
	return false
end

local function ready(player): boolean
	if XEL.cooldown(player.source, "vehicle", Config.pause) then
		return true
	end
	player:notify(say("slowDown"), "warning")
	return false
end

-- Where vehicles can wait, by name. Nil when the core didn't answer.
local function garages()
	local list = XEL.getPlaces("garage")
	if not list then
		return nil
	end
	local out = {}
	for _, p in list do
		out[p.name] = p
	end
	return out
end

-- Whether one of their vehicles can be taken out at this place. One whose garage was
-- removed, or is for a job they no longer have, can be taken out anywhere: nobody
-- loses a car that way.
local function waits_at(player, v, place, known): boolean
	if v.state ~= "stored" then
		return false
	end
	if Config.anyGarage or v.garage == place.name then
		return true
	end
	if not known then
		return false
	end
	local home = known[v.garage]
	return home == nil or (home.data.job ~= nil and not player:hasJob(home.data.job, tonumber(home.data.grade)))
end

-- One of their vehicles as it is now, not as the menu showed it.
local function find(player, id)
	for _, v in player:getVehicles() or {} do
		if v.id == id then
			return v
		end
	end
	return nil
end

-- Where the vehicles of a garage or of an impound appear: the "vehiclespawn" places with its name, or with its name,
-- a dash and a number ("city", "city-2", "city-3"). Several: a garage takes the nearest free one, at an impound the
-- player picks.
local function spots(place)
	local list, start = {}, place.name .. "-"
	for _, p in XEL.getPlaces("vehiclespawn") or {} do
		if p.name == place.name or (p.name:sub(1, #start) == start and p.name:sub(#start + 1):match("^%d+$")) then
			table.insert(list, {
				name = p.name,
				label = p.ownLabel ~= nil and p.ownLabel ~= "" and p.ownLabel or nil,
				at = { x = p.x, y = p.y, z = p.z },
				heading = tonumber(p.data.heading) or p.heading,
			})
		end
	end
	table.sort(list, function(a, b)
		return (tonumber(a.name:match("%-(%d+)$")) or 1) < (tonumber(b.name:match("%-(%d+)$")) or 1)
	end)
	return list
end

-- Somebody stands there, or sits in something there.
local function taken(spot): boolean
	for _, p in players() do
		if p.pos and XEL.distance(p.pos, spot.at) < Config.spotRoom then
			return true
		end
	end
	return false
end

-- What to call a place: its label, with its name when the label is the usual one.
local function called(p): string
	if p.label == say(p.type) or p.label == p.type then
		return `{say(p.type)} ({p.name})`
	end
	return p.label
end

---------------------------------------------------------------------------
-- Garages
---------------------------------------------------------------------------

local function take_out(player, place, id): boolean
	if not here(player, place) or not allowed(player, place) or not ready(player) then
		return false
	end
	local known = garages()
	local v = find(player, id)
	if not here(player, place) then
		return false
	end
	if not v or not waits_at(player, v, place, known) then
		player:notify(say("moved"), "error")
		return false
	end
	local list, me = spots(place), player:position()
	table.sort(list, function(a, b)
		return XEL.distance(a.at, me) < XEL.distance(b.at, me)
	end)
	local car, reason = XEL.vehicles.takeOut(player, id, #list > 0 and { spots = list } or nil)
	if not car and reason == "no_space" and #list > 0 and Config.whenFull == "front" then
		car, reason = XEL.vehicles.takeOut(player, id) -- in front of them, as at a garage with no spot
	end
	if not car then
		player:notify(why(reason), "error")
		return false
	end
	player:notify(say("takenOut", { label = v.label }), "success")
	return true
end

local function in_use(v): boolean
	for _, p in players() do
		if type(p.car) == "table" and p.car.object == v.object then
			return true
		end
	end
	return false
end

local function store(player, place, object: number)
	if not ready(player) then
		return
	end
	local list, reason = player:getVehicles()
	if not list then
		return player:notify(why(reason), "error")
	end
	-- Their own only: another's car put in a garage its owner can't use would be lost.
	local v
	for _, one in list do
		if one.object == object then
			v = one
		end
	end
	if not v then
		return player:notify(say("notYours"), "error")
	end
	if not here(player, place) then
		return
	end
	local ok
	ok, reason = XEL.vehicles.store(player, place.name, v.id)
	if not ok then
		return player:notify(why(reason), "error")
	end
	player:notify(say("putAway", { label = v.label }), "success")
end

-- On foot, beside it.
local function store_empty(player, place, id: number, label: string)
	if not here(player, place) or not ready(player) then
		return
	end
	local ok, reason = XEL.vehicles.store(player, place.name, id)
	player:notify(ok and say("putAway", { label = label }) or why(reason), ok and "success" or "error")
end

local function whereabouts(v, known): string
	if v.state == "out" then
		return say("out")
	elseif v.state == "impound" then
		return say("impounded")
	end
	local garage = known and known[v.garage]
	return say("stored", { garage = garage and called(garage) or v.garage })
end

local function open_garage(player, place)
	if not here(player, place) or not allowed(player, place) then
		return
	end
	-- At the wheel, the key means "put it away": no menu to go through.
	local me = record(player.source)
	if me and type(me.car) == "table" then
		return store(player, place, me.car.object)
	end
	while near(player, place) do
		local known = garages()
		local list, reason = player:getVehicles()
		if not list then
			return player:notify(why(reason), "error")
		end
		local items, others = {}, {}
		for _, v in list do
			if v.state == "out" and v.position and XEL.distance(v.position, place) <= 25 and not in_use(v) then
				table.insert(items, 1, { label = say("storeThis", { label = v.label }), right = v.plate, value = { store = v.id, label = v.label } })
			elseif waits_at(player, v, place, known) then
				table.insert(items, { label = v.label, right = v.plate, value = v.id })
			else
				table.insert(others, { label = v.label, right = v.plate, description = whereabouts(v, known) })
			end
		end
		if #items == 0 then
			items[1] = { label = say("nothingHere"), disabled = true }
		end
		if #others > 0 then
			table.insert(items, { label = say("elsewhere"), right = tostring(#others), value = "others" })
		end
		local choice = player:menu({ title = place.label, subtitle = say("pickOne"), items = items })
		if not choice then
			return
		elseif type(choice) == "table" then
			return store_empty(player, place, choice.store, choice.label)
		elseif choice == "others" then
			player:menu({ title = say("elsewhere"), items = others })
		elseif take_out(player, place, choice) then
			return
		end
	end
end

---------------------------------------------------------------------------
-- The impound
---------------------------------------------------------------------------

-- What getting it back costs; nil for a vehicle the impound has no business with.
local function price_of(v): number?
	if v.state == "impound" then
		return v.fee or 0
	elseif v.state == "out" then
		return Config.towFee
	end
	return nil
end

-- The closest garage anyone may use: where a released vehicle waits.
local function nearest(place, known)
	local best, least = nil, math.huge
	for _, p in known or {} do
		local d = XEL.distance(p, place)
		if d < least and not p.data.job then
			best, least = p, d
		end
	end
	return best
end

-- Which spot first: the one they pick when there are several, then the free ones nearest them.
-- "garage": they would rather leave it there.
local function order_of(player, place, list, home: string)
	local me = player:position()
	local function far(spot)
		return me and XEL.distance(me, spot.at) or 0
	end
	local free = {}
	for _, spot in list do
		free[spot] = not taken(spot)
	end
	local order = table.clone(list)
	table.sort(order, function(a, b)
		if free[a] ~= free[b] then
			return free[a]
		end
		return far(a) < far(b)
	end)
	if #list < 2 then
		return order
	end
	local items = {}
	for i, spot in list do
		items[i] = {
			label = spot.label or say("spot", { n = i }),
			right = `{math.floor(far(spot))} m`,
			description = not free[spot] and say("spotTaken") or nil,
			value = i,
		}
	end
	table.insert(items, { label = say("leaveIt", { garage = home }), value = "garage" })
	-- Closed: the nearest free one, as with a single spot.
	local choice = player:menu({ title = say("whereTitle"), subtitle = say("whereHelp"), items = items })
	if choice == "garage" then
		return "garage"
	end
	local picked = list[choice]
	if picked then
		table.remove(order, table.find(order, picked))
		table.insert(order, 1, picked)
	end
	return order
end

-- Brings a vehicle just paid for out at the impound. False: it stays in its garage.
local function bring_out(player, place, v, home: string): boolean
	local list = spots(place)
	if #list == 0 then
		-- No spot put down: in front of them.
		return near(player, place) and XEL.vehicles.takeOut(player, v.id) ~= nil
	end
	local order = order_of(player, place, list, home)
	if order == "garage" then
		return false
	end
	for _, spot in order do
		if not near(player, place) then
			return false
		end
		local car, reason = XEL.vehicles.takeOut(player, v.id, { at = spot.at, heading = spot.heading })
		if car then
			return true
		elseif reason ~= "no_space" then
			player:notify(why(reason), "warning")
			return false
		end
	end
	return false
end

-- `shown` is the price they agreed to.
local function pay(player, place, id, shown: number, account: string)
	if not here(player, place) or not ready(player) then
		return
	end
	local garage = nearest(place, garages())
	local v = find(player, id)
	if not here(player, place) then
		return
	end
	local fee = v and price_of(v)
	if not v or not fee then
		return player:notify(why("not_impounded"), "error")
	end
	if fee ~= shown then
		return player:notify(say("feeChanged"), "warning")
	end
	if v.state == "out" and in_use(v) then
		return player:notify(say("inUse"), "error")
	end

	local ok, reason = true, nil
	if fee > 0 then
		ok, reason = player:removeMoney(account, fee, say("impoundReason", { label = v.label }))
		if not ok then
			return player:notify(why(reason), "error")
		end
	end
	local bring = v.state == "out" and XEL.vehicles.recall or XEL.vehicles.release
	ok, reason = bring(v.id, garage and garage.name)
	if not ok and reason == "timeout" then
		-- No answer isn't a no: look before giving the money back.
		local after = XEL.vehicles.get(v.id)
		ok = after ~= nil and after.state == "stored"
	end
	if not ok then
		player:notify(why(reason), "error")
		if fee > 0 then
			local back, problem = player:addMoney(account, fee, say("refundReason", { label = v.label }))
			if back then
				player:notify(say("refunded"), "info")
			else
				print(`owed: {fee} ({account}) to {player.fullname} {player.citizenid}, vehicle {v.plate}: {problem}`)
			end
		end
		return
	end

	-- Theirs again: out at once, at one of the impound's spots. If it can't, it waits in the garage.
	local home = garage and called(garage) or v.garage
	if bring_out(player, place, v, home) then
		return player:notify(say("takenOut", { label = v.label }), "success")
	end
	player:notify(say("released", { label = v.label, garage = home }), "success", 8000)
end

local function open_impound(player, place)
	if not here(player, place) or not allowed(player, place) then
		return
	end
	local list, reason = player:getVehicles()
	if not list then
		return player:notify(why(reason), "error")
	end
	local items = {}
	for _, v in list do
		local fee = price_of(v)
		if fee then
			table.insert(items, {
				label = `{v.label} ({v.plate})`,
				description = v.state == "out" and say("tow") or v.note,
				right = fee > 0 and XEL.money(fee) or say("free"),
				value = v.id,
				fee = fee,
				name = v.label,
			})
		end
	end
	if #items == 0 then
		items[1] = { label = say("nothingImpounded"), disabled = true }
	end
	while true do
		local id, item = player:menu({ title = place.label, subtitle = say("impoundHelp"), items = items })
		if not id or not here(player, place) then
			return
		end
		local ways = {}
		if item.fee == 0 then
			ways[1] = { label = say("take"), value = Config.accounts[1] }
		else
			for _, account in Config.accounts do
				local have = player:getMoney(account)
				table.insert(ways, { label = say(account), right = XEL.money(have), disabled = have < item.fee, value = account })
			end
		end
		local title = say("payTitle", { label = item.name, fee = item.right })
		local account = player:menu({ title = title, items = ways })
		if account then
			return pay(player, place, id, item.fee, account)
		end
	end
end

-- `fields`: the settings /place tells admins about when they put one down.
local ACCESS = { job = "only for people with this job", grade = "with job: from this grade up" }

XEL.registerPlaceType(
	"garage",
	{ label = function() return say("garage") end, prompt = function() return say("garagePrompt") end, icon = "blip_garage", colour = "teal", radius = 4, fields = ACCESS, next = "vehiclespawn", group = "garages", need = true, jobs = "optional" },
	function(player, place)
		open_garage(player, place)
	end
)

XEL.registerPlaceType(
	"impound",
	{ label = function() return say("impound") end, prompt = function() return say("impoundPrompt") end, icon = "blip_car", colour = "teal", radius = 3, fields = ACCESS, next = "vehiclespawn", group = "garages", need = true },
	open_impound
)

-- Nothing to press here: a point this file looks up.
XEL.registerPlaceType("vehiclespawn", {
	label = function() return say("vehiclespawn") end,
	hidden = true,
	group = "garages",
	fields = { heading = "the way vehicles face, in degrees: 0 north, 90 west" },
	-- The name of its garage or impound; an impound's others add -2, -3...
}, function() end)

-- "dealerdelivery" was a garage where nothing could be stored. The database made its places garages
-- (schema 6); one written in config/places.luau is the owner's to change.
XEL.thread(function()
	local old = XEL.getPlaces("dealerdelivery")
	if old and #old > 0 then
		print(`{#old} place(s) of type "dealerdelivery" in config/places.luau: write "garage" instead`)
	end
end)
