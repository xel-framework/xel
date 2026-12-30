-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What stands around places: the objects of a map file, put down by the platform (prop.place) around each place that has
-- the setting `decor`. The core keeps that setting, and says every two seconds which places have one of ours.

local can = type(prop) == "table" and type(prop.place) == "function" and type(maps) == "table" and type(maps.read) == "function"
local decors = {} -- name -> its objects, measured from the place
local standing = {} -- place id -> {key, ids}
local count = 0
local said = {} -- what was printed already, by place

local function label(name: string, def): string
	local own = def.label
	if type(own) == "table" then
		own = own[XEL.language(Config.locale)] or own.en
	end
	return type(own) == "string" and own or name
end

-- Between -180 and 180: the platform takes no more than a full turn.
local function turned(degrees: number): number
	return (degrees + 180) % 360 - 180
end

local function number(value: any, other: number): number
	return if type(value) == "number" and value == value then value else other
end

-- A map file, as the platform checked it before this started: every object has its six fields.
local function read(name: string, def)
	local text = type(def) == "table" and type(def.map) == "string" and maps.read(def.map)
	if not text then
		print(`decor {name}: {tostring(type(def) == "table" and def.map)} isn't in the maps of resource.toml`)
		return nil
	end
	local ok, file = pcall(json.decode, text)
	if not ok or type(file) ~= "table" then
		print(`decor {name}: {def.map} can't be read`)
		return nil
	end
	local at = type(def.at) == "table" and def.at or Config.bench
	local x, y, z, heading = number(at.x, 0), number(at.y, 0), number(at.z, 0), number(at.heading, 0)
	local list = {}
	for _, o in file.objects or {} do
		table.insert(list, {
			model = o.model, solid = o.solid, frozen = o.frozen, distance = o.distance,
			x = o.pos[1] - x, y = o.pos[2] - y, z = o.pos[3] - z,
			rx = o.rotation[1], ry = o.rotation[2], rz = o.rotation[3],
		})
	end
	-- The game makes only one of two objects of the same model that stand this close.
	for i, a in list do
		for j = i + 1, #list do
			local b = list[j]
			if a.model == b.model and math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) < 2 then
				print(`decor {name}: objects {i} and {j} of {def.map} are the same model less than 2 m apart: one may not show`)
			end
		end
	end
	if #(file.hide or {}) > 0 then
		print(`decor {name}: what {def.map} hides is hidden where the file says, not around places`)
	end
	if #list == 0 then
		print(`decor {name}: {def.map} has no objects`)
		return nil
	end
	return { heading = heading, objects = list }
end

local function clear(id: number)
	local s = standing[id]
	if s then
		for _, object in s.ids do
			pcall(prop.remove, object)
		end
		count -= #s.ids
		standing[id] = nil
	end
end

local function put(place, decor, key: string)
	local room = count + #decor.objects <= math.min(number(Config.most, 400), 512)
	if not room then
		if said[place.id] ~= key then
			said[place.id] = key
			print(`place {place.id}: no decor, {count} objects stand already and it needs {#decor.objects} (most = {Config.most} in config.luau)`)
		end
		return
	end
	-- Around the place as around the file's own point, turned with it: headings go counter-clockwise from north.
	local turn = place.heading - decor.heading
	local a = math.rad(turn)
	local ids = {}
	for i, o in decor.objects do
		local ok, id = pcall(prop.place, {
			model = o.model,
			x = place.x + o.x * math.cos(a) - o.y * math.sin(a),
			y = place.y + o.x * math.sin(a) + o.y * math.cos(a),
			z = place.z + o.z,
			rx = o.rx, ry = o.ry, rz = turned(o.rz + turn),
			solid = o.solid, frozen = o.frozen, distance = o.distance,
			zone = 0, -- where places are
		})
		if ok and type(id) == "number" then
			table.insert(ids, id)
		elseif said[place.id] ~= key then
			said[place.id] = key
			print(`place {place.id}: object {i} of its decor was refused ({tostring(id)})`)
		end
	end
	count += #ids
	standing[place.id] = { key = key, ids = ids }
end

local icons, offered = {}, {} -- what we bring, for /place
local function labels()
	icons, offered = {}, {}
	for name, def in Config.icons or {} do
		table.insert(icons, { name = name, label = label(name, def) })
	end
	for name in decors do
		table.insert(offered, { name = name, label = label(name, Config.decors[name]) })
	end
end

local function look()
	if type(call) ~= "function" or not XEL.isReady then
		return
	end
	labels() -- the server's language is known only once the core is there
	local places = call("xel_core", "placeOffers", resource, icons, offered)
	if type(places) ~= "table" then
		return -- the core is starting again: what stands there stays
	end
	local wanted = {}
	for _, place in places do
		local decor = decors[place.decor]
		if decor then
			wanted[place.id] = { place = place, decor = decor, key = `{place.decor} {place.x} {place.y} {place.z} {place.heading}` }
		end
	end
	-- First what goes, to make room; then what comes, in the order of the places.
	for id, s in table.clone(standing) do
		if not wanted[id] or wanted[id].key ~= s.key then
			clear(id)
		end
	end
	for _, place in places do
		local w = wanted[place.id]
		if w and not standing[place.id] then
			put(place, w.decor, w.key)
		end
	end
end

for name, def in Config.decors or {} do
	if type(name) ~= "string" or not name:match("^[%l][%l%d_%-]*$") or #name > 32 then
		print(`decor {tostring(name)}: a name is small letters, digits, _ and -, and begins with a letter`)
	elseif can then
		decors[name] = read(name, def)
	end
end
if not can then
	print("this platform build can't put objects down by script: no decor around places")
end
set_interval(2000, look)
XEL.on("ready", look)
