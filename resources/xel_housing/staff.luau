-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- /property: the staff make properties where they stand, and change them.

local record = player -- the platform's player(id): below, `player` is a character
local PERMISSION = "command.property"
local DOORS = 40 -- metres: the locks offered for a property
local ROOMS = 60 -- metres: the longest side of the rooms one may furnish
local all, say, words = Housing.all, Housing.say, Housing.words

local function here(player)
	local who = player.source and record(player.source)
	local at = who and who.pos
	return at and { x = at.x, y = at.y, z = at.z }, who and who.zone, who and tonumber(who.heading)
end

local function kinds()
	local list = {}
	for name in Config.kinds do
		table.insert(list, { value = name, label = words.get("kinds", name) or name })
	end
	table.sort(list, function(a, b)
		return a.label < b.label
	end)
	return list
end

local function point_name(name: string): string
	return words.get("points", name) or name
end

local function done(player, p)
	Housing.save(p)
	Housing.tell_all()
	player:notify(say("saved"), "success")
end

-- `turn` begins at the clock: the number of one removed may be given again after a restart, and what was in its storage is still kept.
local function add(def)
	Housing.last += 1
	local p = { id = Housing.last, name = def.name, kind = def.kind, price = def.price, entry = def.entry, points = {}, doors = {}, keys = {}, till = 0, turn = os.time(), parent = def.parent }
	all[p.id] = p
	Housing.save(p)
	return p
end

local function drop(p)
	Housing.put_out(p)
	Decor.wipe(p)
	for _, door in p.parent and {} or p.doors do
		call("xel_doors", "setDoor", door, true)
	end
	all[p.id] = nil
	p.zone = nil
	Housing.follow_zone(p)
	db.run("DELETE FROM xel_properties WHERE id = ?", { p.id }, function(_, problem)
		if problem then
			print(`database: property {p.id} is not removed: {problem}`)
		end
	end)
end

-- After a form: it is still there, and so is their right.
local function still(player, p): boolean
	return all[p.id] == p and player.source ~= nil and player:can(PERMISSION)
end

local change = {} -- what a line of the menu does: fn(player, p, line)

function change.name(player, p)
	local form = player:input({ title = say("name"), fields = { { name = "name", label = say("name"), required = true, max = 40, default = p.name } } })
	local name = form and XEL.trim(form.name)
	if name and name ~= "" and still(player, p) then
		p.name = name
		done(player, p)
	end
end

function change.price(player, p)
	local form = player:input({ title = p.name, fields = { { name = "price", label = say("price"), type = "number", min = 1, max = 1000000000, default = p.price, required = true } } })
	local price = form and XEL.int(form.price, 1, 1000000000)
	if price and still(player, p) then
		p.price = price
		done(player, p)
	end
end

function change.entry(player, p)
	local at, world = here(player)
	if not at or world ~= 0 then
		return player:notify(say("unable"), "warning")
	end
	p.entry = at
	done(player, p)
end

-- In front of them, its written side towards them.
function change.sign(player, p)
	local list = {}
	local first = Housing.kind_of(p).sign
	for name, def in Config.signs or {} do
		table.insert(list, { label = words.get("signs", name) or name, value = name, order = name == first and -1 or def.order or 100 })
	end
	table.sort(list, function(a, b)
		return a.order < b.order or a.order == b.order and a.value < b.value
	end)
	for _, item in list do
		item.order = nil
	end
	local kind = player:menu({ title = say("signWhich"), subtitle = p.name, items = list, near = false })
	local def = kind and Config.signs[kind]
	if not def or not still(player, p) then
		return
	end
	local at, world, heading = here(player)
	if not at or world ~= 0 then
		return player:notify(say("unable"), "warning")
	end
	heading = heading or 0
	local h, ahead = math.rad(heading), def.ahead or 1.5
	at.x, at.y = at.x - math.sin(h) * ahead, at.y + math.cos(h) * ahead
	-- The game shows no two objects of a kind within two metres.
	for _, other in all do
		if other ~= p and other.sign and XEL.distance(other.sign, at) < 2.5 then
			return player:notify(say("signClose"), "warning")
		end
	end
	at.heading, at.kind = (heading + 180) % 360, kind
	p.sign = at
	done(player, p)
end

function change.unsign(player, p)
	p.sign = nil
	done(player, p)
end

function change.point(player, p, line)
	local at, world, heading = here(player)
	if not at then
		return
	end
	if line.point == "garage" then
		at.heading = heading -- a vehicle comes out facing the way they face
	end
	if line.point == "inside" then
		if not Housing.worlds then
			return player:notify(say("noWorlds"), "warning")
		elseif world ~= 0 then
			return player:notify(say("unable"), "warning")
		end
	else
		-- In the world of its inside, or in everyone's: nowhere else.
		at.own = world ~= 0 or nil
		if world ~= 0 and world ~= Housing.WORLDS + p.id then
			return player:notify(say("unable"), "warning")
		elseif line.point == "garage" and at.own then
			return player:notify(say("unable"), "warning") -- no vehicle comes out in there
		end
	end
	p.points[line.point] = at
	done(player, p)
end

-- The storage and the rest that are in its inside.
local function clear_inside(p)
	p.points.inside = nil
	for name, point in table.clone(p.points) do
		if point.own then
			p.points[name] = nil
		end
	end
end

-- The rooms are copied, not looked up again: a change of the settings moves nobody who lives there.
function change.ready(player, p)
	local list = {}
	for name, def in Config.insides or {} do
		table.insert(list, { label = words.get("insides", name) or name, value = name, order = def.order or 100 })
	end
	table.sort(list, function(a, b)
		return a.order < b.order or a.order == b.order and a.value < b.value
	end)
	for _, item in list do
		item.order = nil
	end
	local name = player:menu({ title = say("readyWhich"), subtitle = p.name, items = list, near = false })
	local def = name and Config.insides[name]
	if not def or not still(player, p) then
		return
	end
	clear_inside(p)
	Decor.pack(p)
	p.points.inside = { x = def.at.x, y = def.at.y, z = def.at.z, ready = name }
	for _, point in { "stash", "wardrobe", "locker" } do
		local at = def[point]
		if at and table.find(Housing.kind_of(p).points or {}, point) and not p.points[point] then
			p.points[point] = { x = at.x, y = at.y, z = at.z, own = true }
		end
	end
	Housing.put_out(p)
	done(player, p)
end

function change.unready(player, p)
	clear_inside(p)
	Decor.pack(p)
	done(player, p)
end

function change.away(player, p, line)
	p.points[line.point] = nil
	if line.point == "inside" then
		Decor.pack(p)
	end
	done(player, p)
end

-- Where furniture may stand: the staff stand in a corner of its rooms, then in the opposite one, and that is a box.
local corners = {} -- source -> {p, at, world}: the first of the two
function change.rooms(player, p)
	local at, world = here(player)
	local first = corners[player.source]
	corners[player.source] = nil
	if not at or world ~= (p.points.inside and Housing.WORLDS + p.id or 0) then
		return player:notify(say("unable"), "warning")
	elseif not first or first.p ~= p or first.world ~= world then
		corners[player.source] = { p = p, at = at, world = world }
		player:notify(say("roomsNext"), "info")
		return "close" -- they walk there, and open /property again
	end
	local a = first.at
	local size = math.max(math.abs(a.x - at.x), math.abs(a.y - at.y))
	if math.min(math.abs(a.x - at.x), math.abs(a.y - at.y)) < 1 or size > ROOMS or math.abs(a.z - at.z) > ROOMS / 2 then
		return player:notify(say("roomsSize", { most = ROOMS }), "warning")
	end
	-- Their place is about a metre above the floor. Half a metre more on each side: one doesn't stand in the wall.
	p.rooms = {
		x1 = math.min(a.x, at.x) - 0.5, y1 = math.min(a.y, at.y) - 0.5, z1 = math.min(a.z, at.z) - 1.5,
		x2 = math.max(a.x, at.x) + 0.5, y2 = math.max(a.y, at.y) + 0.5, z2 = math.max(a.z, at.z) + 2.5, own = world ~= 0 or nil,
	}
	Decor.fit(p)
	done(player, p)
end

function change.unrooms(player, p)
	p.rooms = nil
	Decor.stop_all(p)
	done(player, p)
end

function change.enter(player, p)
	Housing.go_in(player, p)
end

function change.units(player, p)
	local form = player:input({
		title = say("addUnits"),
		fields = {
			{ name = "count", label = say("unitsCount"), type = "number", min = 1, max = 50, default = 4, required = true },
			{ name = "price", label = say("price"), type = "number", min = 1, max = 1000000000, default = p.price, required = true },
		},
	})
	local count, price = form and XEL.int(form.count, 1, 50), form and XEL.int(form.price, 1, 1000000000)
	if not count or not price or not still(player, p) then
		return
	end
	local n = #Housing.units_of(p)
	for i = 1, count do
		add({ name = say("unitName", { name = p.name, n = n + i }), kind = p.kind, price = price, entry = p.entry, parent = p.id })
	end
	done(player, p)
end

function change.unit(player, p, line)
	return line.unit
end

function change.zone(player, p)
	local names = XEL.zones.names() or {}
	if #names == 0 then
		return player:notify(say("noZone"), "info")
	end
	local items = {}
	for _, name in names do
		-- Those its door is in come first.
		local zone = XEL.zones.named(name)
		local around = zone.kind ~= nil and zone:contains(p.entry)
		zone:remove()
		table.insert(items, { label = name, right = if name == p.zone then say("zoneOn") elseif around then say("zoneHere") else nil, icon = "move", value = name, around = around })
	end
	table.sort(items, function(x, y)
		if x.around ~= y.around then
			return x.around
		end
		return x.label < y.label
	end)
	for _, item in items do
		item.around = nil
	end
	if p.zone then
		table.insert(items, 1, { label = say("zoneNone"), icon = "cross", value = "" })
	end
	local name = player:menu({ title = p.name, subtitle = say("zone"), items = items })
	if type(name) ~= "string" or all[p.id] ~= p or not player.source or not player:can(PERMISSION) then
		return
	end
	p.zone = name ~= "" and name or nil
	Housing.follow_zone(p)
	done(player, p)
end

function change.doors(player, p)
	local at = 1
	while all[p.id] == p and player.source and player:can(PERMISSION) do
		local items, me = {}, here(player)
		for _, d in me and call("xel_doors", "doors") or {} do
			local far = XEL.distance(d, me)
			if far <= DOORS then
				table.insert(items, { label = d.name, right = table.find(p.doors, d.id) and say("doorOn") or `{math.floor(far + 0.5)} m`, icon = "lock", value = d.id, far = far })
			end
		end
		if #items == 0 then
			return player:notify(say("noDoors"), "info")
		end
		table.sort(items, function(a, b)
			return a.far < b.far
		end)
		local id = player:menu({ title = say("doors"), subtitle = say("doorsHelp"), items = items, at = at, near = false })
		if not id or all[p.id] ~= p then
			return
		end
		for i, item in items do
			at = item.value == id and i or at
		end
		local i = table.find(p.doors, id)
		if i then
			table.remove(p.doors, i)
		else
			table.insert(p.doors, id)
		end
		Housing.save(p)
	end
end

function change.evict(player, p)
	local owner = p.owner
	if owner and player:confirm(say("evictAsk", { name = p.name, owner = p.ownerName or "?" }), say("evictText")) and p.owner == owner and all[p.id] == p then
		-- What is in its storage stays there, for nobody: whoever buys it next has an empty one.
		Housing.shut(p)
		if p.owner ~= owner or all[p.id] ~= p then
			return
		end
		p.owner, p.ownerName, p.paid, p.keys, p.till, p.part = nil, nil, nil, {}, 0, 0
		p.turn += 1
		Decor.wipe(p)
		Housing.save(p)
		Housing.changed_hands(p)
		Housing.tell_all()
		player:notify(say("evicted", { name = p.name }), "success")
	end
end

function change.go(player, p)
	player:teleport(Housing.base_of(p).entry)
	return "close"
end

function change.remove(player, p)
	if player:confirm(say("removeAsk", { name = p.name }), say("removeText")) and all[p.id] == p then
		for _, u in Housing.units_of(p) do
			drop(u)
		end
		drop(p)
		Housing.tell_all()
		player:notify(say("removed", { name = p.name }), "success")
	end
end

local function edit(player, p)
	local at = 1
	while all[p.id] == p and player.source and player:can(PERMISSION) do
		local kind = Housing.kind_of(p)
		local items = {}
		local function line(act: string, def)
			def.act, def.value = act, #items + 1
			table.insert(items, def)
		end
		if p.owner then
			line("evict", { label = say("owner", { name = p.ownerName or p.owner }), description = say("evict"), icon = "person" })
		end
		line("name", { label = say("name"), right = p.name, icon = "paper" })
		line("price", { label = say("price"), right = XEL.money(p.price), icon = "cash" })
		if not p.parent then
			if p.sign then
				line("unsign", { label = say("signAway"), icon = "trash" })
			elseif next(Config.signs or {}) then
				line("sign", { label = say("sign"), description = say("signHelp"), icon = "plus" })
			end
			line("entry", { label = say("entry"), icon = "pin" })
			for _, name in kind.points or {} do
				local ready = name == "inside" and p.points.inside and p.points.inside.ready
				if ready then
					line("unready", { label = say("readyAway", { name = words.get("insides", ready) or ready }), icon = "trash" })
				elseif p.points[name] then
					line("away", { label = say("removePoint", { point = point_name(name) }), icon = "trash", point = name })
				else
					line("point", { label = say("addPoint", { point = point_name(name) }), icon = "plus", point = name })
					if name == "inside" and Housing.worlds and next(Config.insides or {}) then
						line("ready", { label = say("ready"), description = say("readyHelp"), icon = "plus" })
					end
				end
			end
			if p.points.inside and Housing.worlds then
				line("enter", { label = say("enter"), icon = "pin" })
			end
			if p.rooms then
				line("unrooms", { label = say("roomsAway"), icon = "trash" })
			elseif not (p.points.inside and p.points.inside.ready) and not (kind.units and not p.points.inside) then
				local half = player.source and corners[player.source]
				line("rooms", { label = say(half and half.p == p and "roomsSecond" or "rooms"), description = say("roomsHelp"), icon = "plus" })
			end
			line("doors", { label = say("doors"), right = tostring(#p.doors), description = say("doorsHelp"), icon = "lock" })
			line("zone", { label = say("zone"), right = p.zone, description = say("zoneHelp"), icon = "move" })
		end
		if kind.units and not p.parent then
			line("units", { label = say("addUnits"), icon = "plus" })
			for _, u in Housing.units_of(p) do
				line("unit", { label = u.name, right = u.ownerName or say("forSale"), unit = u })
			end
		end
		line("go", { label = say("go"), icon = "pin" })
		line("remove", { label = say("remove"), icon = "trash" })
		local choice, item = player:menu({ title = p.name, subtitle = words.get("kinds", p.kind) or p.kind, items = items, at = math.min(at, #items), near = false })
		if not choice or all[p.id] ~= p or not player.source or not player:can(PERMISSION) then
			return
		end
		at = choice
		local what = change[item.act](player, p, item)
		if type(what) == "table" then
			edit(player, what)
		elseif what == "close" then
			return
		end
	end
end

local function make(player)
	local at, world = here(player)
	if not at or world ~= 0 then
		return player:notify(say("unable"), "warning")
	end
	local list = kinds()
	local kind = player:menu({ title = say("kind"), items = list, near = false })
	local def = kind and Config.kinds[kind]
	if not def then
		return
	end
	local form = player:input({
		title = words.get("kinds", kind) or kind,
		fields = {
			{ name = "name", label = say("name"), required = true, max = 40 },
			{ name = "price", label = say("price"), type = "number", min = 1, max = 1000000000, default = def.price or 100000, required = true },
		},
	})
	local name, price = form and XEL.trim(form.name), form and XEL.int(form.price, 1, 1000000000)
	if not name or name == "" or not price or not player.source or not player:can(PERMISSION) then
		return
	end
	local p = add({ name = name, kind = kind, price = price, entry = at })
	Housing.tell_all()
	player:notify(say("made", { name = name }), "success")
	edit(player, p)
end

XEL.registerCommand("property", { help = function() return say("help") end, permission = PERMISSION, playersOnly = true }, function(ctx)
	local player = ctx.player
	while Housing.ready and player.source and player:can(PERMISSION) do
		local me = here(player)
		local list = {}
		for _, p in all do
			if not p.parent and me then
				table.insert(list, { p = p, far = XEL.distance(p.entry, me) })
			end
		end
		table.sort(list, function(a, b)
			return a.far < b.far
		end)
		local items = { { label = say("new"), icon = "plus", value = "new" } }
		for i = 1, math.min(#list, 120) do -- the page takes no more
			local p = list[i].p
			table.insert(items, {
				label = p.name, right = `{math.floor(list[i].far + 0.5)} m`, value = p.id,
				description = `{words.get("kinds", p.kind) or p.kind}. {if Housing.kind_of(p).units then tostring(#Housing.units_of(p)) else p.ownerName or say("forSale")}`,
			})
		end
		local choice = player:menu({ title = say("all"), subtitle = #list == 0 and say("none") or nil, items = items, near = false })
		if choice == "new" then
			return make(player)
		elseif not choice or not all[choice] then
			return
		end
		edit(player, all[choice])
	end
end)
