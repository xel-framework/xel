-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Putting someone into a vehicle and taking them out, for the police and the ambulance.
-- Only a player's own game can seat them: the platform has it do so where a server can ask for that (`seat_put`,
-- `seat_leave`), else this resource's script there does. Either way the server then looks where they are. What
-- their game says about it is only used to stop waiting sooner.

local say = Jobs.say
local record = player -- the platform's player(id): elsewhere `player` is a character
local rule = Config.seat

---------------------------------------------------------------------------
-- Where vehicles are. The server knows where people sit; from build 196 it also knows where
-- each shared vehicle is (`object`, `objects`), also one nobody has sat in since a restart.
---------------------------------------------------------------------------

local find_object = type(object) == "function" and object or nil
local list_objects = type(objects) == "function" and objects or nil

-- shared object number -> {pos, zone, moving, rider, placed}: `rider` where someone in it was a
-- second ago, `placed` where its game said it was; each compared with itself for `moving`.
local cars = {}
local held = {} -- citizen id -> {object, officer}: cuffed, and put in there by us
local last_car = {} -- player number -> the shared vehicle they sat in last

local function gone(object): boolean
	return type(car_model) == "function" and car_model(object) == nil
end

local function car_of(player)
	local who = player.source and record(player.source)
	return who and type(who.car) == "table" and who.car.object or nil
end

set_interval(1000, function()
	local seen, here = {}, {}
	for _, p in players() do
		here[p.id] = true
		local object = type(p.car) == "table" and p.car.object
		if object then
			last_car[p.id] = object
		end
		if object and p.pos and not seen[object] then
			seen[object] = true
			local car = cars[object] or { pos = p.pos, zone = p.zone }
			car.moving = car.rider ~= nil and XEL.distance(car.rider, p.pos) > 2
			car.pos, car.zone, car.rider = p.pos, p.zone, p.pos
			cars[object] = car
		end
	end
	for id in table.clone(last_car) do
		if not here[id] then
			last_car[id] = nil
		end
	end
	for object, car in table.clone(cars) do
		-- Where its game says it is, when the server can tell (build 196): also with nobody in it.
		local o = find_object and find_object(object)
		local placed = o and type(o.pos) == "table" and o.pos or nil
		if placed then
			local shifted = car.placed ~= nil and XEL.distance(car.placed, placed) > 2
			if seen[object] then
				car.moving = car.moving or shifted
			else
				car.moving, car.pos, car.zone = shifted, placed, o.zone
			end
		elseif not seen[object] then
			car.moving = false
		end
		car.placed = placed
		if not seen[object] then
			car.rider = nil
		end
		if gone(object) then
			cars[object] = nil
		end
	end
	for citizenid, h in table.clone(held) do
		local prisoner = XEL.getPlayerByCitizenId(citizenid)
		if not prisoner or not prisoner.metadata.cuffed then
			held[citizenid] = nil
		elseif car_of(prisoner) ~= h.object then
			held[citizenid] = nil
			h.officer:notify(say("gotAway", { name = prisoner.fullname }), "warning", 8000)
		end
	end
end)

-- The vehicle an officer means: the one they sit in; else, within reach, the one they last sat
-- in, or the nearest. Nil and the key of why not.
local function vehicle_near(officer): (number?, string?)
	local who = record(officer.source)
	local own = car_of(officer)
	if own then
		return own, nil
	elseif not who or not who.pos then
		return nil, "noVehicle"
	end
	-- A player's or a script's vehicle that the server only knows from its game: learnt here.
	-- Never the game's own parked cars, nor a moving one in the traffic.
	if list_objects then
		for _, o in list_objects() do
			if o.kind == "vehicle" and not o.ambient and not cars[o.id] and o.zone == who.zone and type(o.pos) == "table"
				and XEL.distance(o.pos, who.pos) <= rule.reach
			then
				cars[o.id] = { pos = o.pos, zone = o.zone, moving = false, placed = o.pos }
			end
		end
	end
	local mine = last_car[officer.source]
	local best, least = nil, rule.reach
	for object, car in cars do
		local d = car.zone == who.zone and XEL.distance(car.pos, who.pos) or math.huge
		if d <= rule.reach and not gone(object) then
			if object == mine then
				return object, nil -- theirs, even when another stands nearer
			elseif d <= least then
				best, least = object, d
			end
		end
	end
	return best, best == nil and (list_objects and "noVehicle" or "noVehicleKnown") or nil
end

-- Whom the job menu's line means: on foot, and for the police in handcuffs or down.
local function fits_in(officer, p): boolean
	if car_of(p) then
		return false
	end
	return officer.job.type == "medical" or (p.metadata.cuffed and true or false) or p.metadata.isDead == true
end
---------------------------------------------------------------------------
-- Asking a game
---------------------------------------------------------------------------

local answers = {} -- ticket -> {source, why}
local tickets = 0

net.on("xel_jobs:seat", function(source, ticket, why)
	local a = type(ticket) == "number" and answers[ticket]
	if a and a.source == source and type(why) == "string" then
		a.why = why:sub(1, 80)
	end
end)

-- Where their game seated them, of how many passenger seats, in the console: a seat that puts them in a wrong place
-- can then be told by its number.
net.on("xel_jobs:seated", function(source, ticket, at, most)
	local a = type(ticket) == "number" and answers[ticket]
	if a and a.source == source then
		print(`putin: #{source} in seat {tonumber(at) or "?"} of {tonumber(most) or "?"} passenger seats`)
	end
end)

-- Waits until `there()` or no hope. True, or false and why.
local function ask_game(target, event: string, there, ...): (boolean, string?)
	tickets += 1
	local ticket, a = tickets, { source = target.source, why = nil }
	answers[ticket] = a
	net.emit(target.source, event, ticket, rule.seconds, ...)
	local till, good = now() + rule.seconds + 1, false
	while not good and not a.why and now() < till and Jobs.here(target) do
		XEL.wait(250)
		good = there()
	end
	answers[ticket] = nil
	return good or there(), a.why
end

---------------------------------------------------------------------------
-- The platform doing it, from the server. This resource's script in their game isn't asked for a seat then, nor to leave
-- one: while a script there asks for a seat, the platform refuses the server's.
---------------------------------------------------------------------------

local by_server = type(seat_put) == "function" and type(seat_leave) == "function"

net.on("xel_jobs:seats", function(source, ticket, seats, most)
	local a = type(ticket) == "number" and answers[ticket]
	if a and a.source == source and type(seats) == "table" then
		a.seats, a.most = seats, tonumber(most)
	end
end)

-- Player number -> the seat they say they have in that vehicle.
local function seated_in(object: number): { [number]: number }
	local list = {}
	local o = find_object and find_object(object)
	for _, who in o and type(o.occupants) == "table" and o.occupants or {} do
		list[who.player] = who.seat
	end
	return list
end

-- The seats to try, in order, and how many passenger seats the vehicle has. A server can't tell how many: the back seat of a
-- two-seater is on its roof. So the officer's game is asked, which has the vehicle beside it, not the one of
-- whoever is put in. Without an answer: those of Config.seatOrder where no player is known to sit.
local function seats_of(officer, object): ({ number }, number?)
	tickets += 1
	local ticket, a = tickets, { source = officer.source, seats = nil, most = nil }
	answers[ticket] = a
	net.emit(officer.source, "xel_jobs:seats", ticket, object, Config.seatOrder)
	local till = now() + 2
	while not a.seats and now() < till and Jobs.here(officer) do
		XEL.wait(50)
	end
	answers[ticket] = nil
	local order = {}
	if a.seats then
		for i = 1, math.min(#a.seats, #Config.seatOrder) do
			local n = a.seats[i]
			if table.find(Config.seatOrder, n) and not table.find(order, n) then
				table.insert(order, n)
			end
		end
		return order, a.most
	end
	local taken = {}
	for _, seat in seated_in(object) do
		taken[seat] = true
	end
	for _, n in Config.seatOrder do
		if not taken[n] then
			table.insert(order, n)
		end
	end
	return order, nil
end

-- True, or false and why. The platform says nothing of a seat it couldn't use, only that it asked: a little time each,
-- then the first free passenger seat, whichever it is, with what is left.
local function put_by_server(officer, target, object, there): (boolean, string?)
	local order, most = seats_of(officer, object)
	if #order == 0 then
		return false, "full"
	end
	local till = now() + rule.seconds
	local each = math.clamp(rule.seconds / (#order + 1), 2, 3)
	local good, why = there(), nil
	for i = 1, #order + 1 do
		if good or now() >= till or not Jobs.here(target) then
			break
		end
		local n = order[i] -- nil after the last: any
		local called, ok, reason = pcall(seat_put, target.source, object, n)
		why = if not called then tostring(ok) else reason
		local next_at = if n then math.min(till, now() + each) else till
		while not good and why == nil and now() < next_at and Jobs.here(target) do
			XEL.wait(100)
			good = there()
		end
	end
	if target.source then
		pcall(seat_put, target.source, nil) -- or it would put them in for 20 seconds more, taken out again or not
	end
	good = good or there()
	if good then
		print(`putin: #{target.source} in seat {seated_in(object)[target.source] or "?"} of {most or "?"} passenger seats`)
	end
	return good, why
end

local function take_by_server(officer, target, there): (boolean, string?)
	local till, ask_at, why = now() + rule.seconds, 0, nil
	while not there() and now() < till and Jobs.here(target) do
		if now() >= ask_at then
			-- Refused while they fall or are being moved, and only their game knows: asked again once they would be out.
			ask_at = now() + 4
			local called, ok, reason = pcall(seat_leave, target.source)
			why = if not called then tostring(ok) else reason
		end
		XEL.wait(200)
	end
	if not there() then
		return false, why
	end
	-- Their game sets them down a step from the officer, within reach to take the handcuffs off.
	net.emit(target.source, "xel_jobs:beside", officer.source)
	return true, nil
end

---------------------------------------------------------------------------
-- What both have in common
---------------------------------------------------------------------------

local function refuse(officer, key: string, target): boolean
	officer:notify(say(key, { name = target.fullname }), "warning")
	return false
end

-- allowed: asked before each wait and after it. Their consent is asked once, of someone
-- who is neither in handcuffs nor down; the police don't ask, they need handcuffs.
local function act(officer, target, texts, allowed, done)
	local medical = officer.job.type == "medical"
	local willing = false
	local function may(): boolean
		if target == officer then
			officer:notify(say("notYourself"), "error")
			return false
		end
		-- Those in a vehicle are further away than someone to handcuff: `allowed` looks.
		if not Jobs.can(officer, medical and "medical" or "law", rule.grade) or not Jobs.here(target) then
			return false
		end
		if not allowed() then
			return false
		end
		local helpless = target.metadata.cuffed or target.metadata.isDead
		return helpless or medical or refuse(officer, "cuffsFirst", target)
	end
	if not may() then
		return
	end
	local name = target.fullname
	local alone = Jobs.once("seat:" .. target.citizenid, function()
		if not (target.metadata.cuffed or target.metadata.isDead) then
			if not XEL.cooldown(officer.source, "seat", 5) then
				return officer:notify(say("slowDown"), "warning")
			end
			officer:notify(say("seatAsked", { name = name }))
			willing = target:confirm(say(texts.ask), say("seatAskText", { name = officer.fullname }))
			if not willing then
				return officer:notify(say("seatRefused", { name = name }), "warning")
			elseif not may() then
				return
			end
		end
		Jobs.gesture(officer, "seat")
		if not officer:progress({ label = say(texts.doing, { name = name }), ms = rule.ms }) then
			return officer:notify(say("stopped"), "warning")
		end
		if not may() then
			return
		elseif not (willing or target.metadata.cuffed or target.metadata.isDead) then
			return refuse(officer, "seatRefused", target) -- free again meanwhile: nobody asked them
		end
		local ok, why = done()
		if ok then
			officer:notify(say(texts.done, { name = name }), "success")
			target:notify(say(texts.told, { name = officer.fullname }))
		elseif Jobs.here(target) then
			local known = { full = "seatFull", missing = "seatMissing" }
			if why and not known[why] then
				print(`{texts.doing}: {why}`)
			end
			officer:notify(say(known[why] or texts.failed, { name = name }), "error")
		else
			officer:notify(Jobs.why("offline"), "error")
		end
	end)
	if not alone then
		officer:notify(say("somebodyElse"), "warning")
	end
end

---------------------------------------------------------------------------
-- The commands
---------------------------------------------------------------------------

function Jobs.putIn(officer, target)
	local object
	act(officer, target, { ask = "putInAsk", doing = "puttingIn", done = "putIn", told = "youPutIn", failed = "seatFailed" }, function()
		if car_of(target) then
			return refuse(officer, "inVehicle", target)
		end
		-- The same one to the end, also when another has stopped nearer meanwhile.
		local near, none = vehicle_near(officer)
		object = object or near
		local car = object and cars[object]
		local at = officer:position()
		if not car or gone(object) or (car_of(officer) ~= object and XEL.distance(at, car.pos) > rule.reach) then
			return refuse(officer, none or "noVehicle", target)
		elseif car.moving then
			return refuse(officer, "vehicleMoves", target)
		elseif not table.find(XEL.nearbyPlayers(officer.source, rule.reach), target) then
			return refuse(officer, "targetFar", target)
		elseif XEL.distance(target:position(), car.pos) > rule.reach then
			return refuse(officer, "vehicleFar", target)
		end
		return true
	end, function()
		Jobs.releaseEscort(target) -- led to the door: let go, or the lead would pull them out again
		local function there(): boolean
			return car_of(target) == object
		end
		local ok, why
		if by_server then
			ok, why = put_by_server(officer, target, object, there)
		else
			ok, why = ask_game(target, "xel_jobs:putIn", there, object, Config.seatOrder)
		end
		if ok and target.metadata.cuffed then
			held[target.citizenid] = { object = object, officer = officer }
		end
		return ok, why
	end)
end

-- The job menu's line: the nearest one it can be done to, not whoever stands nearest (a
-- colleague, someone already inside).
local function on_duty(officer): boolean
	return Jobs.can(officer, officer.job.type == "medical" and "medical" or "law", rule.grade)
end

function Jobs.putInNearest(officer)
	if not on_duty(officer) then
		return
	end
	local target = Jobs.nearest(officer, rule.reach, fits_in)
	if not target then
		return officer:notify(say(officer.job.type == "medical" and "nobodyToPutIn" or "nobodyCuffed"), "warning")
	end
	Jobs.putIn(officer, target)
end

XEL.registerCommand("putin", {
	help = function() return say("helpPutIn") end,
	playersOnly = true,
	args = { { name = "player", type = "player" } },
}, function(ctx, args)
	Jobs.putIn(ctx.player, args.player)
end)

function Jobs.takeOut(officer, target)
	act(officer, target, { ask = "takeOutAsk", doing = "takingOut", done = "takenOut", told = "youTakenOut", failed = "leaveFailed" }, function()
		local object = car_of(target)
		if not table.find(XEL.nearbyPlayers(officer.source, rule.reach), target) then
			return refuse(officer, "targetFar", target)
		elseif not object then
			return refuse(officer, "notInVehicle", target)
		elseif cars[object] and cars[object].moving then
			return refuse(officer, "vehicleMoves", target)
		end
		return true
	end, function()
		local before = held[target.citizenid]
		held[target.citizenid] = nil -- not an escape
		local function there(): boolean
			return target.source ~= nil and car_of(target) == nil
		end
		local ok, why
		if by_server then
			ok, why = take_by_server(officer, target, there)
		else
			-- The officer's number: their game sets them down a step from the officer, within reach of the handcuffs.
			ok, why = ask_game(target, "xel_jobs:takeOut", there, officer.source)
		end
		if not ok and before and car_of(target) == before.object then
			held[target.citizenid] = before
		end
		return ok, why
	end)
end

function Jobs.takeOutNearest(officer)
	if not on_duty(officer) then
		return
	end
	local target = Jobs.nearest(officer, rule.reach, function(_, p)
		return car_of(p) ~= nil
	end)
	if not target then
		return officer:notify(say("nobodyInVehicle"), "warning")
	end
	Jobs.takeOut(officer, target)
end

XEL.registerCommand("takeout", {
	help = function() return say("helpTakeOut") end,
	playersOnly = true,
	args = { { name = "player", type = "player" } },
}, function(ctx, args)
	Jobs.takeOut(ctx.player, args.player)
end)
