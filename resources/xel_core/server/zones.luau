-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Zones: areas staff draw in game with /zone (the menus are in admin.luau). The core keeps their shapes and gives
-- them to scripts by name. Who goes in and out is worked out in each resource, by the SDK (XEL.zones).

local Zones = {}
Core.zones = Zones

local MOST = 500
local all = {} -- id -> {id, name, zone}: the zone as the SDK makes it
local last_id = 0
local shown = {} -- player number -> id of the zone they look at, or "draft"

-- What is kept, and what other resources get: enough to make it again.
local function plain(zone)
	if zone.kind == "sphere" then
		return { kind = "sphere", x = zone.x, y = zone.y, z = zone.z, radius = zone.radius }
	end
	return { kind = "poly", points = zone.points, bottom = zone.bottom, top = zone.top }
end

local function by_name(name: any)
	for _, z in all do
		if z.name == name then
			return z
		end
	end
	return nil
end
Zones.byName = by_name

function Zones.get(id: any)
	return all[id]
end

-- By name.
function Zones.list()
	local list = {}
	for _, z in all do
		table.insert(list, z)
	end
	table.sort(list, function(a, b)
		return a.name < b.name
	end)
	return list
end

function Zones.names()
	local names = {}
	for i, z in Zones.list() do
		names[i] = z.name
	end
	return names
end

function Zones.shape(name: any)
	local z = by_name(name)
	return z and plain(z.zone) or false
end

-- Waits.
function Zones.load(): boolean
	local rows = Core.db.all(`SELECT * FROM xel_zones ORDER BY id LIMIT {MOST}`)
	if not rows then
		return false
	end
	for _, row in rows do
		last_id = math.max(last_id, row.id)
		local ok, shape = pcall(json.decode, row.shape)
		local make = ok and type(shape) == "table" and (shape.kind == "poly" or shape.kind == "sphere") and XEL.zones[shape.kind]
		local zone = make and make(shape)
		if zone then
			all[row.id] = { id = row.id, name = row.name, zone = zone }
		else
			print(`zone {row.id} "{row.name}": its shape in the database makes no sense, it is left out`)
		end
	end
	return true
end

-- Draws a zone on the ground for one member of the staff, instead of what they looked at before. `what`: a zone kept
-- here, or "draft" and its shape so far, {points, bottom?, top?} or {x, y, z, radius}; nil: nothing.
function Zones.show(source: number?, what: any, draft: any)
	if source then
		shown[source] = if type(what) == "table" then what.id else what
		net.emit(source, "xel:client:zone", if type(what) == "table" then plain(what.zone) else draft or false)
	end
end

-- The zone they look at, not a draft.
function Zones.shown(source: number)
	return all[shown[source]]
end

on("xel:playerUnloaded", function(source)
	if shown[source] then
		Zones.show(source, nil)
	end
end)
XEL.on("playerUpdated", function(p, key)
	if key == "group" and shown[p.source] and not p:can("command.place") then
		Zones.show(p.source, nil)
	end
end)

-- Scripts and those who look at it follow a change.
local function tell(z)
	local still = all[z.id] ~= nil
	emit("xel:zoneChanged", z.name, still and plain(z.zone) or false)
	for source, id in shown do
		if id == z.id then
			Zones.show(source, if still then z else nil)
		end
	end
end

local function save(z)
	Core.db.touch("zone:" .. z.id, function()
		return "UPDATE xel_zones SET name = ?, shape = ? WHERE id = ?", { z.name, json.encode(plain(z.zone)), z.id }
	end)
	tell(z)
end

-- Scripts write it: plain letters, digits, _ and -, and small ones, so that nobody has to remember which were not.
local function check_name(name: any)
	name = type(name) == "string" and XEL.trim(name):lower()
	if not name or #name > 40 or not name:match("^[%w_%-]+$") then
		return nil, "invalid_zone_name"
	elseif by_name(name) then
		return nil, "zone_name_taken"
	end
	return name
end

function Zones.add(name: any, zone)
	local clean, why = check_name(name)
	if not clean then
		return nil, why
	elseif #Zones.list() >= MOST then
		return nil, "too_many_zones"
	end
	last_id += 1
	local z = { id = last_id, name = clean, zone = zone }
	all[z.id] = z
	Core.db.append("INSERT INTO xel_zones(id, name, shape, created_at) VALUES(?, ?, ?, ?) ON CONFLICT DO NOTHING", { z.id, clean, json.encode(plain(zone)), os.time() })
	tell(z)
	return z
end

function Zones.change(id: any, zone)
	local z = all[id]
	if not z then
		return nil, "not_found"
	end
	z.zone = zone
	save(z)
	return true
end

function Zones.rename(id: any, name: any)
	local z = all[id]
	if not z then
		return nil, "not_found"
	end
	local clean, why = check_name(name)
	if not clean then
		return nil, why
	end
	emit("xel:zoneChanged", z.name, false) -- nothing has the old name any more
	z.name = clean
	save(z)
	return true
end

function Zones.remove(id: any)
	local z = all[id]
	if not z then
		return nil, "not_found"
	end
	all[id] = nil
	Core.db.append("DELETE FROM xel_zones WHERE id = ?", { id })
	tell(z)
	return true
end

-- The middle of it on the map, and the height someone who drew it stood at.
function Zones.middle(zone)
	if zone.kind == "sphere" then
		return { x = zone.x, y = zone.y, z = zone.z }
	end
	local box, sum = zone._box, 0
	for _, p in zone.points do
		sum += p.z
	end
	return { x = (box[1] + box[2]) / 2, y = (box[3] + box[4]) / 2, z = sum / #zone.points }
end

-- The same shape with its middle at `at`.
function Zones.moved(zone, at)
	local from = Zones.middle(zone)
	local dx, dy, dz = at.x - from.x, at.y - from.y, at.z - from.z
	local shape = Core.copy(plain(zone))
	if shape.kind == "sphere" then
		shape.x, shape.y, shape.z = at.x, at.y, at.z
		return XEL.zones.sphere(shape)
	end
	for _, p in shape.points do
		p.x, p.y, p.z = p.x + dx, p.y + dy, p.z + dz
	end
	shape.bottom, shape.top = shape.bottom + dz, shape.top + dz
	return XEL.zones.poly(shape)
end
