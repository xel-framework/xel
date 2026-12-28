-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The world's own shops (config/cityshops.luau), put down as places all at once by staff: /place, "The city's shops".
-- Each keeps `city = <kind>` in its data, so that those can be told from the ones staff put down by hand.

local City = {}
Core.cityShops = City

local NEAR = 30 -- metres: with one of the same sort that near, a shop has its place already

-- The kinds that a running resource has a place type for.
function City.kinds()
	local list = {}
	for _, kind in Config.cityShops or {} do
		if type(kind) == "table" and type(kind.id) == "string" and type(kind.at) == "table" and Core.places.types[kind.type] then
			table.insert(list, kind)
		end
	end
	return list
end

function City.label(kind): string
	local key = "cityshop." .. kind.id
	local text = L(key)
	return text ~= key and text or kind.id
end

-- Whether a place is of that kind, whoever put it down: a gun shop beside a store isn't a store.
local function same(place, kind): boolean
	return place.type == kind.type and place.data.stock == (kind.data and kind.data.stock)
end

-- Those of a kind with no place yet, and how many were put down from here.
function City.look(kind)
	local there, missing, put = {}, {}, 0
	for _, place in Core.places.list(kind.type) do
		if same(place, kind) then
			table.insert(there, place)
		end
		if place.data.city == kind.id then
			put += 1
		end
	end
	for i, at in kind.at do
		local spot = { x = tonumber(at[1]), y = tonumber(at[2]), z = tonumber(at[3]) }
		local free = spot.x ~= nil and spot.y ~= nil and spot.z ~= nil
		for _, place in there do
			free = free and XEL.distance(place, spot) > NEAR
		end
		if free then
			spot.name = `{kind.id}-{i}`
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
		data.ped = data.ped or "none" -- this is where a customer stands, and the game has somebody behind the counter
		local place, why = Core.places.add({ type = kind.type, name = spot.name, x = spot.x, y = spot.y, z = spot.z, data = data })
		if not place and why == "name_taken" then -- one of that name was moved away
			place = Core.places.add({ type = kind.type, name = `{spot.name}-{math.floor(spot.x)}`, x = spot.x, y = spot.y, z = spot.z, data = data })
		end
		n += place and 1 or 0
	end
	return n
end

-- Takes away those put down from here, moved since or not. How many.
function City.remove(kind): number
	local n = 0
	for _, place in Core.places.list(kind.type) do
		if place.data.city == kind.id and Core.places.remove(place.id) then
			n += 1
		end
	end
	return n
end
