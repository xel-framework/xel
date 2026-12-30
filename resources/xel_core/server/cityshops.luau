-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The world's own shops (config/cityshops.luau), put down as places all at once by staff: /place, "The city's shops".
-- Each keeps `city = <kind>` in its data, so that those can be told from the ones staff put down by hand.

local City = {}
Core.cityShops = City

local NEAR = 30 -- metres: with one of the same sort that near, a shop has its place already

-- The kinds that a running resource has a place type for. In a kind of several types (`type` on its points), the points of
-- a type nobody has are left out.
function City.kinds()
	local list = {}
	for _, kind in Config.cityShops or {} do
		if type(kind) == "table" and type(kind.id) == "string" and type(kind.at) == "table" then
			local at = {}
			for _, spot in kind.at do
				if Core.places.types[spot.type or kind.type] then
					table.insert(at, spot)
				end
			end
			if #at > 0 then
				kind = table.clone(kind)
				kind.at = at
				table.insert(list, kind)
			end
		end
	end
	return list
end

function City.label(kind): string
	local key = "cityshop." .. kind.id
	local text = L(key)
	return text ~= key and text or kind.id
end

-- Whether a place is what a point of that kind would be, whoever put it down: a gun shop beside a store isn't a store.
local function same(place, kind, type_: string): boolean
	return place.type == type_ and place.data.stock == (kind.data and kind.data.stock)
end

-- Those of a kind with no place yet, and how many were put down from here.
function City.look(kind)
	local there, missing, put, numbers = {}, {}, 0, {}
	for _, at in kind.at do
		local type_ = at.type or kind.type
		if not there[type_] then
			there[type_] = {}
			for _, place in Core.places.list(type_) do
				if same(place, kind, type_) then
					table.insert(there[type_], place)
				end
				if place.data.city == kind.id then
					put += 1
				end
			end
		end
	end
	for _, at in kind.at do
		local type_ = at.type or kind.type
		numbers[type_] = (numbers[type_] or 0) + 1
		local spot = { type = type_, x = tonumber(at[1]), y = tonumber(at[2]), z = tonumber(at[3]), heading = tonumber(at[4]) }
		local free = spot.x ~= nil and spot.y ~= nil and spot.z ~= nil
		for _, place in there[type_] do
			free = free and XEL.distance(place, spot) > NEAR
		end
		if free then
			spot.name = `{if at.type then type_ else kind.id}-{numbers[type_]}`
			table.insert(missing, spot)
		end
	end
	return missing, put
end

-- Puts down those missing. How many.
function City.put(kind): number
	local n = 0
	for _, spot in City.look(kind) do
		local data = table.clone(kind.data or {})
		data.city = kind.id
		if not kind.person then
			data.ped = data.ped or "none" -- this is where a customer stands, and the game has somebody behind the counter
		end
		local place, why = Core.places.add({ type = spot.type, name = spot.name, x = spot.x, y = spot.y, z = spot.z, heading = spot.heading, data = data })
		if not place and why == "name_taken" then -- one of that name was moved away
			place = Core.places.add({ type = spot.type, name = `{spot.name}-{math.floor(spot.x)}`, x = spot.x, y = spot.y, z = spot.z, heading = spot.heading, data = data })
		end
		n += place and 1 or 0
	end
	return n
end

-- Takes away those put down from here, moved since or not. How many.
function City.remove(kind): number
	local n, seen = 0, {}
	for _, at in kind.at do
		local type_ = at.type or kind.type
		for _, place in if seen[type_] then {} else Core.places.list(type_) do
			if place.data.city == kind.id and Core.places.remove(place.id) then
				n += 1
			end
		end
		seen[type_] = true
	end
	return n
end
