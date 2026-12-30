-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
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

-- Whether players' games put a mark on the ground there (or someone who stands on it): not for hidden places, nor for
-- those only on the map, nor where an admin turned it off. Other resources then don't draw a second one on top.
local function marked(p): boolean
	local t = Places.types[p.type]
	return t ~= nil and not t.hidden and not t.mapOnly and p.data.marker ~= "none" and p.data.marker ~= false
		and not (t.quiet and p.data.marker == nil)
end

local function public(p)
	return {
		marked = marked(p),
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

-- Who stands there: the model as the game wants it, or nil for nobody. "random": one of Config.people,
-- the same one at that place for everyone, and after a restart.
local function ped_of(p, t): string?
	local name = p.data.ped or t.ped
	if name == "random" then
		local list = Config.people or {}
		name = #list > 0 and list[math.abs(p.id) % #list + 1] or nil
	end
	return Config.peds[name] or (type(name) == "string" and name:match("^%x+$") and #name <= 16 and name:lower()) or nil
end

-- Where they stand when it isn't on the point itself: behind a counter, beside the pumps.
local function stand_of(p)
	local at = p.data.pedAt
	if type(at) ~= "table" or type(at.x) ~= "number" or type(at.y) ~= "number" or type(at.z) ~= "number" then
		return nil
	end
	return { x = at.x, y = at.y, z = at.z, heading = tonumber(at.heading) or 0 }
end
Places.standOf = stand_of

local MARKER_KINDS = { cylinder = true, chevron = true, pink_cylinder = true }
local MARKER_SIZES = { small = 0.6, normal = 1, large = 1.8 } -- times markers.scale of the config

-- The mark on the ground of one place, when it has its own: false for none, else what differs from the config.
local function marker_of(p)
	local d = p.data
	if d.marker == "none" or d.marker == false then
		return false
	end
	local kind = MARKER_KINDS[d.marker] and d.marker or nil
	local colour = type(d.markerColour) == "string" and d.markerColour:match("^[%w_]+$") and d.markerColour:lower() or nil
	local size = MARKER_SIZES[d.markerSize]
	if not kind and not colour and not size then
		return nil
	end
	return { kind = kind, colour = colour, size = size }
end

-- What other resources bring for places (xel_decor does): map icons made from pictures of their own, and decors, the
-- objects of a map file that stand at any place that asks for them. owner -> {icons, decors, till}, both
-- name -> {name, label}. Said again every few seconds, gone after 10.
local offers = {}
local MOST_OFFERED = 64

-- A picture of somebody's own, by the name a place has for its icon: not one of the game's. In small letters.
function Places.ownIcon(icon: any): string?
	if type(icon) ~= "string" or #icon > 32 then
		return nil
	end
	icon = icon:lower()
	if icon == "none" or icon == "default" or icon:match("^blip_") or icon:match("^0x") or Core.blips.byName[icon] then
		return nil
	end
	return icon:match("^[%w_%-]+$")
end

-- The game's map icons (server/blips.luau): whether one stands on a pin, nil for a name it doesn't know. A picture of
-- somebody's own has no pin.
function Places.onPin(icon: any): boolean?
	local b = type(icon) == "string" and Core.blips.byName[icon]
	if b then
		return b[3]
	end
	return if Places.ownIcon(icon) then false else nil
end

local function offered(list: any)
	local out, count = {}, 0
	for _, o in type(list) == "table" and list or {} do
		local name = type(o) == "table" and type(o.name) == "string" and #o.name <= 32 and o.name:match("^[%l%d_%-]+$")
		if name and count < MOST_OFFERED and not out[name] then
			count += 1
			out[name] = { name = name, label = Core.cleanText(o.label, 1, 40) or name }
		end
	end
	return out
end

-- What there is to choose from, by its label: kind is "icons" or "decors".
function Places.offered(kind: string)
	local list, seen = {}, {}
	for _, offer in offers do
		for name, o in now() < offer.till and offer[kind] or {} do
			if not seen[name] and (kind ~= "icons" or Places.ownIcon(name)) then
				seen[name] = true
				table.insert(list, o)
			end
		end
	end
	table.sort(list, function(a, b)
		return a.label:lower() < b.label:lower()
	end)
	return list
end

-- A resource says what it brings, and hears which places have one of its decors, the oldest place first. A place whose
-- type isn't there (its resource is stopped) is on nobody's map, and has none.
function Places.offer(owner: any, icons: any, decors: any)
	if type(owner) ~= "string" or not owner:match("^[%w_%-]+$") or #owner > 48 then
		return nil
	end
	offers[owner] = { icons = offered(icons), decors = offered(decors), till = now() + 10 }
	local list = {}
	for _, p in all do
		local t, name = Places.types[p.type], p.data.decor
		if t and not t.mapOnly and name ~= nil and offers[owner].decors[tostring(name)] then
			table.insert(list, { id = p.id, decor = tostring(name), x = p.x, y = p.y, z = p.z, heading = tonumber(p.heading) or 0 })
		end
	end
	table.sort(list, function(a, b)
		return math.abs(a.id) < math.abs(b.id)
	end)
	return list
end

-- What players' games need: nothing a script keeps in `data` but who may use it.
-- Who sees its icon on the map: "everyone", "job" (who may use it: the usual), or "staff".
local function seen_by(p, staff: boolean): string?
	local seen = p.data.seen
	if seen == "everyone" or (seen == "staff" and staff) then
		return "everyone"
	end
	return nil
end

-- What the person of a place does, as a script asked (XEL.placePose): place id -> "hands_up" or "cower". Kept until a
-- restart: a script that forgets to let them stand only leaves them so until then.
local poses = {}
local POSES = { hands_up = true, cower = true }

local function for_clients(staff: boolean)
	local list = {}
	for _, p in all do
		local t = Places.types[p.type]
		if t and not t.hidden then
			-- A picture of somebody's own is drawn by who brings it; the game's icon is for where nobody does.
			local wanted = type(p.data.icon) == "string" and p.data.icon or t.icon
			local own = Places.ownIcon(wanted)
			local icon = if not own then wanted elseif Places.ownIcon(t.icon) then nil else t.icon
			table.insert(list, {
				id = p.id,
				type = p.type,
				label = label_of(p),
				prompt = if t.quiet then false else t.prompt, -- false: no key there
				x = p.x,
				y = p.y,
				z = p.z,
				radius = radius_of(p, t),
				heading = p.heading,
				ped = ped_of(p, t),
				counter = t.counter or nil,
				pedAt = stand_of(p), -- nil: on the point, facing its way
				pose = poses[p.id],
				blip = t.blip and p.data.blip ~= "none" and p.data.blip ~= false and (p.data.seen ~= "staff" or staff), -- one place may be off the map
				seen = seen_by(p, staff), -- "everyone": its icon, not its use, for people of other jobs too
				marker = if t.quiet and p.data.marker == nil then false else marker_of(p), -- a quiet one is unmarked unless asked
				mapOnly = t.mapOnly or nil,
				icon = icon,
				own = own,
				ownColour = if own and type(p.data.colour) == "string" then p.data.colour:lower() else nil,
				pin = Places.onPin(icon), -- which colours it takes; the game can say it only by its name
				colour = type(p.data.colour) == "string" and p.data.colour:lower() or t.colour,
				job = p.data.job,
				gang = p.data.gang,
			})
		end
	end
	return list
end

local function is_staff(s): boolean
	return s ~= nil and s.user ~= nil and s.user.staff ~= Core.registry.lowest
end

function Places.sendTo(source: number)
	net.emit(source, "xel:client:places", for_clients(is_staff(Core.sessions[source])))
end

local planned = false
local function tell_all()
	if planned then
		return
	end
	planned = true
	set_timeout(100, function()
		planned = false
		local lists = { [false] = for_clients(false), [true] = for_clients(true) }
		for source, s in Core.sessions do
			if s.character then
				net.emit(source, "xel:client:places", lists[is_staff(s)])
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

-- true: every job needs one. "optional": every job may have some. A list: those jobs need one.
local function jobs_of(jobs: any)
	if jobs == true or jobs == "optional" then
		return jobs
	elseif type(jobs) == "table" then
		local list = {}
		for _, name in jobs do
			if type(name) == "string" then
				table.insert(list, name)
			end
		end
		return list
	end
	return nil
end

function Places.register(type_: any, def: any, resource: string?)
	if type(type_) ~= "string" or not type_:match("^[%w_-]+$") or type(def) ~= "table" then
		return nil, "a place type needs a plain name and a description"
	end
	Places.types[type_] = {
		label = def.label or type_,
		prompt = def.prompt or def.label or type_,
		radius = math.clamp(tonumber(def.radius) or 2, 0.5, 50),
		blip = def.blip ~= false,
		ped = type(def.ped) == "string" and def.ped or nil, -- who stands there, unless the place says otherwise
		counter = def.counter == true, -- a shop's: where the game has its own person there, that one stays and ours isn't shown
		icon = type(def.icon) == "string" and def.icon or nil, -- the game's own icon on the map
		colour = type(def.colour) == "string" and def.colour or nil, -- and its colour
		hidden = def.hidden == true, -- no prompt: a point other scripts look up
		quiet = def.quiet == true and def.hidden ~= true, -- who stands there, but no key: the resource offers its own
		mapOnly = def.mapOnly == true and def.hidden ~= true, -- a mark on the whole map, and nothing else
		fields = type(def.fields) == "table" and def.fields or nil, -- settings /place shows for it
		description = type(def.description) == "string" and def.description or nil, -- what players do there, in /place
		next = type(def.next) == "string" and def.next or nil, -- the type /place offers right after one, with its name
		optional = def.optional == true, -- as the next of another: offered, never missing
		series = def.series == true, -- several go with the place before it: its name, then its name-2, name-3
		group = type(def.group) == "string" and def.group or nil, -- the activity /place shows it under
		retired = def.retired == true, -- /place offers no new one: only while the server has some
		need = def.need == true, -- at least one is needed: /place says when there is none
		jobs = jobs_of(def.jobs), -- tied to jobs: /place shows it in each of them
		except = type(def.except) == "table" and def.except or nil, -- jobs it isn't for
		public = def.public == true, -- a job's, but open to everyone: /place doesn't set its job
		duty = def.duty == true, -- where a job goes on duty: /place doesn't ask one for a job without duty
		resource = type(resource) == "string" and resource or "?", -- whose it is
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

-- Where someone standing at `from` stands once the point is at `to`: the same spot beside it, turned with it.
-- Headings go counter-clockwise from north, as the game's do.
function Places.carry(stand, from, to)
	if type(stand) ~= "table" then
		return nil
	end
	local turn = math.rad(((tonumber(to.heading) or 0) - (tonumber(from.heading) or 0)) % 360)
	local dx, dy = stand.x - from.x, stand.y - from.y
	return {
		x = to.x + dx * math.cos(turn) - dy * math.sin(turn),
		y = to.y + dx * math.sin(turn) + dy * math.cos(turn),
		z = to.z + (stand.z - from.z),
		heading = ((tonumber(stand.heading) or 0) + math.deg(turn)) % 360,
	}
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
	-- Someone standing beside it turns with it.
	p.data.pedAt = Places.carry(stand_of(p), p, { x = p.x, y = p.y, z = p.z, heading = heading % 360 })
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
		-- Someone standing beside it goes with it.
		p.data.pedAt = Places.carry(stand_of(p), p, { x = to.x, y = to.y, z = to.z, heading = p.heading })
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
		if not value or value < 0.5 or value > 50 then
			return nil, "invalid_radius"
		end
	end
	if key == "ped" and value ~= nil then
		value = tostring(value):lower()
		if value ~= "none" and value ~= "random" and not Config.peds[value] and not (value:match("^%x+$") and #value <= 16) then
			return nil, "unknown_ped"
		end
	end
	if key == "pedAt" and value ~= nil then
		-- Near its point: someone across the street from where the key is pressed makes no sense.
		local at = type(value) == "table" and Core.point(value)
		local heading = type(value) == "table" and tonumber(value.heading) or 0
		if not at or heading ~= heading or math.abs(heading) > 100000 or XEL.distance(at, p) > 30 then
			return nil, "invalid_place"
		end
		value = { x = at.x, y = at.y, z = at.z, heading = heading % 360 }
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
	poses[id] = nil
	Core.db.append("DELETE FROM xel_places WHERE id = ?", { id })
	tell_all()
	return true
end

-- A script has the person of a place raise their hands, cower, or stand again ("stand" or nil). Their game does it
-- where it can (peds.act, after build 196); elsewhere they stand on.
function Places.pose(id: any, act: any)
	local p = type(id) == "number" and all[id]
	if not p then
		return nil, "not_found"
	end
	if act ~= nil and act ~= "stand" and not POSES[act] then
		return nil, "unknown_pose"
	end
	local new = if POSES[act] then act else nil
	if poses[id] ~= new then
		poses[id] = new
		tell_all()
	end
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

-- Whether a spot is a place's own: something lying there would take its prompt away from everyone.
function Places.at(pos): boolean
	for _, p in all do
		local t = Places.types[p.type]
		if t and not t.hidden and not t.mapOnly and XEL.distance(p, pos) <= math.min(radius_of(p, t), 3) + 2 then
			return true
		end
	end
	return false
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

-- Their game says its player points a gun at the person of a place (peds.aimed). Only a hint: the resource that
-- listens decides what it is worth, and checks the weapon. Here: a character, free to act, near that person, with
-- something in hand that isn't bare hands.
local AIM_REACH = 15 -- metres from the person: the game's aim goes further, a threat across the street doesn't count
local BARE = tonumber("5595784f", 16)
net.on("xel:place:aimed", function(source, id)
	local s = Core.sessions[source]
	local p = type(id) == "number" and all[id]
	local who = player(source)
	if not s or not s.character or not p or not who or not who.pos or who.zone ~= 0 then
		return
	end
	local t = Places.types[p.type]
	local c = s.character
	if not t or t.hidden or t.mapOnly or not ped_of(p, t) or c.metadata.isDead or c.metadata.cuffed or not allowed(p, c) then
		return
	end
	local hand = type(who.weapon) == "string" and tonumber(who.weapon, 16) or nil
	if not hand or hand == BARE or not XEL.cooldown(source, "aimed", 0.5) then
		return
	end
	if XEL.distance(stand_of(p) or p, who.pos) > AIM_REACH then
		return
	end
	emit("xel:placeAimed", source, public(p))
end)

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
	if not t or t.hidden or t.mapOnly or t.quiet or s.character.metadata.isDead or not XEL.cooldown(source, "place", 0.7) then
		return
	end
	local reach = radius_of(p, t) + 3 -- the position is a moment old
	if XEL.distance(p, who.pos) > reach then
		return Core.tell(source, "error.too_far", nil, "error")
	end
	if not allowed(p, s.character) then
		return Core.tell(source, "error.not_allowed", nil, "error")
	end
	local place = public(p)
	place.radius = reach - 3
	emit("xel:placeUsed", source, place)
end)
