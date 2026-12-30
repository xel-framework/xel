-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Vehicles people own. The platform knows shared cars by a number that lasts as
-- long as the car does; this keeps the papers: who owns it, its plate, where it is.
-- The game shows no plate text of ours, so plates live in menus and scripts.
--
-- One vehicle at a time for each person: the platform takes a player's empty car
-- away when a script gives them another, so the papers say the same.
--
-- The game never takes a car from under somebody: one that is removed with people in
-- it stays, for them alone, until they get out. So a car is put away once it is empty.

local Vehicles = {}
Core.vehicles = Vehicles

local out = {} -- shared car number -> vehicle
local known = {} -- vehicle id -> vehicle, for those that are out
-- Every vehicle some script holds right now: two of them working on the same one
-- work on the same table, so neither saves over the other.
local alive = setmetatable({}, { __mode = "v" })
local seats = {} -- player number -> shared car number they were last seen in
local last_id = 0
local taking = {} -- plates being given out right now
-- What each person owns, once it has been read: citizenid -> {[vehicle id] = vehicle}. Every change goes through
-- save() or create(), which keep it right, so a garage menu doesn't wait for the database. Read once per person.
local owned = {}
local owner_of = {} -- vehicle id -> the citizenid whose list above has it

local COLUMNS = "id, plate, citizenid, model, label, garage, state, fee, note, looks, odometer, place"

-- With onLeave = "street", a vehicle stays where it was left: the platform keeps such a car in the world while nobody is near
-- (world_car), and `place` in the papers brings it back after a restart: {x, y, z, heading, at = when it was last left}.
local thing = object -- the platform's object(id)
local stays = Config.vehicles.onLeave == "street" and type(world_car) == "table" and type(world_car.create) == "function"
local street = type(Config.vehicles.street) == "table" and Config.vehicles.street or {}

local function public(v)
	return {
		id = v.id,
		plate = v.plate,
		citizenid = v.citizenid,
		model = v.model,
		label = v.label,
		garage = v.garage,
		state = v.state,
		fee = v.fee,
		note = v.note,
		object = v.object,
		odometer = math.floor(v.odometer or 0), -- metres
		position = v.position and table.clone(v.position) or nil, -- where somebody last sat in it
		street = v.street, -- left there by somebody who has gone
	}
end

-- The lists of owners follow a vehicle that changed: gone from its old owner's, in its new one's while it exists.
local function note(v)
	local was = owner_of[v.id]
	if was and (was ~= v.citizenid or v.deleted) and owned[was] then
		owned[was][v.id] = nil
		owner_of[v.id] = nil
	end
	local list = owned[v.citizenid]
	if list and not v.deleted then
		list[v.id] = v
		owner_of[v.id] = v.citizenid
	end
end

local function save(v)
	note(v)
	Core.db.touch("vehicle:" .. v.id, function()
		if v.deleted then
			return "DELETE FROM xel_vehicles WHERE id = ?", { v.id }
		end
		return "UPDATE xel_vehicles SET citizenid = ?, label = ?, garage = ?, state = ?, fee = ?, note = ?, looks = ?, odometer = ?, place = ? WHERE id = ?",
			{ v.citizenid, v.label, v.garage, v.state, v.fee, Core.db.maybe(v.note), Core.db.maybe(v.looks), v.odometer, Core.db.maybe(v.place), v.id }
	end)
end

-- Waits. At start nothing is out, as cars don't outlive the server, but those left in the street: Vehicles.putBack makes them again.
function Vehicles.load(): boolean
	local highest, why = Core.db.scalar("SELECT coalesce(max(id), 0) FROM xel_vehicles")
	if why then
		return false
	end
	last_id = highest
	local state = Config.vehicles.onLeave == "impound" and "impound" or "stored"
	Core.db.append(if stays then "UPDATE xel_vehicles SET state = ?, fee = ? WHERE state = 'out' AND place IS NULL"
		else "UPDATE xel_vehicles SET state = ?, fee = ?, place = NULL WHERE state = 'out'", {
		state,
		state == "impound" and Config.vehicles.impoundFee or 0,
	})
	return true
end

-- The one table of a row just read.
local function keep(row)
	local v = alive[row.id]
	if not v then
		v = Core.db.plain(row)
		alive[v.id] = v
	end
	return v
end

local arrive -- (v): one left in the street before a restart, whose turn hasn't come yet, is put back now

-- Waits. A vehicle by id.
local function find(id: any)
	local n = type(id) == "number" and XEL.int(id, 1)
	if not n then
		return nil, "not_found"
	end
	local v = alive[n]
	if not v then
		local row, why = Core.db.one(`SELECT {COLUMNS} FROM xel_vehicles WHERE id = ?`, { n })
		if not row then
			return nil, why or "not_found"
		end
		v = keep(row)
	end
	if v.deleted then
		return nil, "not_found"
	end
	arrive(v)
	return v
end

function Vehicles.get(id)
	local v, why = find(id)
	if not v then
		return nil, why
	end
	return public(v)
end

function Vehicles.byPlate(plate: any)
	if type(plate) ~= "string" or #plate > 20 then
		return nil, "not_found"
	end
	local row, why = Core.db.one(`SELECT {COLUMNS} FROM xel_vehicles WHERE plate = ?`, { plate:upper() })
	if not row then
		return nil, why or "not_found"
	end
	local v = keep(row)
	if v.deleted then
		return nil, "not_found"
	end
	arrive(v)
	return public(v)
end

-- Waits the first time for each person; after that it is in memory.
function Vehicles.list(citizenid: string)
	local mine = owned[citizenid]
	if not mine then
		local rows, why = Core.db.all(`SELECT {COLUMNS} FROM xel_vehicles WHERE citizenid = ? ORDER BY label, id LIMIT 200`, { citizenid })
		if not rows then
			return nil, why
		end
		-- Another read for the same person may have come back during the wait: the first one counts.
		mine = owned[citizenid]
		if not mine then
			mine = {}
			for _, row in rows do
				-- The same table as anyone else's who holds it: what changed in memory meanwhile is in it.
				local v = keep(row)
				if v.citizenid == citizenid and not v.deleted then
					mine[v.id] = v
					owner_of[v.id] = citizenid
				end
			end
			owned[citizenid] = mine
		end
	end
	for _, v in table.clone(mine) do
		arrive(v)
	end
	local sorted = {}
	for _, v in mine do
		if v.citizenid == citizenid and not v.deleted then
			table.insert(sorted, v)
		end
	end
	table.sort(sorted, function(a, b)
		if a.label ~= b.label then
			return a.label < b.label
		end
		return a.id < b.id
	end)
	local list = {}
	for i = 1, math.min(#sorted, 200) do
		list[i] = public(sorted[i])
	end
	return list
end

-- "Coquette 4", "coquette_4" and "coquette4" are one name.
local function plain(name: string): string
	return (name:lower():gsub("[^%w]", ""))
end

local named = {} -- plain name -> {model, label}
for name, entry in Config.vehicleModels or {} do
	if type(entry) == "table" and type(entry.model) == "string" then
		named[plain(name)] = entry
	else
		print(`config/vehicles.luau: "{name}" needs a model and a label`)
	end
end

-- A model by its name in config/vehicles.luau or by its hash: the hash, and the name's
-- label. Nil when it is neither.
local function good_model(model: any): (string?, string?)
	if type(model) ~= "string" or #model > 40 then
		return nil
	end
	local entry = named[plain(model)]
	local label = entry and entry.label
	local hex = (entry and entry.model or model):lower():gsub("^0x", "")
	if #hex < 1 or #hex > 16 or not hex:match("^%x+$") or hex:match("^0+$") then
		return nil
	end
	return hex, label
end

-- Up to five names like this one: those that begin so, then those that have it inside.
function Vehicles.like(text: string)
	local wanted = plain(text:sub(1, 40))
	local first, second = {}, {}
	for name in named do
		local at = wanted ~= "" and name:find(wanted, 1, true)
		if at then
			table.insert(at == 1 and first or second, name)
		end
	end
	table.sort(first)
	table.sort(second)
	table.move(second, 1, #second, #first + 1, first)
	return table.move(first, 1, math.min(5, #first), 1, {})
end

-- Waits. A plate nobody has, held until it is written; nil and why.
local function free_plate(wanted: string?)
	for _ = 1, wanted and 1 or 8 do
		local plate = wanted or Core.randomPlate()
		if not taking[plate] then
			taking[plate] = true
			local found, why = Core.db.scalar("SELECT count(*) FROM xel_vehicles WHERE plate = ?", { plate })
			if found == 0 then
				return plate
			end
			taking[plate] = nil
			if why then
				return nil, why
			end
		end
	end
	return nil, "plate_taken"
end

-- Waits. A new vehicle in a character's name, parked in a garage. With a price it
-- is a purchase: the money and the papers are saved together, or neither is.
function Vehicles.create(c, model: any, options: any, price: number?, account: any, source: string?)
	options = type(options) == "table" and options or {}
	local hex, name = good_model(model)
	if not hex then
		return nil, "unknown_model"
	end
	local wanted = options.plate and Core.cleanText(options.plate, 2, 8)
	if options.plate and not (wanted and wanted:match("^[%w ]+$")) then
		return nil, "invalid_plate"
	end
	local label = Core.cleanText(options.label, 1, 40) or name or "Vehicle"
	local plate, why = free_plate(wanted and wanted:upper())
	if not plate then
		return nil, why
	end
	-- From here to the end nothing waits.
	local v = {
		id = last_id + 1,
		plate = plate,
		citizenid = c.citizenid,
		model = hex,
		label = label,
		garage = Core.cleanText(options.garage, 1, 40) or "central",
		state = "stored",
		fee = 0,
		odometer = 0,
	}
	local ok
	ok, why = Core.db.atomic(function()
		if price and price > 0 then
			local paid, reason = Core.money.remove(c, account, price, "vehicle: " .. label, source or "xel_core")
			if not paid then
				return nil, reason
			end
		end
		Core.db.append(
			"INSERT INTO xel_vehicles(id, plate, citizenid, model, label, garage, state, fee, created_at) VALUES(?, ?, ?, ?, ?, ?, 'stored', 0, ?) ON CONFLICT DO NOTHING",
			{ v.id, v.plate, v.citizenid, v.model, v.label, v.garage, os.time() }
		)
		return true
	end)
	-- Reads wait for writes asked before them, so the plate is safe from now on.
	taking[plate] = nil
	if not ok then
		return nil, why
	end
	last_id = v.id
	alive[v.id] = v
	note(v)
	return public(v)
end

-- The game paints each car it makes as it likes. What it looks like is read off the first
-- time (platform build 193), and put back on every time it comes out.
local function remember_looks(v): boolean
	if not v.object or v.held or v.dressing or type(car_looks) ~= "function" then
		return false
	end
	local looks = car_looks(v.object)
	local ok, text = pcall(json.encode, looks)
	if type(looks) ~= "table" or not looks.kit or looks.kit == "0" or not ok or #text > 12000 then
		return false -- not read by the owner's game yet
	end
	v.looks = text
	return true
end

-- While a script tries colours and parts on a vehicle that is out, what it looks like isn't
-- kept: put away in the middle of it, it comes back as it was before. Let go of, it is kept
-- as it is then. False for a vehicle without papers.
function Vehicles.holdLooks(object: any, on: boolean): boolean
	local v = out[object]
	if not v then
		return false
	end
	if not on then
		v.held = nil
	end
	if v.dressing then
		v.dressing(true) -- now: later, its own looks would go over what the script tries
	end
	if remember_looks(v) then
		save(v)
	end
	if on then
		v.held = true
	end
	return true
end

-- Its plate, on the vehicle itself in every game, with a platform that draws it. Letters, digits and spaces only: with
-- anything else in `vehicles.plate`, the game's own plate stays.
local function put_plate(v)
	if type(entity_data) == "table" and type(entity_data.set) == "function" and type(v.plate) == "string" and v.plate:match("^[%w ]+$") then
		entity_data.set(v.object, "plate", v.plate:upper())
	end
end

local WAIT_READ = 15 -- seconds their game has to read a vehicle that comes out, before it is given its looks all the same

local function put_looks(v)
	if type(set_car_looks) ~= "function" then
		return
	end
	local object = v.object
	if v.looks then
		local ok, looks = pcall(json.decode, v.looks)
		if not ok or type(looks) ~= "table" then
			return
		end
		-- Once their game has read the car: before, that first reading may come after ours and take its place, and would then
		-- be kept as what the vehicle looks like.
		local tries = 0
		local function dress(at_once: boolean?)
			tries += 1
			if v.object ~= object or not v.dressing then
				return
			end
			local read = type(car_looks) == "function" and car_looks(object)
			if not at_once and (not read or read.kit == "0") and tries < WAIT_READ * 4 then
				set_timeout(250, function()
					dress()
				end)
				return
			end
			v.dressing = nil
			local done, why = set_car_looks(object, looks)
			if not done then
				Core.debug(`looks of vehicle {v.id}: {why}`)
			end
		end
		v.dressing = dress
		dress()
		return
	end
	-- New: their game needs a moment to read it.
	local tries = 0
	local function try()
		tries += 1
		if v.object ~= object or v.looks then
			return
		end
		if remember_looks(v) then
			save(v)
		elseif tries < 6 then
			set_timeout(5000, try)
		end
	end
	set_timeout(4000, try)
end

local function bring_in(v, state: string, fee: number)
	if v.object then
		remember_looks(v)
		remove_object(v.object)
		out[v.object] = nil
	end
	known[v.id] = nil
	v.object, v.holder, v.position, v.held, v.last = nil, nil, nil, nil, nil
	v.street, v.place, v.spot, v.used, v.leftAt = nil, nil, nil, nil, nil
	v.state, v.fee = state, fee
	save(v)
end

local function occupied(v): boolean
	for _, p in players() do
		if type(p.car) == "table" and p.car.object == v.object then
			return true
		end
	end
	return false
end

-- Where a car stands, as the game that runs it says; nil for one that is gone, or in a place of its own (an instance).
local function spot_of(object: number)
	local o = type(thing) == "function" and thing(object) or nil
	local at, heading = o and Core.point(o.pos), o and o.heading
	if not o and stays then
		o = world_car.get(object) -- nobody is near: the server keeps it
		at, heading = o and Core.point(o), o and o.heading
	end
	if not at or (o.zone or 0) ~= 0 then
		return nil
	end
	return { x = at.x, y = at.y, z = at.z, heading = tonumber(heading) or 0 }
end

-- The papers of one that stands in the street, now.
local function write_place(v, at)
	v.leftAt = os.time()
	v.position = Core.point(at)
	v.place = json.encode({ x = at.x, y = at.y, z = at.z, heading = at.heading, at = v.leftAt })
end

-- Makes it as a car of the world's own, standing there with its doors locked: nobody is in it, it has just been made.
-- `many`: one of thousands after a restart. No timer for its looks, as the platform allows a script 1024 of them at once.
local function stand(v, at, many: boolean?): boolean
	local ok, looks = pcall(json.decode, v.looks or "")
	local props = ok and type(looks) == "table" and looks.kit and looks.parts and { kit = looks.kit, parts = looks.parts, dirt = looks.dirt } or nil
	local def = { model = v.model, x = at.x, y = at.y, z = at.z, heading = at.heading, props = props }
	local called, object = pcall(world_car.create, def)
	if not called then
		def.props = nil -- looks it doesn't take: they are put on after
		called, object = pcall(world_car.create, def)
	end
	if not called or type(object) ~= "number" then
		Core.debug(`vehicle {v.id} can't stay in the street: {object}`)
		return false
	end
	v.object, v.holder, v.state, v.fee, v.street, v.used = object, nil, "out", 0, true, nil
	v.position, v.leftAt = Core.point(at), v.leftAt or os.time()
	out[object], known[v.id] = v, v
	put_plate(v)
	if not def.props and not many then
		put_looks(v)
	elseif not def.props and props and type(set_car_looks) == "function" then
		pcall(set_car_looks, object, looks)
	end
	if type(car_lock) == "function" then
		car_lock(object, true)
	end
	emit("xel:vehicleParked", public(v))
	return true
end

-- At most so many for each owner: the one left longest ago goes back to its garage.
local function thin_out(citizenid: string)
	local theirs = {}
	for _, v in known do
		if v.street and v.citizenid == citizenid and not occupied(v) then
			table.insert(theirs, v)
		end
	end
	table.sort(theirs, function(a, b)
		return (a.leftAt or 0) > (b.leftAt or 0)
	end)
	for i = math.max(tonumber(street.max) or 1, 0) + 1, #theirs do
		bring_in(theirs[i], "stored", 0)
	end
end

-- Whoever took it out has gone, and nobody is in it: it stays where it is. False when it can't.
local function leave_there(v): boolean
	local at = stays and (spot_of(v.object) or v.spot)
	if not at then
		return false
	end
	remember_looks(v)
	remove_object(v.object) -- the platform has done it already, if they left the server
	out[v.object] = nil
	v.object, v.held, v.last = nil, nil, nil
	write_place(v, at)
	if not stand(v, at) then
		return false
	end
	save(v)
	thin_out(v.citizenid)
	return true
end

-- After a restart: those left in the street are there again, all of them, a few at a time so that nobody waits for it. Until
-- its turn comes one is "out" in the papers, with no car yet: whoever asks for it (its owner's garage or phone, a script, the
-- staff) brings its turn forward, so it is never there twice nor said to be nowhere. The platform keeps so many cars for one
-- resource (1024 on build 215): the rest wait in their garage.
local PAGE, AT_ONCE, EVERY = 250, 50, 250 -- papers read together; put back together, and milliseconds between
local sent_home = 0

function arrive(v)
	if v.state ~= "out" or v.object or not v.place or v.deleted then
		return
	end
	local ok, at = pcall(json.decode, v.place)
	local point = ok and type(at) == "table" and Core.point(at) or nil
	v.leftAt = point and tonumber(at.at) or nil
	local hours = tonumber(street.hours)
	if hours and v.leftAt and os.time() - v.leftAt > hours * 3600 then
		return bring_in(v, "impound", Config.vehicles.impoundFee)
	end
	if not point or not stand(v, { x = point.x, y = point.y, z = point.z, heading = tonumber(at.heading) or 0 }, true) then
		sent_home += 1
		return bring_in(v, "stored", 0)
	end
	if owned[v.citizenid] then
		thin_out(v.citizenid) -- they are back, and may have left another one meanwhile
	end
end

function Vehicles.putBack()
	if not stays then
		return
	end
	XEL.thread(function()
		local last = 0
		while true do
			local rows = Core.db.all(`SELECT {COLUMNS} FROM xel_vehicles WHERE state = 'out' AND place IS NOT NULL AND id > ? ORDER BY id LIMIT {PAGE}`, { last })
			if not rows then
				XEL.wait(5000) -- the database didn't answer: the same page again
				continue
			end
			-- Held from now on: one that changes before its turn changes here too.
			local page = {}
			for i, row in rows do
				page[i] = keep(row)
				last = row.id
			end
			for i, v in page do
				arrive(v)
				if i % AT_ONCE == 0 then
					XEL.wait(EVERY)
				end
			end
			if #rows < PAGE then
				break
			end
		end
		if sent_home > 0 then
			print(`vehicles: {sent_home} of those left in the street had no room there any more: they are in their garage`)
		end
	end)
end

-- Once a second. `in_use`: object -> true, somebody sits in it.
local swept = 0
local function look_after(in_use)
	for object, v in table.clone(out) do
		if not v.street then
			v.spot = spot_of(object) or v.spot -- also while it is driven: its driver may be cut off
		elseif in_use[object] then
			v.used = true
		elseif v.used then
			v.used = nil -- somebody drove it and got out
			local at = spot_of(object)
			if at then
				write_place(v, at)
				save(v)
			end
		end
	end
	local hours = tonumber(street.hours)
	if hours and now() - swept >= 60 then
		swept = now()
		for _, v in table.clone(known) do
			if v.street and not in_use[v.object] and os.time() - (v.leftAt or 0) > hours * 3600 then
				bring_in(v, "impound", Config.vehicles.impoundFee)
			end
		end
	end
end

-- Taken away by the platform or another script, and not only because nobody is near.
if stays then
	on("object_removed", function(object, _, parked)
		local v = not parked and out[object]
		if v and v.street then
			bring_in(v, "stored", 0)
		end
	end)
end

-- The platform only takes a car away once it is empty: whoever sits in it is put
-- down beside it.
local function empty(object): boolean
	local any = false
	for _, p in players() do
		if type(p.car) == "table" and p.car.object == object then
			any = true
			net.emit(p.id, "xel:body:getOut")
		end
	end
	return any
end

-- Waits. Brings a stored vehicle out near a player.
-- Cars without papers that staff asked for (/car): object -> {source, position}.
local loose = {}

-- Nobody stands there and no vehicle the core knows of was left there. `gone`: one about to be taken away.
local function free(at, gone): boolean
	for object, v in out do
		if object ~= gone and v.position and XEL.distance(v.position, at) < 4 then
			return false
		end
	end
	for _, l in loose do
		if l.position and XEL.distance(l.position, at) < 4 then
			return false
		end
	end
	-- And the others': service vehicles, those of a job, one from the street that somebody drove there.
	if type(objects) == "function" then
		for _, o in objects() do
			if o.kind == "vehicle" and o.id ~= gone and o.pos and XEL.distance(o.pos, at) < 4 then
				return false
			end
		end
	end
	for _, p in players() do
		if p.pos and XEL.distance(p.pos, at) < 3 then
			return false
		end
	end
	return true
end

function Vehicles.takeOut(source: number, id: any, options: any)
	local s = Core.sessions[source]
	local v, why = find(id)
	if not v then
		return nil, why
	end
	if not s or not s.character or Core.sessions[source] ~= s then
		return nil, "offline"
	end
	if v.state == "impound" then
		return nil, "impounded"
	end
	if v.state == "out" then
		return nil, "already_out"
	end
	local holder = s.character.citizenid
	local before
	for _, other in known do
		if other.holder == holder then
			if occupied(other) then
				return nil, "too_many_out"
			end
			before = other
		end
	end
	options = type(options) == "table" and options or {}
	local at, heading = options.at and Core.point(options.at), options.heading
	if type(options.spots) == "table" then
		at = nil
		for _, spot in options.spots do
			local point = Core.point(spot.at)
			if point and free(point, before and before.object) then
				at, heading = point, spot.heading
				break
			end
		end
		if not at then
			return nil, "no_space"
		end
	end
	if before then
		remember_looks(before) -- the platform takes it away with the next line
	end
	local object
	if at then
		object = spawn_car(source, v.model, {
			handoff = true,
			at = { at.x, at.y, at.z },
			heading = tonumber(heading) or 0,
		})
	else
		object = spawn_car(source, v.model, { handoff = true })
	end
	if not object then
		return nil, "no_space"
	end
	if before then
		-- Left somewhere with nobody in it: the platform has just taken it away.
		bring_in(before, "stored", 0)
	end
	v.object, v.holder, v.takenAt, v.state, v.fee = object, holder, now(), "out", 0
	local p = player(source)
	v.position = at or (p and Core.point(p.pos)) or nil
	out[object], known[v.id] = v, v
	put_plate(v)
	put_looks(v)
	save(v)
	return public(v)
end

-- The vehicle a player is in, if it has papers.
function Vehicles.of(source: number)
	local p = player(source)
	return p and type(p.car) == "table" and out[p.car.object] or nil
end

-- Where the server last knew a shared car to be, and the zone of who sits in it: someone inside says it best, else
-- where it was taken out or last left. Nil: a car the server knows nothing of, such as the game's own traffic.
function Vehicles.where(object: number)
	for _, p in players() do
		if type(p.car) == "table" and p.car.object == object and p.pos then
			return p.pos, p.zone
		end
	end
	local known = out[object] or loose[object]
	return known and known.position or nil, nil
end

-- Waits. Any vehicle of the game, for someone of the staff: no papers, gone when they
-- leave or /dv. Staff may have as many as they ask for, beside their own vehicle: a plain
-- car of the platform, not one handed over (handoff), which would take the empty ones
-- before it. The platform stops at 16 things for each player: then "no_space".
function Vehicles.spawn(source: number, model: any)
	local s = Core.sessions[source]
	local hash, label = good_model(model)
	if not hash then
		return nil, "unknown_model"
	end
	if not s or not s.character then
		return nil, "offline"
	end
	local object = spawn_car(source, hash)
	if not object then
		return nil, "no_space"
	end
	local p = player(source)
	loose[object] = { source = source, position = p and Core.point(p.pos) }
	return { label = label or hash, model = hash }
end

-- For the staff: takes cars away, with or without someone in them. Without a radius,
-- the one they sit in or the nearest within 10 metres; with one, all of them. Those with
-- papers go back to their garage. How many went, and the last one's {label, garage}.
-- The game's own traffic isn't the server's to take.
function Vehicles.takeAway(source: number, radius: number?)
	local me = player(source)
	if not me or not me.pos then
		return nil, "offline"
	end
	local found = {} -- object -> distance
	for object, v in out do
		found[object] = XEL.distance(v.position, me.pos)
	end
	for object, l in loose do
		found[object] = XEL.distance(l.position, me.pos)
	end
	for _, p in players() do
		if type(p.car) == "table" and p.car.object and p.pos and p.zone == me.zone then
			found[p.car.object] = XEL.distance(p.pos, me.pos)
		end
	end
	local gone = {}
	if radius then
		for object, d in found do
			if d <= radius then
				table.insert(gone, object)
			end
		end
	elseif type(me.car) == "table" then
		gone[1] = me.car.object
	else
		local least = 10
		for object, d in found do
			if d <= least then
				gone[1], least = object, d
			end
		end
	end
	local count, last = 0, nil
	for _, object in gone do
		local v = out[object]
		empty(object)
		if v then
			bring_in(v, "stored", 0)
			last = { label = v.label, garage = v.garage }
			count += 1
		elseif remove_object(object) then
			count += 1
		end
		loose[object] = nil
	end
	if count == 0 then
		return nil, "no_car"
	end
	return count, last
end

-- Puts away the vehicle a player drives, with everyone in it put down beside it. Or, for
-- someone on foot, the empty one `id` standing near them. With an id, never another one.
function Vehicles.store(source: number, garage: any, id: any)
	local p = player(source)
	if not p then
		return nil, "offline"
	end
	if type(p.car) ~= "table" then
		local v = type(id) == "number" and known[id]
		if not v then
			return nil, "not_in_vehicle"
		end
		if occupied(v) then
			return nil, "occupied"
		end
		if XEL.distance(v.position, p.pos) > 30 then
			return nil, "too_far"
		end
		v.garage = Core.cleanText(garage, 1, 40) or v.garage
		bring_in(v, "stored", 0)
		return public(v)
	end
	local v = out[p.car.object]
	if not v or (id ~= nil and v.id ~= id) then
		return nil, "not_owned"
	end
	if not p.car.driver then
		return nil, "not_driver"
	end
	v.garage = Core.cleanText(garage, 1, 40) or v.garage
	empty(v.object)
	bring_in(v, "stored", 0)
	emit("xel:vehicleStored", source, public(v))
	return public(v)
end

function Vehicles.impound(id, fee, note)
	local v, why = find(id)
	if not v then
		return nil, why
	end
	v.note = Core.cleanText(note, 1, 100)
	bring_in(v, "impound", XEL.int(fee or Config.vehicles.impoundFee, 0, Config.money.max) or Config.vehicles.impoundFee)
	return public(v)
end

function Vehicles.release(id, garage)
	local v, why = find(id)
	if not v then
		return nil, why
	end
	if v.state ~= "impound" then
		return nil, "not_impounded"
	end
	v.garage, v.note = Core.cleanText(garage, 1, 40) or v.garage, nil
	bring_in(v, "stored", 0)
	return public(v)
end

-- Brings in one that is out, wherever it is.
function Vehicles.recall(id, garage)
	local v, why = find(id)
	if not v then
		return nil, why
	end
	if v.state ~= "out" then
		return nil, "not_out"
	end
	v.garage = Core.cleanText(garage, 1, 40) or v.garage
	bring_in(v, "stored", 0)
	return public(v)
end

-- `to`: a character that exists (the caller has looked).
function Vehicles.transfer(id, to: string)
	local v, why = find(id)
	if not v then
		return nil, why
	end
	v.citizenid = to
	save(v)
	return public(v)
end

function Vehicles.delete(id)
	local v, why = find(id)
	if not v then
		return nil, why
	end
	v.deleted = true
	bring_in(v, "stored", 0)
	return true
end

-- How far it has gone, the way the server sees its driver go. Nothing their game says about it is asked for.
local FASTEST = 150 -- metres a second: someone further away than that was moved, and didn't drive
local function drive(v, p)
	local last, pos = v.last, Core.point(p.pos)
	v.last = pos and { source = p.id, zone = p.zone, pos = pos, at = now() } or nil
	if not pos or not last or last.source ~= p.id or last.zone ~= p.zone then
		return
	end
	local way = XEL.distance(last.pos, pos)
	if way < 0.3 or way > FASTEST * (now() - last.at) + 5 then
		return
	end
	v.odometer += way
	v.unsaved = (v.unsaved or 0) + way
	if v.unsaved > 1000 then
		v.unsaved = 0
		save(v)
	end
end

-- Those in it see it on their screen, to a tenth of a kilometre.
local shown = {} -- player number -> the last they were told
local function show_way(source: number, v)
	local way = v and math.floor(v.odometer / 100) / 10 or false
	if shown[source] ~= way and (way or shown[source] ~= nil) then
		shown[source] = way or nil
		net.emit(source, "xel:client:vehicle", { odometer = way })
	end
end

-- Who sits in what: once a second.
function Vehicles.watch()
	local here, in_use = {}, {}
	for _, p in players() do
		if type(p.car) == "table" and p.car.object then
			in_use[p.car.object] = true
			local v = out[p.car.object]
			if v and p.pos then
				v.position = Core.point(p.pos) or v.position
				if p.car.driver then
					drive(v, p)
				end
			elseif loose[p.car.object] and p.pos then
				loose[p.car.object].position = Core.point(p.pos) or loose[p.car.object].position
			end
		end
		local s = Core.sessions[p.id]
		if s and s.character then
			local object = type(p.car) == "table" and p.car.object or nil
			here[p.id] = object
			show_way(p.id, object and out[object])
			local before = seats[p.id]
			if object ~= before then
				if before and out[before] then
					if out[before].unsaved then
						out[before].unsaved = nil
						save(out[before])
					end
					emit("xel:vehicleLeft", p.id, public(out[before]))
				end
				if object and out[object] then
					emit("xel:vehicleEntered", p.id, public(out[object]), p.car.driver == true)
				end
			end
		end
	end
	seats = here
	if stays then
		look_after(in_use)
	end
	for source in shown do
		if not here[source] then
			shown[source] = nil -- they left
		end
	end
end

-- Whoever took it out has gone. The platform leaves a car to those still in it and
-- takes an empty one away; the papers follow once nobody is in it.
function Vehicles.holderLeft(citizenid: string, source: number?)
	for object, l in loose do
		if l.source == source then
			loose[object] = nil
			remove_object(object)
		end
	end
	local left = now()
	-- One they had left in the street before, and drove today: it is locked again behind them.
	for _, v in known do
		if v.street and v.citizenid == citizenid and not occupied(v) and type(car_lock) == "function" then
			car_lock(v.object, true)
		end
	end
	local function settle()
		local waiting = false
		for _, v in table.clone(known) do
			-- Not one they took out since, having come straight back.
			if v.holder == citizenid and v.takenAt <= left then
				if occupied(v) then
					waiting = true
				elseif leave_there(v) then
					continue
				elseif Config.vehicles.onLeave == "impound" then
					bring_in(v, "impound", Config.vehicles.impoundFee)
				else
					bring_in(v, "stored", 0)
				end
			end
		end
		if waiting then
			set_timeout(10000, settle)
		end
	end
	set_timeout(3000, settle)
end
