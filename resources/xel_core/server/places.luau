-- Places: points on the map where a player can press a key. Admins put them down
-- in game (/place add), so nobody needs to know a coordinate. What happens there
-- belongs to whichever resource registered the type.

local Places = { types = {} }
Core.places = Places

local all = {} -- id -> place
local static = 0 -- ids of places from the config count down from 0
local last_id = 0

local function label_of(p): string
	local t = Places.types[p.type]
	return p.label ~= "" and p.label or (t and t.label) or p.name
end

local function public(p)
	return {
		id = p.id,
		type = p.type,
		name = p.name,
		label = label_of(p),
		ownLabel = p.label, -- "": it goes by its type
		x = p.x,
		y = p.y,
		z = p.z,
		heading = p.heading,
		data = p.data,
	}
end

local function radius_of(p, t): number
	local own = tonumber(p.data.radius)
	return own and math.clamp(own, 0.5, 50) or t.radius
end

-- Who stands there: the model as the game wants it, or nil for nobody.
local function ped_of(p, t): string?
	local name = p.data.ped or t.ped
	return Config.peds[name] or (type(name) == "string" and name:match("^%x+$") and #name <= 16 and name:lower()) or nil
end

-- What players' games need: nothing a script keeps in `data` but who may use it.
local function for_clients()
	local list = {}
	for _, p in all do
		local t = Places.types[p.type]
		if t and not t.hidden then
			table.insert(list, {
				id = p.id,
				type = p.type,
				label = label_of(p),
				prompt = t.prompt,
				x = p.x,
				y = p.y,
				z = p.z,
				radius = radius_of(p, t),
				heading = p.heading,
				ped = ped_of(p, t),
				blip = t.blip,
				icon = type(p.data.icon) == "string" and p.data.icon or t.icon,
				job = p.data.job,
				gang = p.data.gang,
			})
		end
	end
	return list
end

-- Safe zones: a centre and a radius in metres (a circle on the map, at any height).
local SAFE_MIN, SAFE_MAX = 5, 1000
local function zones()
	local list = {}
	for _, p in all do
		local r = p.type == "safezone" and tonumber(p.data.radius)
		if r then
			table.insert(list, { x = p.x, y = p.y, radius = math.clamp(r, SAFE_MIN, SAFE_MAX) })
		end
	end
	return list
end

-- Whether `pos` is inside a safe zone.
function Places.safeAt(pos): boolean
	if type(pos) ~= "table" or type(pos.x) ~= "number" or type(pos.y) ~= "number" then
		return false
	end
	for _, z in zones() do
		local dx, dy = pos.x - z.x, pos.y - z.y
		if dx * dx + dy * dy <= z.radius * z.radius then
			return true
		end
	end
	return false
end

-- Somewhere to put a player among the places of `type_` (hospital beds, spawn spots):
-- the group nearest `pos` (all places within CLUSTER metres of the nearest one), one at
-- random, a free one first. nil when there is no place of that type.
local CLUSTER = 100
function Places.spot(type_: string, pos)
	local near = nil
	if pos then
		near = select(1, Places.nearest(type_, pos))
	else
		for _, p in Places.list(type_) do
			near = p
			break
		end
	end
	if not near then
		return nil
	end
	local free, taken = {}, {}
	for _, p in all do
		if p.type == type_ and XEL.distance(p, near) <= CLUSTER then
			local busy = false
			for _, who in players() do
				if who.pos and XEL.distance(who.pos, p) < 2 then
					busy = true
					break
				end
			end
			table.insert(busy and taken or free, p)
		end
	end
	local pick = #free > 0 and free or taken
	local p = pick[math.random(1, #pick)]
	return { x = p.x, y = p.y, z = p.z }
end

function Places.sendTo(source: number)
	net.emit(source, "xel:client:places", for_clients())
	net.emit(source, "xel:client:zones", zones(), { enter = L("safe.enter"), leave = L("safe.leave"), badge = L("safezone") })
end

local planned = false
local function tell_all()
	if planned then
		return
	end
	planned = true
	set_timeout(100, function()
		planned = false
		local list, safe = for_clients(), zones()
		for source, s in Core.sessions do
			if s.character then
				net.emit(source, "xel:client:places", list)
				net.emit(source, "xel:client:zones", safe, { enter = L("safe.enter"), leave = L("safe.leave"), badge = L("safezone") })
			end
		end
	end)
end

-- Waits.
function Places.load(): boolean
	local rows = Core.db.all("SELECT * FROM xel_places ORDER BY id LIMIT 1000")
	if not rows then
		return false
	end
	for _, row in rows do
		last_id = math.max(last_id, row.id)
		local ok, data = pcall(json.decode, row.data)
		row.data = ok and type(data) == "table" and data or {}
		all[row.id] = row
	end
	for _, p in Config.places do
		local at = Core.point(p)
		if at and type(p.type) == "string" then
			static -= 1
			all[static] = {
				id = static,
				type = p.type,
				name = p.name or tostring(-static),
				label = p.label or "", -- the type's own name, in the server's language
				x = at.x,
				y = at.y,
				z = at.z,
				heading = p.heading or 0,
				data = p.data or {},
			}
		else
			print("config/places.luau: a place needs a type and x, y, z")
		end
	end
	return true
end

function Places.register(type_: any, def: any)
	if type(type_) ~= "string" or not type_:match("^[%w_-]+$") or type(def) ~= "table" then
		return nil, "a place type needs a plain name and a description"
	end
	Places.types[type_] = {
		label = def.label or type_,
		prompt = def.prompt or def.label or type_,
		radius = math.clamp(tonumber(def.radius) or 2, 0.5, 50),
		blip = def.blip ~= false,
		ped = type(def.ped) == "string" and def.ped or nil, -- who stands there, unless the place says otherwise
		icon = type(def.icon) == "string" and def.icon or nil, -- the game's own icon on the map
		hidden = def.hidden == true, -- no prompt: a point other scripts look up
		fields = type(def.fields) == "table" and def.fields or nil, -- settings /place shows for it
	}
	tell_all()
	return true
end

function Places.add(def: any)
	local at = Core.point(def)
	local name = type(def) == "table" and Core.cleanText(def.name, 1, 40)
	if not at or not name or type(def.type) ~= "string" or #def.type > 40 then
		return nil, "invalid_place"
	end
	for _, p in all do
		if p.type == def.type and p.name == name then
			return nil, "name_taken"
		end
	end
	local data = type(def.data) == "table" and def.data or {}
	-- Without one it goes by its type, in whatever language the server has then.
	local label = Core.cleanText(def.label, 1, 60) or ""
	local heading = tonumber(def.heading) or 0
	last_id += 1
	local id = last_id
	Core.db.append(
		"INSERT INTO xel_places(id, type, name, label, x, y, z, heading, data, created_at) VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT DO NOTHING",
		{ id, def.type, name, label, at.x, at.y, at.z, heading, next(data) == nil and "{}" or json.encode(data), os.time() }
	)
	local p = { id = id, type = def.type, name = name, label = label, x = at.x, y = at.y, z = at.z, heading = heading, data = data }
	all[id] = p
	tell_all()
	return public(p)
end

local function save(p)
	Core.db.touch("place:" .. p.id, function()
		return "UPDATE xel_places SET label = ?, x = ?, y = ?, z = ?, heading = ?, data = ? WHERE id = ?",
			{ p.label, p.x, p.y, p.z, p.heading, next(p.data) == nil and "{}" or json.encode(p.data), p.id }
	end)
	tell_all()
end

-- Which way someone looks there.
function Places.turn(id: any, heading: any)
	local p = all[id]
	if not p then
		return nil, "not_found"
	end
	if id < 0 then
		return nil, "in_config"
	end
	heading = tonumber(heading)
	if not heading or heading ~= heading or math.abs(heading) > 100000 then
		return nil, "invalid_place"
	end
	p.heading = heading % 360
	save(p)
	return true
end

-- Puts it somewhere else, or gives it another label ("" goes back to its type's own).
function Places.change(id: any, at: any, label: any)
	local p = all[id]
	if not p then
		return nil, "not_found"
	end
	if id < 0 then
		return nil, "in_config"
	end
	if at ~= nil then
		local to = Core.point(at)
		if not to then
			return nil, "invalid_place"
		end
		p.x, p.y, p.z = to.x, to.y, to.z
	end
	if label ~= nil then
		p.label = Core.cleanText(label, 1, 60) or ""
	end
	save(p)
	return true
end

function Places.setData(id: any, key: string, value: any)
	local p = all[id]
	if not p then
		return nil, "not_found"
	end
	if id < 0 then
		return nil, "in_config"
	end
	if key == "radius" and value ~= nil then
		value = tonumber(value)
		local low, high = 0.5, 50
		if p.type == "safezone" then
			low, high = SAFE_MIN, SAFE_MAX
		end
		if not value or value < low or value > high then
			return nil, if p.type == "safezone" then "invalid_safe_radius" else "invalid_radius"
		end
	end
	if key == "ped" and value ~= nil then
		value = tostring(value):lower()
		if value ~= "none" and not Config.peds[value] and not (value:match("^%x+$") and #value <= 16) then
			return nil, "unknown_ped"
		end
	end
	p.data[key] = value
	save(p)
	return true
end

function Places.remove(id: any)
	local p = all[id]
	if not p then
		return nil, "not_found"
	end
	if id < 0 then
		return nil, "in_config"
	end
	all[id] = nil
	Core.db.append("DELETE FROM xel_places WHERE id = ?", { id })
	tell_all()
	return true
end

function Places.list(type_: string?)
	local list = {}
	for _, p in all do
		if not type_ or p.type == type_ then
			table.insert(list, public(p))
		end
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

function Places.nearest(type_: string, pos)
	local best, least = nil, math.huge
	for _, p in all do
		if p.type == type_ then
			local d = XEL.distance(p, pos)
			if d < least then
				best, least = p, d
			end
		end
	end
	return best and public(best), least
end

-- Whether a character may use it: places can be for one job or gang.
local function allowed(p, c): boolean
	if p.data.job and p.data.job ~= c.job.name then
		return false
	end
	if p.data.gang and p.data.gang ~= c.gang.name then
		return false
	end
	return true
end

-- Their game says the key was pressed there. Where they are is the server's to say.
net.on("xel:place:use", function(source, id)
	local s = Core.sessions[source]
	local p = type(id) == "number" and all[id]
	local who = player(source)
	if not s or not s.character or not p or not who or not who.pos or who.zone ~= 0 then
		return
	end
	local t = Places.types[p.type]
	if s.character.metadata.cuffed then
		return Core.tell(source, "error.cuffed", nil, "error")
	end
	if not t or t.hidden or s.character.metadata.isDead or not XEL.cooldown(source, "place", 0.7) then
		return
	end
	local reach = radius_of(p, t) + 3 -- the position is a moment old
	if XEL.distance(p, who.pos) > reach then
		return Core.tell(source, "error.too_far", nil, "error")
	end
	if not allowed(p, s.character) then
		return Core.tell(source, "error.not_allowed", nil, "error")
	end
	emit("xel:placeUsed", source, public(p))
end)
