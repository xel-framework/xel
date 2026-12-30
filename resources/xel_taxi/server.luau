-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Taxis. A call goes from "waiting" to "coming" (a driver has it), "riding" (both in the same
-- vehicle, the meter runs) and "due" (over, not paid yet). Who sits where and how far they
-- went is what the server sees. All of it is in memory: a restart ends every ride for free.

local record = player -- the platform's player(id): below, `player` is a character
local words = XEL.texts(Config.text, Config.locale)
local say = words.say
local rule = Config.fares

-- id -> {id, state, customer, name, at = {x, y, z}, since, driver?, driverName?, meter?, out?, told?}
local rides = {}
local last_id = 0
local fares = {} -- driver's citizen id -> a fare of the game's own: {from, to, aboard, till, price, ...}
local blind = {} -- player number -> true: their game shows no marks
local taken = {} -- citizen id -> {count, till}: fares this hour

-- The core's short reason, in words.
local function why(reason): string
	return words.get("reasons", tostring(reason)) or words.get("reasons", "other")
end

local function tell(citizenid: string?, key: string, values, kind: string?)
	local live = citizenid and XEL.getPlayerByCitizenId(citizenid)
	if live then
		live:notify(say(key, values), kind, 8000)
	end
end

---------------------------------------------------------------------------
-- Who and where
---------------------------------------------------------------------------

local function well(player): boolean
	return player:isStillHere()
		and not player.metadata.isDead
		and not player.metadata.cuffed
end

local function works(player): boolean
	return player.job.name == Config.job and player.job.onDuty == true
end

-- The shared number of the vehicle they sit in, and whether they drive it.
local function seat(player): (number?, boolean)
	local who = player.source and record(player.source)
	if not who or type(who.car) ~= "table" then
		return nil, false
	end
	return who.car.object, who.car.driver == true
end

local function where(player, spot): string
	local at = player:position()
	if not at then
		return say("unknown")
	end
	return say("where", {
		distance = math.floor(XEL.distance(at, spot)),
		direction = words.get("directions", XEL.direction(at, spot)),
	})
end

-- The ride a driver is busy with, or a customer's, the unpaid one included.
local function ride_of(role: string, citizenid: string)
	for _, ride in rides do
		if ride[role] == citizenid and (role == "customer" or ride.state ~= "due") then
			return ride
		end
	end
	return nil
end

local function someone_waits(): boolean
	for _, ride in rides do
		if ride.state == "waiting" then
			return true
		end
	end
	return false
end

-- The mark on a driver's map: where the customer waits, or where one of the game's goes.
local function show(citizenid: string)
	local player = XEL.getPlayerByCitizenId(citizenid)
	if not player then
		return
	end
	local ride, fare = ride_of("driver", citizenid), fares[citizenid]
	local spot = false
	if ride and ride.state == "coming" then
		spot = { x = ride.at.x, y = ride.at.y, z = ride.at.z, label = ride.name }
	elseif fare then
		local to = fare.aboard and fare.to or fare.from
		spot = { x = to.x, y = to.y, z = to.z, label = to.label }
	end
	net.emit(player.source, "xel_taxi:spot", spot)
	if spot and blind[player.source] then
		player:notify(say("noMarks"), "warning")
	end
end

---------------------------------------------------------------------------
-- The meter
---------------------------------------------------------------------------

-- Adds the metres the server saw someone go. A jump no vehicle can make adds nothing: neither
-- a teleport nor a game that invents its position earns by it.
local function count(meter, at)
	local t = now()
	if not meter.at then
		meter.at, meter.t = at, t
		return
	end
	local d = XEL.distance(meter.at, at)
	if d < 0.5 then
		return -- standing: the next metre is measured from here
	end
	-- 5 seconds at most: a long stop doesn't save up for a jump.
	if d <= Config.maxSpeed * math.min(t - meter.t, 5) then
		meter.meters += d
	end
	meter.at, meter.t = at, t
end

local function price_of(ride): number
	return math.min(Config.most, math.floor(Config.start + ride.meter.meters / 1000 * Config.perKm))
end

local function price_text(ride): string
	return say("price", { amount = XEL.money(price_of(ride)), km = string.format("%.1f", ride.meter.meters / 1000) })
end

local function company_part(price: number): number
	local def = XEL.shared.jobs[Config.job]
	return if def and def.society then math.floor(price * math.clamp(Config.share, 0, 100) / 100) else 0
end

---------------------------------------------------------------------------
-- Paying
---------------------------------------------------------------------------

local function pay(player, ride, account: string)
	if rides[ride.id] ~= ride or ride.paying then
		return
	end
	ride.paying = true -- before any wait: nothing is paid twice
	local price = price_of(ride)
	local ok, reason = player:transferMoney(ride.driver, account, price, say("payReason"))
	if not ok and reason ~= "timeout" and reason ~= "not_found" then
		ride.paying = nil
		return player:notify(why(reason), "error")
	end
	rides[ride.id] = nil
	if not ok then
		-- No answer, or a driver who doesn't exist any more: not asked for again.
		print(`ride of {ride.name} {ride.customer} with {ride.driverName} {ride.driver}, {price} ({account}): {reason}`)
		return player:notify(say("unsure"), "warning")
	end
	player:notify(say("paid", { amount = XEL.money(price) }), "success")
	-- The company's part comes out of what the driver has just got, on the same account.
	local part = company_part(price)
	if part > 0 then
		local driver, problem = XEL.getCharacter(ride.driver) -- also when they have left
		local given = false
		if driver then
			given, problem = XEL.society.deposit(Config.job, driver, account, part, say("shareReason"))
		end
		if not given then
			print(`owed: {part} to the company {Config.job} by {ride.driverName} {ride.driver}: {problem}`)
			part = 0
		end
	end
	tell(ride.driver, "earned", { name = ride.name, amount = XEL.money(price), part = XEL.money(part) }, "success")
end

-- Waits. What the meter says, and how they pay it.
local function ask(player, ride)
	if ride.asking or ride.paying then
		return
	end
	ride.asking = true
	local price = price_of(ride)
	local items = {}
	for _, account in Config.accounts do
		local have = player:getMoney(account)
		table.insert(items, {
			label = words.get("payWith", account) or account,
			right = XEL.money(have),
			icon = account,
			disabled = have < price,
			value = account,
		})
	end
	local account = player:menu({
		title = say("ride", { name = ride.driverName }),
		subtitle = price_text(ride),
		items = items,
		timeout = Config.answer,
	})
	if account and player.source then
		pay(player, ride, account)
	end
	ride.asking = nil
	if rides[ride.id] == ride then
		local amount = { name = ride.name, amount = XEL.money(price) }
		player:notify(say("unpaid", amount), "warning", 10000)
		if not ride.refused then
			ride.refused = true
			tell(ride.driver, "refuses", amount, "warning")
		end
	end
end

---------------------------------------------------------------------------
-- A ride, once a second
---------------------------------------------------------------------------

-- To everyone driving for the company, each with their own distance.
local function announce(ride)
	for _, p in XEL.getPlayersByJob(Config.job, true) do
		if p.citizenid ~= ride.customer then
			local text = say("newCall", { id = ride.id, name = ride.name, where = where(p, ride.at) })
			p:notify(text, "info", 10000)
			-- The notice fades; the line in the chat can be read again.
			net.emit(p.source, "chat:add", { kind = "system", text = text })
		end
	end
end

-- Gone, with nothing to pay.
local function drop(ride)
	rides[ride.id] = nil
	if ride.driver then
		show(ride.driver)
	end
end

-- The driver doesn't come after all: the call is open again.
local function reopen(ride)
	local driver = ride.driver
	ride.state, ride.driver, ride.driverName, ride.since = "waiting", nil, nil, now()
	show(driver)
	tell(ride.customer, "again", nil, "warning")
	announce(ride)
end

-- Waits for the customer's answer, if there still is a customer.
local function ride_over(ride, customer)
	if ride.meter.meters < Config.free then
		drop(ride)
		tell(ride.customer, "tooShort")
		return tell(ride.driver, "tooShort")
	end
	ride.state = "due"
	local amount = { name = ride.name, amount = XEL.money(price_of(ride)) }
	print(`{ride.name} {ride.customer} owes {ride.driverName} {ride.driver} {price_of(ride)} for a ride`)
	if customer then
		tell(ride.driver, "getsPaid", amount)
		ask(customer, ride)
	else
		ride.refused = true
		tell(ride.driver, "refuses", amount, "warning") -- left in the middle: asked at the next call
	end
end

local function coming(ride, customer, driver)
	if not customer or not well(customer) then
		drop(ride)
		return tell(ride.driver, "customerGone", { name = ride.name }, "warning")
	elseif not driver or not works(driver) or not well(driver) then
		return reopen(ride)
	elseif now() - ride.since > Config.come then
		tell(ride.driver, "tooLate", nil, "warning")
		return reopen(ride)
	end
	local object, at_wheel = seat(driver)
	if not object or not at_wheel or seat(customer) ~= object then
		return
	end
	ride.state, ride.object, ride.told = "riding", object, now()
	ride.meter = { meters = 0 }
	count(ride.meter, driver:position())
	show(ride.driver)
	local values = { start = XEL.money(Config.start), perKm = XEL.money(Config.perKm) }
	tell(ride.customer, "started", values)
	tell(ride.driver, "started", values)
end

local function riding(ride, customer, driver)
	local t = now()
	if not driver then
		drop(ride)
		return tell(ride.customer, "driverGone")
	elseif not customer then
		return ride_over(ride, nil)
	elseif customer.metadata.isDead or driver.metadata.isDead then
		drop(ride)
		tell(ride.customer, "down")
		return tell(ride.driver, "down")
	end
	local object, at_wheel = seat(driver)
	if object ~= ride.object or not at_wheel or seat(customer) ~= object then
		ride.out = ride.out or t
		if t - ride.out >= Config.stay then
			customer:notify(say("rideOver"))
			ride_over(ride, customer)
		end
		return
	end
	ride.out = nil
	count(ride.meter, driver:position())
	if Config.tell > 0 and t - ride.told >= Config.tell then
		ride.told = t
		tell(ride.customer, "meter", { price = price_text(ride) })
		tell(ride.driver, "meter", { price = price_text(ride) })
	end
end

local function look(ride)
	local customer = XEL.getPlayerByCitizenId(ride.customer)
	local driver = ride.driver and XEL.getPlayerByCitizenId(ride.driver)
	if ride.state == "waiting" then
		if not customer or now() - ride.since > Config.wait then
			drop(ride)
			tell(ride.customer, "noDriver", nil, "warning")
		end
	elseif ride.state == "coming" then
		coming(ride, customer, driver)
	elseif ride.state == "riding" then
		riding(ride, customer, driver)
	end
end

---------------------------------------------------------------------------
-- Fares of the game's own
---------------------------------------------------------------------------

local function end_fare(citizenid: string, key: string?, kind: string?)
	fares[citizenid] = nil
	show(citizenid)
	if key then
		tell(citizenid, key, nil, kind or "warning")
	end
end

-- The wage, and the company's part. This money is new: no player pays it.
local function pay_fare(player, price: number)
	local part = company_part(price)
	if part > 0 then
		local ok, problem = XEL.society.add(Config.job, part, say("shareReason"))
		if not ok then
			print(`owed: {part} to the company {Config.job}: {problem}`)
		end
	end
	if price > part then
		local ok, reason = player:addMoney(Config.accounts[1], price - part, say("payReason"))
		if not ok then
			print(`owed: {price - part} to {player.fullname} {player.citizenid} for a fare: {reason}`)
			return player:notify(why(reason), "error")
		end
	end
	player:notify(say("farePaid", { amount = XEL.money(price), part = XEL.money(part) }), "success")
end

-- Standing still on the spot, long enough for someone to get in or out.
local function stopped(fare, at, spot): boolean
	if XEL.distance(at, spot) > rule.reach then
		fare.stood = nil
		return false
	end
	if not fare.stood or XEL.distance(fare.stood.at, at) > 1 then
		fare.stood = { at = at, t = now() }
	end
	return now() - fare.stood.t >= rule.seconds
end

local function look_fare(citizenid: string, fare)
	local player = XEL.getPlayerByCitizenId(citizenid)
	if not player then
		fares[citizenid] = nil
		return
	elseif not works(player) or not well(player) or now() > fare.till then
		return end_fare(citizenid, "fareOver")
	end
	local who = record(player.source)
	if not who or not who.pos or who.zone ~= 0 then
		return
	end
	local object, at_wheel = seat(player)
	if not object or not at_wheel or (fare.aboard and object ~= fare.object) then
		fare.stood = nil
		if fare.aboard then
			fare.out = fare.out or now()
			if now() - fare.out >= Config.stay then
				end_fare(citizenid, "leftCar")
			end
		elseif XEL.distance(who.pos, fare.from) <= rule.reach and XEL.cooldown(player.source, "needCar", 20) then
			player:notify(say("needCar"), "warning")
		end
		return
	end
	fare.out = nil
	if not fare.aboard then
		if stopped(fare, who.pos, fare.from) then
			fare.aboard, fare.object, fare.stood = true, object, nil
			fare.meter = { meters = 0 }
			count(fare.meter, who.pos)
			show(citizenid)
			local values = { label = fare.to.label, where = where(player, fare.to), amount = XEL.money(fare.price) }
			player:notify(say("drive", values), "info", 10000)
		end
		return
	end
	count(fare.meter, who.pos)
	if stopped(fare, who.pos, fare.to) then
		end_fare(citizenid) -- before any wait: paid once
		-- No road is shorter than the straight line, less the two circles they stop in.
		local least = (XEL.distance(fare.from, fare.to) - 2 * rule.reach) * 0.9
		if fare.meter.meters < least then
			return player:notify(say("fastRide"), "warning", 8000)
		end
		pay_fare(player, fare.price)
	end
end

set_interval(1000, function()
	for _, ride in table.clone(rides) do
		XEL.thread(look, ride)
	end
	for citizenid, fare in table.clone(fares) do
		XEL.thread(look_fare, citizenid, fare)
	end
end)

-- Minutes until they may have another one, or nil.
local function enough(citizenid: string): number?
	local t = taken[citizenid]
	if rule.perHour <= 0 or not t or now() >= t.till or t.count < rule.perHour then
		return nil
	end
	return math.ceil((t.till - now()) / 60)
end

local function one_more(citizenid: string)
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

-- Waits. Two places: the first not too far from here, the second far enough from it.
local function two_places(at)
	local all = {}
	for _, p in XEL.getPlaces() or {} do
		if table.find(Config.types, p.type) and not p.data.job and not p.data.gang then
			table.insert(all, { x = p.x, y = p.y, z = p.z, label = p.label })
		end
	end
	for i = #all, 2, -1 do
		local j = math.random(1, i)
		all[i], all[j] = all[j], all[i]
	end
	for _, from in all do
		if XEL.distance(from, at) <= rule.near then
			for _, to in all do
				if XEL.distance(from, to) >= rule.away then
					return from, to
				end
			end
		end
	end
	return nil
end

-- A driver who can take something new; else they are told.
local function free_driver(player): boolean
	local no = nil
	if player.job.name ~= Config.job then
		no = "notDriver"
	elseif not player.job.onDuty then
		no = "offDuty"
	elseif not well(player) then
		no = "unable"
	elseif fares[player.citizenid] or ride_of("driver", player.citizenid) then
		no = "slowDown"
	end
	if no then
		player:notify(say(no), "error")
	end
	return no == nil
end

local function find_fare(player)
	local id = player.citizenid
	local minutes = enough(id)
	if minutes then
		return player:notify(say("enough", { minutes = minutes }), "warning")
	end
	local at = player:position()
	if not at then
		return
	end
	local from, to = two_places(at)
	if not free_driver(player) then
		return
	elseif someone_waits() then
		return player:notify(say("lookBusy"), "warning")
	elseif not from then
		print("no fare: no two places of Config.types are near enough and far enough apart (near and away in config.luau)")
		return player:notify(say("noFares"), "warning")
	end
	one_more(id)
	local price = math.min(rule.most, math.floor(rule.start + XEL.distance(from, to) / 1000 * rule.perKm))
	fares[id] = { from = from, to = to, aboard = false, till = now() + rule.minutes * 60, price = price }
	show(id)
	player:notify(say("fetch", { label = from.label, where = where(player, from) }), "info", 10000)
end

---------------------------------------------------------------------------
-- /taxi
---------------------------------------------------------------------------

-- Calls one; on a ride already, what there is to do about it.
local function call_taxi(player)
	local ride = ride_of("customer", player.citizenid)
	if ride then
		if ride.state == "due" then
			return ask(player, ride)
		elseif ride.state == "riding" then
			return player:notify(say("meter", { price = price_text(ride) }))
		elseif not player:confirm(say("cancelSure")) then
			return
		elseif rides[ride.id] ~= ride or ride.state == "riding" or ride.state == "due" then
			return -- they got in meanwhile
		end
		drop(ride)
		tell(ride.driver, "customerGone", { name = ride.name }, "warning")
		return player:notify(say("cancelled"))
	end
	local who = record(player.source)
	if not well(player) or not who or not who.pos or who.zone ~= 0 then
		return player:notify(say("unable"), "error")
	elseif works(player) then
		return player:notify(say("youDrive"), "warning")
	elseif #XEL.getPlayersByJob(Config.job, true) == 0 then
		return player:notify(say("nobody"), "warning")
	elseif not XEL.cooldown(player.source, "taxi", Config.pause) then
		return player:notify(say("slowDown"), "warning")
	end
	last_id += 1
	ride = {
		id = last_id,
		state = "waiting",
		customer = player.citizenid,
		name = player.fullname,
		at = { x = who.pos.x, y = who.pos.y, z = who.pos.z },
		since = now(),
	}
	rides[ride.id] = ride
	player:notify(say("called"), "success", 8000)
	announce(ride)
end

XEL.registerCommand("taxi", { help = function() return say("helpTaxi") end, playersOnly = true }, function(ctx)
	call_taxi(ctx.player)
end)

---------------------------------------------------------------------------
-- /fares
---------------------------------------------------------------------------

local function accept(player, ride)
	if not free_driver(player) then
		return
	elseif rides[ride.id] ~= ride or ride.state ~= "waiting" or ride.customer == player.citizenid then
		return player:notify(say("taken"), "warning")
	end
	ride.state, ride.driver, ride.driverName, ride.since = "coming", player.citizenid, player.fullname, now()
	show(player.citizenid)
	player:notify(say("goThere", { name = ride.name, where = where(player, ride.at) }), "success", 10000)
	local away = math.floor(XEL.distance(player:position() or ride.at, ride.at))
	tell(ride.customer, "onTheWay", { name = ride.driverName, distance = away }, "success")
end

-- What they are on, and giving it up.
local function current(player, ride, fare)
	local title, line
	if ride then
		title = say("current", { name = ride.name })
		line = if ride.state == "coming"
			then say("toThere", { where = where(player, ride.at) })
			else say("meter", { price = price_text(ride) })
	else
		local to = fare.aboard and fare.to or fare.from
		title, line = say("current", { name = say("passenger") }), `{to.label}, {where(player, to)}`
	end
	local on_board = ride ~= nil and ride.state == "riding" -- they stop and get out instead
	local choice = player:menu({
		title = title,
		subtitle = line,
		items = { { label = say("giveUp"), icon = "cross", value = true, disabled = on_board } },
	})
	local id = player.citizenid
	if not choice then
		return
	elseif fare and fares[id] == fare then
		end_fare(id, "gaveUp", "info")
	elseif ride and rides[ride.id] == ride and ride.state == "coming" and ride.driver == id then
		player:notify(say("gaveUp"))
		reopen(ride)
	end
end

local function work(player)
	local ride, fare = ride_of("driver", player.citizenid), fares[player.citizenid]
	if ride or fare then
		return current(player, ride, fare)
	elseif not free_driver(player) then
		return
	end
	local items = {}
	for _, r in rides do
		if r.state == "waiting" and r.customer ~= player.citizenid then
			table.insert(items, { label = `#{r.id} {r.name}`, description = where(player, r.at), short = `{r.name}, {where(player, r.at)}`, icon = "person", value = r })
		end
	end
	table.sort(items, function(a, b)
		return a.value.id < b.value.id
	end)
	local n = #items
	if rule.enabled then
		local help = say(n > 0 and "lookBusy" or "lookHelp")
		table.insert(items, { label = say("look"), description = help, icon = "car", disabled = n > 0, value = "look" })
	elseif n == 0 then
		return player:notify(say("noCalls"))
	end
	local choice = player:menu({ title = say("calls"), subtitle = n == 0 and say("noCalls") or tostring(n), items = items, game = true })
	if choice == "look" then
		if free_driver(player) then
			find_fare(player)
		end
	elseif choice then
		accept(player, choice)
	end
end

XEL.registerCommand("fares", { help = function() return say("helpFares") end, playersOnly = true }, function(ctx)
	work(ctx.player)
end)

-- In the job menu: the same as /fares. The meter and the payment need no one to do anything.
XEL.registerAction("fares", {
	label = function() return say("menuFares") end,
	description = function() return say("helpFares") end,
	icon = "car",
	jobs = { Config.job },
	order = 10,
}, work)

---------------------------------------------------------------------------
-- The marks
---------------------------------------------------------------------------

-- Their game has the script now, and may have missed the mark.
net.on("xel_taxi:hello", function(source, able_to_show)
	blind[source] = able_to_show == false or nil
	local player = XEL.getPlayer(source)
	if player and XEL.cooldown(source, "hello", 1) then
		show(player.citizenid)
	end
end)

on("player_left", function(p)
	blind[p.id] = nil
end)

---------------------------------------------------------------------------
-- The app in the game's phone (xel_phone): what /taxi does
---------------------------------------------------------------------------

local function phone_home(player)
	local ride = ride_of("customer", player.citizenid)
	local state, act = "phoneNone", "phoneCall"
	if ride then
		state = ({ waiting = "phoneWaiting", coming = "phoneComing", riding = "phoneRiding", due = "phoneDue" })[ride.state]
		act = if ride.state == "due" then "phonePay" elseif ride.state == "riding" then "phonePrice" else "phoneCancel"
	end
	local line = say(state, { name = ride and ride.driverName or "" })
	return {
		name = say("phoneApp"),
		head = say("phoneApp"),
		under = line,
		first = { text = say(act), go = "taxi" },
		list = say("phoneRide"),
		rows = { line, { text = say(act), go = "taxi" } },
	}
end

XEL.registerCallback("phone", function(player, go)
	if go == "taxi" and XEL.cooldown(player.source, "phone", 0.5) then
		XEL.thread(call_taxi, player) -- it may ask them something: the phone isn't kept waiting
		XEL.wait(200)
	end
	return if player.source then phone_home(player) else nil
end)
