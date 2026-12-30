-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Trunks and gloveboxes: stashes of xel_core, named after the vehicle's plate so that what is inside goes with the car,
-- through garages, sales and restarts. A vehicle without papers gets one named after its number in the shared world,
-- emptied when the vehicle goes.
--
-- Everything is decided here: where the player stands (at the boot of the vehicle, as the server last saw both), which seat
-- they sit in, and whether they may. Items move only through the core's stash, so nothing is made twice.

local record = player -- the platform's player(id): below, `player` is a character
local thing = object -- the platform's object(id)
local english = Config.text.en

-- For a config.luau from before the front boots.
local FRONT = { "thrax" }
local later = {
	en = { notFront = "Go round to the front of the vehicle: its boot is there." },
	fr = { notFront = "Passez à l'avant du véhicule : son coffre est là." },
}

local function say(key: string, values): string
	local lang = XEL.language(Config.locale)
	local text = (Config.text[lang] or english)[key] or english[key] or (later[lang] or later.en)[key]
	return (text:gsub("{(%w+)}", values or {}))
end

---------------------------------------------------------------------------
-- Sizes
---------------------------------------------------------------------------

-- Model hash (lower case hex) -> kind, -> its own size, and -> its name. Made once xel_core can say which name is which
-- hash.
local kinds, own_sizes, labels = nil, nil, {}
local ends = {} -- and -> where its boot is: "front", or "either" when nobody has looked yet. Not in it: at the back

local function hex(text: any): string?
	return type(text) == "string" and text:match("^%x+$") and text:lower() or nil
end

local function index()
	if kinds then
		return
	end
	local names = call("xel_core", "vehicleModels")
	if type(names) ~= "table" then
		return
	end
	local function hashes(name: string)
		local entry = names[name] or names[name:lower()]
		local model = type(entry) == "table" and hex(entry.model)
		return model or hex(name)
	end
	kinds, own_sizes = {}, {}
	for _, entry in names do
		local model = type(entry) == "table" and hex(entry.model)
		if model and type(entry.label) == "string" then
			labels[model] = labels[model] or entry.label
		end
	end
	for kind, list in Config.classes or {} do
		for _, name in list do
			local model = type(name) == "string" and hashes(name)
			if model then
				kinds[model] = kind
			end
		end
	end
	for where, list in { either = Config.either or {}, front = Config.front or FRONT } do
		for _, name in list do
			local model = type(name) == "string" and hashes(name)
			if model and ends[model] ~= "front" then
				ends[model] = where
			end
		end
	end
	for name, size in Config.models or {} do
		local model = type(name) == "string" and hashes(name)
		if model then
			own_sizes[model] = size
		end
	end
end

-- {slots, maxWeight, glovebox?} of a model, or nil when it has none.
local function size_of(model: string?)
	index()
	model = hex(model)
	local size
	if model and own_sizes and own_sizes[model] ~= nil then
		size = own_sizes[model]
	else
		size = Config.sizes[(model and kinds and kinds[model]) or Config.default]
	end
	if type(size) ~= "table" or not XEL.int(size.slots, 1) or not XEL.int(size.maxWeight, 1) then
		return nil
	end
	return size
end

local function glovebox_of(model: string?)
	local size = size_of(model)
	if not size or size.glovebox == false then
		return nil
	end
	return Config.glovebox
end

---------------------------------------------------------------------------
-- Which vehicle it is
---------------------------------------------------------------------------

local cars = {} -- shared car number -> papers of the owned vehicle it was last seen to be
local nothing = {} -- shared car number -> when it was found to have no papers

local function learn(v)
	if type(v) == "table" and v.state == "out" and type(v.object) == "number" then
		cars[v.object] = v
		nothing[v.object] = nil
	end
end

XEL.on("vehicleEntered", function(_, v)
	learn(v)
end)

XEL.on("playerLoaded", function(player)
	for _, v in player:getVehicles() or {} do
		learn(v)
	end
end)

XEL.on("ready", function()
	table.clear(cars)
	table.clear(nothing)
end)

-- Waits. The papers of shared car `object` as they are now, or nil for a vehicle that has none.
local function papers_of(object: number)
	local known = cars[object]
	if known then
		local v, why = XEL.vehicles.get(known.id)
		if v and v.state == "out" and v.object == object then
			cars[object] = v
			return v
		elseif not v and why ~= "not_found" then
			return known -- no answer isn't a no
		end
		cars[object] = nil
	end
	-- Taken out from a garage and nobody has sat in it yet: those who play are asked once in a while.
	if nothing[object] and now() - nothing[object] < 10 then
		return nil
	end
	for _, p in XEL.getPlayers() do
		for _, v in p:getVehicles() or {} do
			learn(v)
		end
	end
	if cars[object] then
		return cars[object]
	end
	nothing[object] = now()
	return nil
end

---------------------------------------------------------------------------
-- Who may
---------------------------------------------------------------------------

local function able(player): boolean
	return player.source ~= nil
		and XEL.getPlayer(player.source) == player
		and not player.metadata.isDead
		and not player.metadata.cuffed
end

local function locked(object: number): boolean
	if type(car_locked) == "function" then
		local ok, on = pcall(car_locked, object)
		if ok and on == true then
			return true
		end
	end
	return type(entity_data) == "table" and entity_data.get(object, "locked") == true
end

-- xel_keys, when it runs: true (a key), false (none, for a vehicle it knows) or nil (it knows nothing of it).
local function key(player, object: number): boolean?
	local has = call("xel_keys", "hasKey", player.source, object)
	if type(has) == "boolean" then
		return has
	end
	return nil
end

-- Nil when they may open what is in vehicle `object` (`v`: its papers or nil), else what to tell them.
local function refused(player, object: number, v): string?
	if Config.staff ~= "" and player:can(Config.staff) then
		return nil
	end
	local job = player.job
	if job.onDuty == true and job.type ~= nil and table.find(Config.police, job.type) then
		return nil
	end
	local has = key(player, object)
	if v then
		-- Locked or not, an owned vehicle's boot is shut to whoever has no key.
		return if v.citizenid == player.citizenid or has == true then nil else "locked"
	end
	return if has == false or (has == nil and locked(object)) then "locked" else nil
end

---------------------------------------------------------------------------
-- Where they are
---------------------------------------------------------------------------

local function flat(a, b): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + ((a.z or 0) - (b.z or 0)) ^ 2)
end

-- Nil when player `source` stands at the boot of shared car `object`, and whether that is its front; else what to tell
-- them. The heading is the game's: degrees counter-clockwise from the north, so the car looks along (-sin, cos).
local function at_boot(source: number, object: number): (string?, boolean?)
	local o, p = thing(object), record(source)
	if type(o) ~= "table" or o.kind ~= "vehicle" or type(o.pos) ~= "table" then
		return "noVehicle"
	end
	if not p or not p.pos or (o.zone ~= nil and p.zone ~= nil and o.zone ~= p.zone) or flat(p.pos, o.pos) > Config.reach then
		return "noVehicle"
	end
	if type(p.car) == "table" then
		return "inVehicle"
	end
	index()
	local where = ends[hex(o.model) or ""]
	local heading = tonumber(o.heading)
	if heading then
		local h = math.rad(heading)
		local along = (p.pos.x - o.pos.x) * -math.sin(h) + (p.pos.y - o.pos.y) * math.cos(h)
		if where ~= nil and along >= Config.behind then
			return nil, true
		elseif where == "front" then
			return "notFront"
		elseif along > -Config.behind then
			return "notBehind"
		end
	end
	return nil, where == "front"
end

-- The shared car whose boot they stand at; else the nearest one's reason.
local function trunk_here(source: number): (number?, string?)
	local p = record(source)
	if not p or not p.pos then
		return nil, "noVehicle"
	end
	if type(p.car) == "table" then
		return nil, "inVehicle"
	end
	local best, best_d, why = nil, math.huge, "noVehicle"
	for _, o in objects() do
		if o.kind == "vehicle" and type(o.pos) == "table" and (o.zone == nil or p.zone == nil or o.zone == p.zone) then
			local d = flat(p.pos, o.pos)
			if d <= Config.reach and d < best_d then
				local no = at_boot(source, o.id)
				if not no then
					best, best_d = o.id, d
				elseif not best then
					why = no
				end
			end
		end
	end
	return best, if best then nil else why
end

-- The shared car they sit in at a seat of the glovebox, or nil and what to tell them.
local function front_seat(source: number): (number?, string?)
	local p = record(source)
	local car = p and type(p.car) == "table" and p.car
	if not car or type(car.object) ~= "number" then
		return nil, "notInVehicle"
	end
	local seats = Config.glovebox.seats or { -1 }
	if car.driver == true then
		return if table.find(seats, -1) then car.object else nil, "frontSeat"
	end
	local o = thing(car.object)
	for _, who in (type(o) == "table" and type(o.occupants) == "table" and o.occupants) or {} do
		if type(who) == "table" and who.player == source and who.seat ~= -1 and table.find(seats, who.seat) then
			return car.object
		end
	end
	return nil, "frontSeat"
end

---------------------------------------------------------------------------
-- Vehicles without papers
---------------------------------------------------------------------------

-- Shared car number -> its model, for those whose stashes we made. Kept in the store, so that a restart of this
-- resource keeps them and a restart of the server, whose numbers start again, empties them.
local street = {}
local can_store = type(store) == "table" and type(store.get) == "function"

local function stash_ids(object: number): { string }
	return { `trunk:tmp:{object}`, `glovebox:tmp:{object}` }
end

local function save_street()
	if can_store then
		local list = {}
		for object, model in street do
			list[tostring(object)] = model
		end
		pcall(store.set, "street", list)
	end
end

local function empty(object: number)
	street[object] = nil
	save_street()
	XEL.thread(function()
		for _, id in stash_ids(object) do
			XEL.call("inventory.clear", id)
		end
	end)
end

on("object_removed", function(id, _, parked)
	if street[id] and not parked then
		empty(id)
	end
end)

-- What was saved: still there with the same model, it is the same vehicle; else it is gone.
XEL.thread(function()
	local saved = can_store and store.get("street")
	for key_, model in (type(saved) == "table" and saved) or {} do
		local object = tonumber(key_)
		if object then
			local o = thing(object)
			if type(o) == "table" and o.model == model then
				street[object] = model
			else
				for _, id in stash_ids(object) do
					XEL.call("inventory.clear", id)
				end
			end
		end
	end
	save_street()
end)

---------------------------------------------------------------------------
-- The boot, in the game
---------------------------------------------------------------------------

local boots = {} -- shared car number -> {until, who = {source -> true}}

local function boot(object: number, open: boolean)
	local o = thing(object)
	if type(o) == "table" and type(o.owner) == "number" then
		net.emit(o.owner, "xel_trunk:boot", object, open)
	end
end

local function lift(object: number, source: number)
	if not Config.boot then
		return
	end
	-- A lid in front may be the "hood" of the platform: open already, there is nothing to lift.
	local _, front = at_boot(source, object)
	local o = front and thing(object)
	if type(o) == "table" and type(o.doors) == "table" and table.find(o.doors, "hood") then
		return
	end
	local b = boots[object]
	if not b then
		b = { who = {} }
		boots[object] = b
	end
	b.till = now() + Config.bootSeconds
	b.who[source] = true
	boot(object, true)
end

set_interval(1000, function()
	for object, b in boots do
		for source in b.who do
			if not XEL.getPlayer(source) or at_boot(source, object) ~= nil then
				b.who[source] = nil
			end
		end
		if next(b.who) == nil or now() >= b.till or not thing(object) then
			boots[object] = nil
			boot(object, false)
		end
	end
end)

---------------------------------------------------------------------------
-- Opening
---------------------------------------------------------------------------

local opening = {} -- player number -> true while their stash is being opened

local function open(player, object: number, kind: string)
	local source = player.source
	if opening[source] then
		return
	end
	if not XEL.cooldown(source, "open", 1) then
		return player:notify(say("slowDown"), "warning")
	end
	opening[source] = true
	local v = papers_of(object)
	if player.source then
		opening[source] = nil
	end
	-- After the wait: still there, still allowed.
	if not able(player) then
		return
	end
	local where
	if kind == "trunk" then
		where = at_boot(source, object)
	else
		local seat, no = front_seat(source)
		where = if seat == object then nil else no or "frontSeat"
	end
	if where then
		return player:notify(say(where), "warning")
	end
	local o = thing(object)
	local model = (v and v.model) or (type(o) == "table" and o.model) or nil
	local size = if kind == "trunk" then size_of(model) else glovebox_of(model)
	if not size or (not v and not Config.street) then
		return player:notify(say(if kind == "trunk" then "noTrunk" else "noGlovebox"), "warning")
	end
	local no = refused(player, object, v)
	if no then
		return player:notify(say(no), "error")
	end
	local id, label
	if v then
		id, label = `{kind}:{v.plate}`, `{v.label} {v.plate}`
	else
		index()
		id, label = `{kind}:tmp:{object}`, (model and labels[hex(model) or ""]) or say("vehicle")
		if not street[object] then
			street[object] = (type(o) == "table" and o.model) or ""
			save_street()
		end
	end
	local ok = player:openStash(id, { label = say(kind, { label = label }), slots = size.slots, maxWeight = size.maxWeight, object = object })
	if not ok then
		return player:notify(say("failed"), "error")
	end
	if kind == "trunk" and player.source then
		lift(object, source)
	end
end

local function open_trunk(player, object: number?)
	if not able(player) then
		return player:notify(say("unable"), "error")
	end
	local why
	if object then
		why = at_boot(player.source, object)
	else
		object, why = trunk_here(player.source)
	end
	if why or not object then
		return player:notify(say(why or "noVehicle"), "warning")
	end
	open(player, object, "trunk")
end

local function open_glovebox(player)
	if not able(player) then
		return player:notify(say("unable"), "error")
	end
	local object, why = front_seat(player.source)
	if not object then
		return player:notify(say(why or "notInVehicle"), "warning")
	end
	open(player, object, "glovebox")
end

XEL.on("playerUnloaded", function(_, _, source)
	opening[source] = nil
end)

---------------------------------------------------------------------------
-- Where players reach it
---------------------------------------------------------------------------

-- At a boot that stands open: the game's own button in it (client.luau). The server says at whose boot they stand, and
-- where its button goes; their game knows whether the boot is open.
local hinted = {} -- source -> the car they were told of, and which end of it
local BACK, NOSE = -2, 1.6 -- metres from the middle of a vehicle to its boot, along its length
local function buttons(): boolean
	local config = XEL.shared and XEL.shared.config
	return not (config and config.interaction == "menus") -- "menus": xel_core wants no prompts
end
local function hint(source: number, o, front: boolean?)
	local key_ = if o then `{o.id} {front == true}` else nil
	if hinted[source] == key_ then
		return
	end
	hinted[source] = key_
	if not o then
		return net.emit(source, "xel_trunk:at", false)
	end
	local h = math.rad(tonumber(o.heading) or 0)
	local along = if front then NOSE else BACK
	net.emit(source, "xel_trunk:at", o.id, { x = o.pos.x - math.sin(h) * along, y = o.pos.y + math.cos(h) * along, z = o.pos.z }, front == true)
end
set_interval(500, function()
	local on_foot = {}
	if buttons() then
		for source in hinted do
			on_foot[source] = false
		end
		for _, p in players() do
			local r = XEL.getPlayer(p.id) and record(p.id)
			on_foot[p.id] = r and r.pos and type(r.car) ~= "table" and r or false
		end
	end
	local best, least, fronts = {}, {}, {}
	for _, o in if next(on_foot) ~= nil then objects() else {} do
		if o.kind == "vehicle" and type(o.pos) == "table" then
			for source, r in on_foot do
				local d = r and flat(r.pos, o.pos) or math.huge
				if d <= math.min(Config.reach, 10) and d < (least[source] or math.huge) then
					local no, front = at_boot(source, o.id)
					if not no then
						best[source], least[source], fronts[source] = o, d, front
					end
				end
			end
		end
	end
	for source in on_foot do
		hint(source, best[source], fronts[source])
	end
end)
on("player_left", function(p)
	hinted[type(p) == "table" and p.id or p] = nil
end)
net.on("xel_trunk:hello", function(source)
	hinted[source] = nil
	net.emit(source, "xel_trunk:words", say("trunkAction"))
end)
net.on("xel_trunk:open", function(source, object)
	local player, id = XEL.getPlayer(source), XEL.int(object, 1)
	if player and id then
		XEL.thread(function()
			open_trunk(player, id)
		end)
	end
end)

-- The actions menu (F5): the vehicle whose boot they stand at, and the one they sit in.
XEL.registerAction("trunk_here", {
	label = function() return say("trunkHere") end,
	description = function() return say("trunkHelp") end,
	everyone = true,
	target = "self",
	icon = "car",
	order = 60,
}, function(player)
	open_trunk(player, nil)
end)

XEL.registerAction("glovebox", {
	label = function() return say("gloveboxAction") end,
	description = function() return say("gloveboxHelp") end,
	everyone = true,
	target = "self",
	icon = "car",
	order = 61,
}, function(player)
	open_glovebox(player)
end)

XEL.registerCommand(Config.commands.trunk, { help = function() return say("helpTrunk") end, playersOnly = true }, function(ctx)
	open_trunk(ctx.player, nil)
end)

XEL.registerCommand(Config.commands.glovebox, { help = function() return say("helpGlovebox") end, playersOnly = true }, function(ctx)
	open_glovebox(ctx.player)
end)
