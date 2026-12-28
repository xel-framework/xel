-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The showroom: someone at a dealership looks at a vehicle before they pay. It stands at the "showroom" place with the
-- dealership's name, in a world of their own (a zone nobody else is in), so that several people can look at once and
-- nothing is in the way. It follows the row they are on in the list. It belongs to the server, locked, and goes when they are done: nobody can keep it.

local say = Shop.say
local ZONE = 800000 -- plus the player's number: nobody else is in there
local PAUSE = 200 -- ms between two vehicles, at least
-- Four spots round the place, taken in turn: a game keeps the vehicle taken away for two seconds, out of sight, and a new
-- one less than 3 m from it waits until it is gone (2.3 s seen, against 0.1 s). Metres ahead and to the side.
local SPOTS = { { 1.5, 1.5 }, { -1.5, -1.5 }, { 1.5, -1.5 }, { -1.5, 1.5 } }
local looking = {} -- source -> {car, zone, before, spot, name, want, busy}

-- The place vehicles are shown at for this dealership, or nil: then there is nothing to offer.
local function stand(place)
	if not Config.dealership.showroom or type(world_car) ~= "table" or type(set_zone) ~= "function" then
		return nil
	end
	for _, p in XEL.getPlaces("showroom") or {} do
		if p.name == place.name and XEL.distance(p, place) <= Config.dealership.showroomReach then
			return p
		end
	end
	return nil
end

local function take_away(look)
	if look.car then
		remove_object(look.car)
		look.car = nil
	end
end

-- The vehicle at the next spot: its id and where it is, or nil and why. `spawn_car` makes it at once; the server's own
-- cars are looked at once a second, so they are for when it can't.
local function put(source: number, look, model: string)
	look.turn = (look.turn or 0) % #SPOTS + 1
	local place, side = look.spot, SPOTS[look.turn]
	local heading = tonumber(place.data.heading) or place.heading or 0
	local a = math.rad(heading)
	local x = place.x - math.sin(a) * side[1] + math.cos(a) * side[2]
	local y = place.y + math.cos(a) * side[1] + math.sin(a) * side[2]
	local at = { x = x, y = y, z = place.z, heading = heading }
	local ok, car = pcall(spawn_car, source, model, { at = { x, y, place.z }, heading = heading })
	if ok and car then
		return car, at
	end
	local made, own, why = pcall(world_car.create, { model = model, x = x, y = y, z = place.z, heading = heading, zone = look.zone })
	if made and own then
		return own, at
	end
	return nil, why or own
end

-- Back among the others, the vehicle gone. Their zone is left alone when something else (jail, the
-- choice of a character, a scene) has moved them on meanwhile.
local function finish(source: number)
	local look = looking[source]
	if not look then
		return
	end
	looking[source] = nil
	take_away(look)
	local who = player(source)
	if who then
		net.emit(source, "xel_shops:showroom")
		if who.zone == look.zone then
			set_zone(source, look.before)
		end
	end
end

local function well(p): boolean
	return not p.metadata.isDead and not p.metadata.cuffed
end

-- Opens the view for them, or keeps it. False: none here, or not now, and they buy from the list alone.
local function start(p, place): boolean
	local spot, source = stand(place), p.source
	local who = source and player(source)
	if not spot or not who then
		return false
	elseif looking[source] then
		return true
	elseif not well(p) or who.car or who.zone ~= 0 then
		return false
	end
	looking[source] = { zone = ZONE + source, before = who.zone, spot = spot, name = place.name }
	set_zone(source, ZONE + source)
	return true
end

-- Puts this vehicle there in place of the one before. They may go down a list fast: one at a time, and the last one asked.
-- `soon`: the vehicles they may look at next. Their game loads those models now, so that each is there at once.
local function see(p, vehicle, soon)
	local source = p.source
	local look = source and looking[source]
	if not look or not vehicle or look.want == vehicle then
		return
	end
	look.want = vehicle
	local models = {}
	for _, v in soon or {} do
		table.insert(models, v.model)
	end
	if #models > 0 then
		net.emit(source, "xel_shops:soon", models)
	end
	if look.busy then
		return
	end
	look.busy = true
	XEL.thread(function()
		local shown = nil
		while looking[source] == look and shown ~= look.want do
			shown = look.want
			take_away(look)
			local car, at = put(source, look, shown.model)
			if car then
				look.car = car
				if type(car_lock) == "function" then
					car_lock(car, true)
				end
				net.emit(source, "xel_shops:showroom", at)
			else
				print(`showroom "{look.name}": {shown.label} {shown.model} not shown: {tostring(at)}`)
				p:notify(say("notShown", { label = shown.label }), "error")
			end
			XEL.wait(PAUSE)
		end
		look.busy = false
	end)
end

Shop.showroom = { start = start, see = see, stop = finish, open = function(source: number): boolean
	return looking[source] ~= nil
end }

-- Whoever goes down, is taken away or walks off while they look is done with it at once.
set_interval(1000, function()
	for source, look in looking do
		local p, who = XEL.getPlayer(source), player(source)
		if not p or not who or who.zone ~= look.zone or not well(p) then
			finish(source)
		end
	end
end)

on("player_left", function(who)
	local look = looking[who.id]
	if look then
		looking[who.id] = nil
		take_away(look)
	end
end)

on("resource_stopping", function()
	for source in table.clone(looking) do
		finish(source)
	end
end)

XEL.registerPlaceType("showroom", {
	label = function() return say("showroomSpot") end,
	hidden = true,
	optional = true, -- a dealership does without
	group = "garages",
	fields = { heading = "the way the vehicles face, in degrees: 0 north, 90 west" },
	-- The name of its dealership.
}, function() end)
