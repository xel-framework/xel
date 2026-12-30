-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Parcels from a depot to places that are on the map already. A round is kept with the
-- character, so it outlives logging out and restarts. What proves a delivery is a parcel
-- of that round taken from what they carry, the bag too: there are never more of those than places.

local record = player -- the platform's player(id): elsewhere `player` is a character
local KEY = "xel_delivery" -- the metadata a round is kept in
local ITEM = "parcel"
local NEAR = 60 -- metres: from here on they count as arrived

-- citizen id -> {id, stops = {{x, y, z, label, done}}, from = {x, y, z}, at, till, account, deposit}
-- at: when they left `from`; till: when it is over. Both in os.time(), for after a restart.
local rounds = {}
local live = {} -- round id -> {seen = {stop -> time}, refused = {stop -> true}, busy}: not worth keeping
local blind = {} -- player number -> true: their game shows no marks
local choosing = {} -- citizen id -> true while they take a round
local taken = {} -- citizen id -> {count, till}: rounds this hour

local function texts()
	return Config.text[XEL.language(Config.locale)] or Config.text.en
end

local function say(key: string, values): string
	return (((texts()[key] or Config.text.en[key]):gsub("{(%w+)}", values or {})))
end

local function why(reason): string
	local list = texts().reasons or Config.text.en.reasons
	return list[reason] or list.other
end

XEL.registerItem(ITEM, {
	label = function() return say("item") end,
	description = function() return say("itemHelp") end,
	weight = Config.weight,
})

local function live_of(round)
	local l = live[round.id]
	if not l then
		l = { seen = {}, refused = {}, busy = false }
		live[round.id] = l
	end
	return l
end

local function remaining(round): number
	local n = 0
	for _, stop in round.stops do
		if not stop.done then
			n += 1
		end
	end
	return n
end

local function show(player)
	if not player.source then
		return
	end
	local round, list = rounds[player.citizenid], {}
	for _, stop in round and round.stops or {} do
		if not stop.done then
			table.insert(list, { x = stop.x, y = stop.y, z = stop.z, label = stop.label, first = stop == round.first or nil })
		end
	end
	net.emit(player.source, "xel_delivery:stops", list)
end

local function keep(player, round)
	return player:setMeta(KEY, round or false)
end

-- On their feet, with free hands, out of any car, in the shared world.
local function able(player): boolean
	local who = player.source and record(player.source)
	return who ~= nil
		and who.zone == 0
		and type(who.car) ~= "table"
		and XEL.getPlayer(player.source) == player
		and not player.metadata.isDead
		and not player.metadata.cuffed
end

-- Takes up to `most` parcels of a round out of their pockets and their bag; how many it took.
local function take_parcels(player, round, most: number): number
	local n = 0
	for _, item in player:getItems() or {} do
		if item.name == ITEM and item.metadata and item.metadata.round == round.id and n < most then
			local part = math.min(item.count, most - n)
			if player:exchange({ take = { { name = ITEM, count = part, slot = item.slot, metadata = item.metadata, inBag = item.inBag } } }) then
				n += part
			end
		end
	end
	return n
end

-- Over, however it went. The parcels go; `refund`: their deposit comes back. From the
-- first line on nothing more can be handed over.
local function finish(player, round, refund: boolean): number
	rounds[player.citizenid] = nil
	live[round.id] = nil
	round.over = true
	show(player)
	keep(player, nil)
	local back = take_parcels(player, round, #round.stops) * round.deposit
	if not refund or back == 0 then
		return 0
	end
	local ok, reason = player:addMoney(round.account, back, say("depositReason"))
	if not ok then
		print(`{player.citizenid}: deposit of {back} not given back: {reason}`)
		player:notify(why(reason), "error")
		return 0
	end
	return back
end

---------------------------------------------------------------------------
-- Handing over
---------------------------------------------------------------------------

local function fare(round, stop): (number, number)
	local meters = XEL.distance(round.from, stop)
	return math.min(Config.maxPay, math.floor(Config.base + meters / 1000 * Config.perKm)), meters
end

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

local function hand_over(player, round, i: number)
	local stop, l = round.stops[i], live_of(round)
	local function there(): boolean
		return rounds[player.citizenid] == round and not stop.done and able(player) and player:isNear(stop, Config.reach + 1)
	end
	local done = player:progress({ label = say("handing"), ms = Config.seconds * 1000 })
	if not there() then
		return
	elseif not done then
		l.refused[i] = true
		return player:notify(say("stopped"), "warning")
	end
	-- Marked before any wait, and the parcel before the money: nothing is paid twice.
	stop.done = true
	if take_parcels(player, round, 1) == 0 then
		stop.done = nil
		l.refused[i] = true
		return player:notify(say("noParcel"), "error")
	end
	-- By when they got here, not by when they hand it over: waiting doesn't help someone
	-- who was here in no time.
	local pay, meters = fare(round, stop)
	local seconds = (l.seen[i] or os.time()) - round.at + 1
	local fast = seconds < (meters - NEAR) / Config.maxSpeed
	if fast then
		pay = 0
	end
	local ok, reason = true, nil
	if pay + round.deposit > 0 then
		ok, reason = player:addMoney(round.account, pay + round.deposit, say("payReason", { label = stop.label }))
	end
	if not ok and reason ~= "timeout" then
		stop.done = nil
		l.refused[i] = true
		XEL.call("item.giveBack", player.citizenid, ITEM, 1, { round = round.id }) -- even if their pockets filled up meanwhile
		return player:notify(why(reason), "error")
	end
	round.from = { x = stop.x, y = stop.y, z = stop.z }
	round.at = os.time()
	table.clear(l.seen)
	if not ok then
		player:notify(why(reason), "error") -- no answer: the money may have arrived
	else
		player:notify(say(fast and "tooFast" or "delivered", { label = stop.label, price = XEL.money(pay) }), fast and "warning" or "success")
		for_company(player, pay)
	end
	if round.over then
		return -- given up at this very moment: the others went then
	elseif remaining(round) == 0 then
		finish(player, round, false)
		return player:notify(say("finished"), "success")
	end
	keep(player, round) -- also when they have just left: for when they are back
	show(player)
end

-- Once a second: who has arrived, who stands on a mark, whose time is up.
local function look(player, round)
	if os.time() >= round.till then
		finish(player, round, false)
		return player:notify(say("late"), "warning", 10000)
	end
	local who, l = record(player.source), live_of(round)
	if not who or not who.pos or who.zone ~= 0 then
		return
	end
	for i, stop in round.stops do
		local d = not stop.done and XEL.distance(who.pos, stop) or math.huge
		if d <= NEAR then
			l.seen[i] = l.seen[i] or os.time()
		end
		if d > Config.reach + 2 then
			l.refused[i] = nil
		elseif d <= Config.reach and not l.refused[i] and not l.busy and able(player) then
			l.busy = true
			local ok, reason = pcall(hand_over, player, round, i)
			l.busy = false
			if not ok then
				error(reason, 0)
			end
			return
		end
	end
end

set_interval(1000, function()
	for citizenid, round in table.clone(rounds) do
		local player = XEL.getPlayerByCitizenId(citizenid)
		if player then
			XEL.thread(look, player, round)
		end
	end
end)

---------------------------------------------------------------------------
-- The depot
---------------------------------------------------------------------------

-- Minutes until they may have another round, or nil.
local function enough(citizenid: string): number?
	local t = taken[citizenid]
	if Config.perHour <= 0 or not t or now() >= t.till or t.count < Config.perHour then
		return nil
	end
	return math.ceil((t.till - now()) / 60)
end

local function count_round(citizenid: string)
	local t = taken[citizenid]
	if not t or now() >= t.till then
		t = { count = 0, till = now() + 3600 }
		taken[citizenid] = t
	end
	t.count += 1
end

set_interval(600000, function()
	for citizenid, t in table.clone(taken) do
		if now() >= t.till then
			taken[citizenid] = nil
		end
	end
end)

-- Waits. Places to go from a depot, in any order, each far enough from the others.
local function destinations(depot)
	local all = {}
	for _, p in XEL.getPlaces() or {} do
		if table.find(Config.types, p.type) and not p.data.job and not p.data.gang and XEL.distance(p, depot) >= Config.away then
			table.insert(all, p)
		end
	end
	for i = #all, 2, -1 do
		local j = math.random(1, i)
		all[i], all[j] = all[j], all[i]
	end
	local list = {}
	for _, p in all do
		local free = true
		for _, other in list do
			free = free and XEL.distance(p, other) >= Config.apart
		end
		if free then
			table.insert(list, { x = p.x, y = p.y, z = p.z, label = p.label })
			if #list == Config.most then
				break
			end
		end
	end
	return list
end

local function at_depot(player, place): boolean
	if not able(player) then
		player:notify(say("unable"), "error")
		return false
	elseif not player:isNear(place, math.max(5, (tonumber(place.data.radius) or 0) + 3)) then
		player:notify(say("walkedAway"), "warning")
		return false
	end
	return true
end

local function take_round(player, place)
	local minutes = enough(player.citizenid)
	if minutes then
		return player:notify(say("enough", { minutes = minutes }), "warning")
	end
	local stops = destinations(place)
	if #stops < Config.fewest then
		print(`depot "{place.name}": {#stops} places to deliver to, {Config.fewest} needed (Config.types, away and apart in config.luau)`)
		return player:notify(say("nowhere"), "warning")
	end
	local items = {}
	for n = Config.fewest, #stops do
		table.insert(items, {
			label = say("parcels", { count = n }),
			right = say("deposit", { price = XEL.money(n * Config.deposit) }),
			icon = "parcel",
			value = n,
		})
	end
	local count = player:menu({ title = say("offer"), subtitle = say("offerHelp", { minutes = Config.minutes }), items = items, game = true })
	if not count or not at_depot(player, place) then
		return
	end
	for i = #stops, count + 1, -1 do
		stops[i] = nil
	end
	local round = {
		id = string.format("%x%06x", os.time(), math.random(0, 0xFFFFFF)),
		stops = stops,
		from = { x = place.x, y = place.y, z = place.z },
		at = os.time(),
		till = os.time() + Config.minutes * 60,
		account = Config.accounts[1],
		deposit = Config.deposit,
	}
	-- Deposit and parcels in one step: no parcel without its deposit, nor the other way.
	local ok, reason
	for _, account in Config.accounts do
		round.account = account
		-- Kept first. A round without parcels is worth nothing; parcels without a round
		-- would be a deposit lost.
		ok, reason = keep(player, round)
		if ok then
			ok, reason = player:buy(
				{ { name = ITEM, count = count, price = Config.deposit, metadata = { round = round.id } } },
				account,
				say("depositReason")
			)
		end
		if ok or reason ~= "not_enough_money" then
			break
		end
	end
	if not ok and reason ~= "timeout" then
		keep(player, nil)
		return player:notify(why(reason), "error")
	end
	count_round(player.citizenid)
	if not player.source then
		return -- gone meanwhile: it waits for them
	end
	rounds[player.citizenid] = round
	show(player)
	player:notify(say("started", { count = count }), "success", 10000)
	if blind[player.source] then
		player:notify(say("noMarks"), "warning", 10000)
	end
end

local function left_line(round): string
	return say("left", { count = remaining(round), minutes = math.max(0, math.ceil((round.till - os.time()) / 60)) })
end

local function bring_back(player, place)
	local round = rounds[player.citizenid]
	local choice = player:menu({
		title = say("round"),
		subtitle = left_line(round),
		items = { { label = say("giveBack"), description = say("giveBackHelp"), icon = "parcel", value = true, short = `{say("giveBack")} ({left_line(round)})` } },
		game = true,
	})
	if not choice or not at_depot(player, place) or rounds[player.citizenid] ~= round then
		return
	end
	local back = finish(player, round, true)
	player:notify(say("broughtBack", { price = XEL.money(back) }))
end

XEL.registerPlaceType("delivery", {
	label = function() return say("depot") end,
	prompt = function() return say("depotPrompt") end,
	radius = 2,
	group = "delivery",
	need = true,
}, function(player, place)
	if not at_depot(player, place) then
		return
	end
	local id = player.citizenid
	if rounds[id] then
		return bring_back(player, place)
	elseif choosing[id] then
		return player:notify(say("slowDown"), "warning")
	end
	choosing[id] = true
	local ok, reason = pcall(take_round, player, place)
	choosing[id] = nil -- also when something broke, or they could never take one again
	if not ok then
		error(reason, 0)
	end
end)

---------------------------------------------------------------------------
-- /delivery: what is left, and giving up
---------------------------------------------------------------------------

local function where(player, stop): string
	local at = player:position()
	if not at then
		return ""
	end
	local meters = XEL.distance(at, stop)
	-- x grows to the east and y to the north. Clockwise from north, in eighths.
	local eighth = math.floor(math.deg(math.atan2(stop.x - at.x, stop.y - at.y)) / 45 + 0.5) % 8 + 1
	return say("where", {
		distance = math.floor(meters),
		direction = (texts().directions or Config.text.en.directions)[eighth],
	})
end

XEL.registerCommand("delivery", { help = function() return say("helpCommand") end, playersOnly = true }, function(ctx)
	local player = ctx.player
	local round = rounds[player.citizenid]
	if not round then
		return player:notify(say("noRound"))
	end
	local price = say("giveUpHelp", { price = XEL.money(remaining(round) * round.deposit) })
	local items = {}
	for _, stop in round.stops do
		if not stop.done then
			local at = where(player, stop)
			table.insert(items, {
				label = stop.label, description = at, icon = "pin", right = stop == round.first and say("onMap") or nil, value = stop,
				short = if at ~= "" then `{stop.label}, {at}` else nil,
			})
		end
	end
	table.insert(items, { label = say("giveUp"), description = price, icon = "cross", value = "stop" })
	local choice = player:menu({ title = say("round"), subtitle = left_line(round), items = items, game = true })
	if type(choice) == "table" then
		-- The one they go to now: a beam they see from far, and its mark on the map.
		if rounds[player.citizenid] == round and not choice.done then
			round.first = choice
			show(player)
			player:notify(say("goingTo", { place = choice.label }))
		end
		return
	end
	if choice ~= "stop" or not player:confirm(say("giveUpSure"), price) then
		return
	end
	if rounds[player.citizenid] == round then
		finish(player, round, false)
		player:notify(say("gaveUp"))
	end
end)

---------------------------------------------------------------------------
-- Coming and going
---------------------------------------------------------------------------

-- Also when this resource or the core restarts. The time went on while they were away.
XEL.on("playerLoaded", function(player)
	local round = player:getMeta(KEY)
	if type(round) == "table" and type(round.stops) == "table" and not rounds[player.citizenid] then
		rounds[player.citizenid] = round -- `look` ends it if it is late
		show(player)
	end
end)

XEL.on("playerUnloaded", function(player)
	local round = rounds[player.citizenid]
	if round then
		rounds[player.citizenid] = nil
		live[round.id] = nil
	end
end)

-- Their game has the script now, and may have missed the marks.
net.on("xel_delivery:hello", function(source, able_to_show)
	blind[source] = able_to_show == false or nil
	local player = XEL.getPlayer(source)
	if player and XEL.cooldown(source, "hello", 1) then
		show(player)
	end
end)

on("player_left", function(p)
	blind[p.id] = nil
end)
