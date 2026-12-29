-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Repairs: a kit for the road, and a workshop where mechanics earn their living.
--
-- The repair itself is done by the driver's game, which says how it went. Everything
-- around it is decided here: who pays, who is paid, what is used up. What costs something
-- is taken right before the repair and given back if it didn't happen.

local record = player -- the platform's player(id): below, `player` is a character
local words = XEL.texts(Config.text, Config.locale)
local say = words.say

-- The core's short reason, in words.
local function why(reason): string
	return words.get("reasons", tostring(reason)) or words.get("reasons", "other")
end

-- Given back or paid out: what can't be is a line in the console, for the owner to settle.
local function give_money(player, account: string, amount: number, reason: string): boolean
	if amount <= 0 then
		return true
	end
	local ok, problem = player:addMoney(account, amount, reason)
	if not ok then
		print(`owed: {amount} ({account}) to {player.fullname} {player.citizenid}, {reason}: {problem}`)
	end
	return ok == true
end

---------------------------------------------------------------------------
-- The driver and their game
---------------------------------------------------------------------------

local BESIDE = 7 -- metres from the middle of a vehicle

local function able(player): boolean
	return player:isStillHere()
		and not player.metadata.isDead
		and not player.metadata.cuffed
end

-- Where they sit: the shared number of the car they drive, 0 when their game shares none (a
-- car of the street: only their game knows then), or nil for a passenger. And the spot.
local function seat(player): (number?, any)
	local p = player.source and record(player.source)
	if not p then
		return nil
	end
	if type(p.car) ~= "table" then
		return 0, p.pos
	end
	return p.car.driver == true and p.car.object or nil, p.pos
end

-- Which windows a model never showed whole: model -> bits, as `parts` of the platform's car.health has them. The game
-- has no word for a window that isn't there: a convertible says that it is broken, brand new. So a window counts as broken
-- only once it was seen whole on a vehicle of that model, by anyone, and that is remembered.
local WINDOWS, DOORS = 0xFF, 0xFF00
local absent = {}
do
	local kept = store.get("absent")
	for model, bits in type(kept) == "table" and kept or {} do
		absent[model] = XEL.int(bits, 0, WINDOWS)
	end
end

-- What is really broken of `parts`, for a vehicle of that model. Learns from it on the way.
local function broken(object: any, parts: any): number?
	local n = XEL.int(parts, 0, 0xFFFF)
	local model = type(object) == "number" and object > 0 and type(car_model) == "function" and car_model(object)
	if not n or not model then
		return n
	end
	local before = absent[model]
	local now_ = bit32.band(before or WINDOWS, n)
	if now_ ~= before then
		absent[model] = now_
		store.set("absent", absent)
	end
	return bit32.bor(bit32.band(n, DOORS), bit32.band(n, WINDOWS, bit32.bnot(now_)))
end

net.on("xel_repair:glass", function(source, parts)
	local p = record(source)
	if p and type(p.car) == "table" and p.car.driver == true then
		broken(p.car.object, parts)
	end
end)

local WORDS = { ok = true, old = true, noCar = true, whole = true, moving = true, cant = true, occupied = true, walkedAway = true }

-- Waits, 6 seconds at most. "ok", or why not: a key of Config.text.
local function their_game(player, action: string): string
	local said, body, parts = player:ask("repair", 6, action)
	if type(said) ~= "string" or not WORDS[said] then
		return "cant" -- also when no answer came
	end
	local p = player.source and record(player.source)
	if action == "look" and said == "ok" and type(body) == "number" and body >= 0.999 and p and type(p.car) == "table" and broken(p.car.object, parts) == 0 then
		return "whole"
	end
	return said
end

-- The nearest vehicle to where they stand on foot, and whether somebody sits in it. Nil: none.
local function vehicle_beside(player): (number?, boolean?)
	local p = player.source and record(player.source)
	if not p or not p.pos or type(p.car) == "table" or type(objects) ~= "function" then
		return nil
	end
	local best, least = nil, BESIDE
	for _, o in objects() do
		if o.kind == "vehicle" and o.zone == p.zone and type(o.pos) == "table" then
			local d = XEL.distance(o.pos, p.pos)
			if d <= least then
				best, least = o, d
			end
		end
	end
	if not best then
		return nil
	end
	return best.id, next(best.occupants or {}) ~= nil
end

-- Whether that one still stands empty beside them.
local function stands_beside(player, object: number): boolean
	local id, taken = vehicle_beside(player)
	return id == object and not taken
end

-- For other scripts (xel_mechanic): repairs the vehicle this player drives. Gives a number at once, then the
-- event "xel_repair:answer" says how it went: the number, and "ok" or a key of Config.text. Nobody pays here.
if type(provide) == "function" then
	local calls = 0
	provide("repair", function(source)
		local player = XEL.getPlayer(source)
		if not player then
			return nil
		end
		calls += 1
		local id = calls
		XEL.thread(function()
			emit("xel_repair:answer", id, their_game(player, "repair"))
		end)
		return id
	end)
	-- What is really broken: windows that a model doesn't have are left out of `parts`.
	provide("broken", function(object, parts)
		return broken(object, parts)
	end)
end

-- One repair at a time for each driver.
local function once(player, fn)
	if not XEL.once(player.citizenid, fn) then
		player:notify(say("slowDown"), "warning")
	end
end

-- Waits. What they sit in and where, if there is something to repair; else they are told. `outside`: or the empty vehicle
-- they stand beside.
local function broken_car(player, outside: boolean?)
	if not able(player) then
		player:notify(say("unable"), "error")
		return nil
	end
	local object, at = seat(player)
	if not object then
		player:notify(say("notDriver"), "warning")
		return nil
	end
	local said = their_game(player, "look")
	if said == "noCar" and object == 0 and outside then
		local beside, taken = vehicle_beside(player)
		if beside and taken then
			said = "occupied"
		elseif beside then
			local body, parts
			said, body, parts = player:ask("lookBeside", 6, beside)
			if type(said) ~= "string" or not WORDS[said] then
				said = "cant"
			elseif said ~= "ok" then
				-- told below
			elseif not stands_beside(player, beside) then
				said = "noCar"
			elseif type(body) == "number" and body >= 0.999 and broken(beside, parts) == 0 then
				said = "whole"
			else
				return { object = beside, at = at, beside = true }
			end
		end
	end
	if said ~= "ok" then
		player:notify(say(said), "warning")
		return nil
	end
	return { object = object, at = at }
end

-- Nil while they are still in that car, on that spot; else what to say.
local function moved(player, car): string?
	local object, at = seat(player)
	if not able(player) then
		return "unable"
	elseif car.beside then
		if XEL.distance(at, car.at) > 2 then
			return "walkedAway"
		end
		return if stands_beside(player, car.object) then nil else "changed"
	elseif object ~= car.object then
		return "changed"
	elseif XEL.distance(at, car.at) > 2 then
		return "moving"
	end
	return nil
end

---------------------------------------------------------------------------
-- The kit
---------------------------------------------------------------------------

XEL.registerUsableItem("repairkit", function(player)
	once(player, function()
		local car = broken_car(player, true)
		if not car then
			return
		end
		local gesture = car.beside and Config.kit.anim
		if gesture then
			net.emit(player.source, "xel_repair:work", gesture.dict, gesture.clip)
		end
		local done = player:progress({
			label = say("repairing"),
			ms = Config.kit.ms,
			stop = car.beside and function()
				return moved(player, car) ~= nil
			end or nil,
		})
		if gesture and player.source then
			net.emit(player.source, "xel_repair:work")
		end
		if not done then
			return player:notify(say("stopped"), "warning")
		end
		local no = moved(player, car)
		if no then
			return player:notify(say(no), "warning")
		end
		-- First the kit, so that nobody repairs with one they gave away meanwhile.
		local ok, reason = player:removeItem("repairkit", 1)
		if not ok then
			return player:notify(why(reason), "error")
		end
		local said
		if car.beside then
			said = player:ask("beside", 8, car.object)
			said = if type(said) == "string" and WORDS[said] then said else "cant"
		else
			said = their_game(player, "repair")
		end
		if said == "ok" then
			return player:notify(say("repaired"), "success")
		end
		local back, problem = XEL.call("item.giveBack", player.citizenid, "repairkit", 1)
		if back then
			player:notify(say(said) .. " " .. say("kitKept"), "warning")
		else
			print(`owed: a repairkit to {player.fullname} {player.citizenid}: {problem}`)
		end
	end)
end)

---------------------------------------------------------------------------
-- The workshop
---------------------------------------------------------------------------

local shop = Config.shop

-- Still at the workshop, in the same car, standing still; else they are told.
local function ready(player, place, car): boolean
	local no = moved(player, car)
	if not no and not player:isStillAt(place, Config.reach) then
		no = "walkedAway"
	end
	if no then
		player:notify(say(no), "warning")
	end
	return no == nil
end

-- Someone who may do this work here: their job, and on duty.
local function mechanic(player, place): boolean
	local job = player.job
	return job.type == shop.type and job.onDuty == true and (place.data.company == nil or place.data.company == job.name)
end

-- The same, and there, with their hands free.
local function at_work(player, place): boolean
	if not able(player) or not mechanic(player, place) or not player:isNear(place, shop.distance) then
		return false
	end
	return record(player.source).zone == 0 -- places are in the common world
end

-- The money, from the driver. False: they were told why not.
local function pay(player, account: string, price: number): boolean
	local ok, reason = player:removeMoney(account, price, say("reason"))
	if not ok then
		if reason == "timeout" then
			print(`no answer: {price} ({account}) of {player.fullname} {player.citizenid} for a repair may have been taken`)
		end
		player:notify(why(reason), "error")
	end
	return ok == true
end

-- Waits. Pays, repairs, and gives the money back if that failed.
local function paid_repair(player, account: string, price: number): boolean
	if not pay(player, account, price) then
		return false
	end
	local said = their_game(player, "repair")
	if said == "ok" then
		player:notify(`{say("repaired")} {say("paid", { price = XEL.money(price) })}`, "success")
		return true
	end
	if give_money(player, account, price, say("refundReason")) then
		player:notify(`{say(said)} {say("refunded")}`, "warning")
	end
	return false
end

-- Waits. How they want to pay, or nil.
local function quote(player, title: string, subtitle: string, price: number): string?
	local ways = {}
	for _, account in Config.accounts do
		local have = player:getMoney(account)
		table.insert(ways, { label = say(account), right = XEL.money(have), disabled = have < price, value = account, short = `{say(account)} ({XEL.money(price)})` })
	end
	return (player:menu({ title = title, subtitle = subtitle, items = ways, timeout = shop.wait, game = true }))
end

local offering = {} -- citizen id -> true: a mechanic with a repair in front of them

-- Waits. Asks all of them at once; the first to name a price has it: the mechanic and
-- the price, or nil.
local function offers(player, place, mechanics)
	return XEL.await(function(resolve)
		local left, won = #mechanics, false
		for _, m in mechanics do
			local who = m.citizenid
			offering[who] = true
			XEL.thread(function()
				local ok, form = pcall(m.input, m, {
					title = say("offerTitle"),
					text = say("offer", { name = player.fullname, min = XEL.money(shop.min), max = XEL.money(shop.max) }),
					fields = { { name = "price", label = say("price"), type = "number", min = shop.min, max = shop.max, default = shop.usual, required = true } },
					timeout = shop.wait,
				})
				offering[who] = nil
				left -= 1
				if ok and form then
					if won or not player.source then
						m:notify(say("taken"), "warning")
					elseif not at_work(m, place) then
						m:notify(say("walkedAway"), "warning")
					else
						won = true
						offering[who] = true -- until the work is done
						resolve(m, form.price)
					end
				end
				if left == 0 and not won then
					resolve(nil)
				end
			end)
		end
	end)
end

-- The company's part and the mechanic's. The job is the one they had when they took it.
local function share_out(m, job: string, price: number)
	local def = XEL.shared.jobs[job]
	local company = if def and def.society then math.floor(price * math.clamp(shop.share, 0, 100) / 100) else 0
	if company > 0 then
		local ok, problem = XEL.society.add(job, company, say("companyReason", { name = m.fullname }))
		if not ok then
			print(`owed: {company} to the company {job}, repair by {m.fullname}: {problem}`)
		end
	end
	local wage = price - company
	if wage > 0 and give_money(m, shop.account, wage, say("reason")) then
		m:notify(say("earned", { amount = XEL.money(wage) }), "success")
	end
end

local function by_mechanic(player, place, car, m, price: number)
	local job = m.job.name
	local account = quote(player, say("quoteTitle", { name = m.fullname, price = XEL.money(price) }), say("quoteHelp"), price)
	if not account or not ready(player, place, car) then
		return m:notify(say("refused", { name = player.fullname }), "warning")
	end
	if not at_work(m, place) then
		m:notify(say("walkedAway"), "warning")
		return player:notify(say("mechanicGone"), "warning")
	end
	m:notify(say("agreed", { name = player.fullname }), "info")
	-- Nobody has paid yet: whoever leaves now loses nothing.
	if not m:progress({ label = say("repairing"), ms = shop.ms }) or not at_work(m, place) then
		m:notify(say("stopped"), "warning")
		return player:notify(say("mechanicGone"), "warning")
	end
	if not ready(player, place, car) or not paid_repair(player, account, price) then
		return m:notify(say("notRepaired"), "warning")
	end
	share_out(m, job, price)
end

local function by_itself(player, place, car)
	local rule = Config.auto
	local account = quote(player, say("autoTitle", { price = XEL.money(rule.price) }), say("autoHelp"), rule.price)
	if not account or not ready(player, place, car) then
		return
	end
	if not player:progress({ label = say("repairing"), ms = rule.ms }) then
		return player:notify(say("stopped"), "warning")
	end
	if ready(player, place, car) then
		paid_repair(player, account, rule.price)
	end
end

local function visit(player, place)
	local car = broken_car(player)
	if not car or not ready(player, place, car) then
		return
	end
	local here, away, taken = {}, {}, false
	for _, p in XEL.getPlayers() do
		if p ~= player and mechanic(p, place) then
			if not at_work(p, place) then
				table.insert(away, p)
			elseif offering[p.citizenid] then
				taken = true
			else
				table.insert(here, p)
			end
		end
	end
	local on_duty = #here > 0 or #away > 0 or taken
	if on_duty then
		if not XEL.cooldown(player.source, "mechanics", shop.pause) then
			return player:notify(say("slowDown"), "warning")
		end
		if #here > 0 then
			player:notify(say("asked"), "info")
			local m, price = offers(player, place, here)
			if m then
				local ok, problem = pcall(by_mechanic, player, place, car, m, price)
				offering[m.citizenid] = nil
				if not ok then
					error(problem, 0)
				end
				return
			end
			player:notify(say("nobody"), "warning")
		elseif taken then
			player:notify(say("busy"), "warning")
		else
			for _, m in away do
				m:notify(say("waiting", { name = player.fullname, place = place.label }), "info", 10000)
			end
			player:notify(say("away"), "info")
		end
	end
	if Config.auto.enabled and (not on_duty or Config.auto.always) and ready(player, place, car) then
		by_itself(player, place, car)
	elseif not on_duty then
		player:notify(say("nobody"), "warning")
	end
end

XEL.registerPlaceType("repair_shop", {
	label = function() return say("place") end,
	prompt = function() return say("prompt") end,
	icon = "blip_store_mod_vehicle",
	radius = 8,
	group = "repair",
	need = true,
	fields = { company = "the job whose mechanics work here (else all of them)" },
}, function(player, place)
	-- A mechanic at work there has a job sheet to open, if xel_mechanic runs.
	if type(call) == "function" and mechanic(player, place) and call("xel_mechanic", "atWork", player.source, place) == true then
		return
	end
	once(player, function()
		visit(player, place)
	end)
end)
