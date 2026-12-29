-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Properties: what a player buys, who has a key, its storage, its garage, its inside, and the till of a shop. The staff make
-- them in the game (staff.luau). A player's game only says "that point": where they stand and what they may do is looked up here.

local record = player -- the platform's player(id): below, `player` is a character
local words = XEL.texts(Config.text, Config.locale)
local say = words.say

local WORLDS = 70000 -- plus the property's number: the world of its inside
local AROUND = 25 -- metres: the points a game is told of
local TOLD = 12 -- and how many
local GRACE = 1.5 -- metres more: positions come a moment late
local SEEN = 200 -- metres: the signs a game is told of
local OUTSIDE = 80 -- metres from its inside: someone further was taken away, by a hospital or the staff
local ARRIVE = 45 -- seconds to get there

local worlds = type(set_zone) == "function"

-- id -> {id, name, kind, price, entry = {x, y, z}, points = {[name] = {x, y, z, own}}, doors = {ids}, keys = {{id, name}}, zone?, parent?, sign?,
--   rooms?, owner?, ownerName?, paid?, till, part, turn}. `own`: the point is in the world of its inside. `turn`: another number for each
-- owner, never used before, so that a new one doesn't open the old one's storage. `part`: of the till, less than 1.
-- A key with `decor` may furnish it too. `rooms`: {x1, y1, z1, x2, y2, z2, own?}, where furniture may stand (decor.luau).
-- `sign`: {x, y, z, heading, kind}, the board that stands there as long as it is for sale. It is bought there, no longer at its door.
local all = {}
local zones = {} -- id -> its zone
local inside = {} -- source -> id of the property whose inside they are in
local coming = {} -- source -> when they were sent in, until they are seen there: their game loads the place first
local busy = {} -- id -> true: it is being bought or sold
local shown, marked, signed, housed = {}, {}, {}, {} -- source -> what their game was told last

Housing = { all = all, say = say, words = words, last = 0, worlds = worlds, WORLDS = WORLDS, busy = busy }

---------------------------------------------------------------------------
-- Looking things up
---------------------------------------------------------------------------

local function kind_of(p)
	return Config.kinds[p.kind] or {}
end
Housing.kind_of = kind_of

-- A flat has the entrance, the points and the doors of its building.
local function base_of(p)
	return p.parent and all[p.parent] or p
end
Housing.base_of = base_of

local function units_of(p)
	local list = {}
	for _, u in all do
		if u.parent == p.id then
			table.insert(list, u)
		end
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end
Housing.units_of = units_of

local function is_owner(p, citizenid: string): boolean
	return p.owner ~= nil and p.owner == citizenid
end
Housing.is_owner = is_owner

local function may(p, citizenid: string): boolean
	if is_owner(p, citizenid) then
		return true
	end
	for _, key in p.keys do
		if key.id == citizenid then
			return true
		end
	end
	return false
end

-- Whether there is something to buy: itself, or one of its flats.
local function for_sale(p): boolean
	if not kind_of(p).units or p.parent then
		return not p.owner
	end
	for _, u in all do
		if u.parent == p.id and not u.owner then
			return true
		end
	end
	return false
end

-- Its sign as config.luau has it; nil without one, or when that kind was taken out.
local function sign_of(p)
	return p.sign and Config.signs and Config.signs[p.sign.kind]
end

local function owned_by(citizenid: string): number
	local n = 0
	for _, p in all do
		if is_owner(p, citizenid) then
			n += 1
		end
	end
	return n
end

local function free(player): boolean
	return player.source ~= nil and XEL.getPlayer(player.source) == player and not player.metadata.isDead and not player.metadata.cuffed
end
Housing.free = free

-- The world a point is in: 0, or that of the inside they are in.
local function world_of(p, point): number
	return point.own and WORLDS + p.id or 0
end

local function at_point(player, p, name: string): boolean
	local who = player.source and record(player.source)
	local base = base_of(p)
	local point = if name == "entry" then base.entry elseif name == "sign" then sign_of(base) and base.sign else base.points[name]
	if not who or not who.pos or not point or not free(player) then
		return false
	end
	if name == "inside" then
		return who.zone == WORLDS + p.id and XEL.distance(who.pos, point) <= Config.reach + GRACE
	elseif name == "sign" then
		return who.zone == 0 and XEL.distance(who.pos, point) <= (sign_of(base).reach or Config.reach) + GRACE
	end
	return who.zone == world_of(p, point) and XEL.distance(who.pos, point) <= Config.reach + GRACE
end

-- "stash", "wardrobe" for clothes and what goes with them, or "locker" for weapons: each has its own.
local function stash_of(p, which: string?): string
	return `property:{p.id}:{p.turn}{if which and which ~= "stash" then ":" .. which else ""}`
end

-- Waits. Nobody has its storages open any more, or only `source` doesn't.
local STORAGES = { "stash", "wardrobe", "locker" }
local function shut(p, source: number?)
	for _, which in STORAGES do
		XEL.call("inventory.closeStash", stash_of(p, which), source)
	end
end

-- One of the game's gestures (xel_core's config/anims.luau), for everyone to see.
local function gesture(player, name: string)
	if player.source then
		call("xel_core", "gesture", player.source, name)
	end
end

---------------------------------------------------------------------------
-- Keeping them
---------------------------------------------------------------------------

local function plain(p): string
	return json.encode({
		name = p.name, kind = p.kind, price = p.price, entry = p.entry, points = p.points, doors = p.doors, keys = p.keys, zone = p.zone,
		parent = p.parent, sign = p.sign, owner = p.owner, ownerName = p.ownerName, paid = p.paid, till = p.till, part = p.part, turn = p.turn, rooms = p.rooms,
	})
end

local SAVE = "INSERT INTO xel_properties(id, data) VALUES(?, ?) ON CONFLICT(id) DO UPDATE SET data = excluded.data"

function Housing.save(p)
	if all[p.id] ~= p then
		return -- removed meanwhile: it stays so
	end
	db.run(SAVE, { p.id, plain(p) }, function(_, problem)
		if problem then
			print(`database: property {p.id} is not saved: {problem}`)
		end
	end)
end

-- Waits. False: it isn't kept, and what was done must be undone.
local function saved(p): boolean
	if all[p.id] ~= p then
		return false
	end
	local problem = XEL.await(function(resolve)
		db.run(SAVE, { p.id, plain(p) }, function(_, why)
			resolve(why or false)
		end)
	end)
	if problem then
		print(`database: property {p.id} is not saved: {problem}`)
	end
	return not problem
end

function Housing.follow_zone(p)
	if zones[p.id] then
		zones[p.id]:remove()
		zones[p.id] = nil
	end
	if not p.zone then
		return
	end
	local private = Config.kinds[p.kind] ~= nil and Config.kinds[p.kind].private == true
	zones[p.id] = XEL.zones.named(p.zone, private and { onEnter = function(player)
		Housing.stranger(p, player)
	end } or nil)
end

-- Someone came into a private area: they are told whose it isn't, and its owner that somebody is there, wherever they are.
local alerted = {} -- id -> when its owner was last told
function Housing.stranger(p, player)
	if all[p.id] ~= p or not p.owner or may(p, player.citizenid) then
		return
	end
	player:notify(say("private", { name = p.name }), "warning")
	local owner = XEL.getPlayerByCitizenId(p.owner)
	if Config.alert > 0 and owner and now() - (alerted[p.id] or -math.huge) >= Config.alert then
		alerted[p.id] = now()
		owner:notify(say("stranger", { name = p.name }), "warning")
	end
end

---------------------------------------------------------------------------
-- What their games show
---------------------------------------------------------------------------

local function entry_text(p, player): string?
	if kind_of(p).units and not p.parent then
		return #units_of(p) > 0 and say("promptUnits", { name = p.name }) or nil
	elseif may(p, player.citizenid) then
		return say("promptMine", { name = p.name })
	elseif not p.owner then
		return not sign_of(p) and say("promptBuy", { name = p.name }) or nil
	end
	return p.points.inside and worlds and say("promptOther", { name = p.name }) or nil
end

local PROMPTS = { stash = "promptStash", wardrobe = "promptWardrobe", locker = "promptLocker", garage = "promptGarage" }

local function tell(player)
	local source = player.source
	local who = source and record(source)
	local at = who and who.pos
	local list, signs, board = {}, {}, ""
	local function add(p, name: string, point, text: string?, reach: number?)
		local far = text and XEL.distance(point, at)
		if far and far <= AROUND then
			table.insert(list, { far = far, id = p.id, point = name, x = point.x, y = point.y, z = point.z, reach = reach or Config.reach, text = text })
		end
	end
	if at and free(player) then
		local here = inside[source]
		for _, p in all do
			local base = base_of(p)
			if who.zone == 0 then
				if not p.parent and XEL.distance(p.entry, at) <= AROUND then
					add(p, "entry", p.entry, entry_text(p, player))
				end
				local sign = not p.parent and sign_of(p)
				if sign and XEL.distance(p.sign, at) <= SEEN and for_sale(p) then
					add(p, "sign", p.sign, if kind_of(p).units then say("promptBuy", { name = p.name }) else say("promptSign", { name = p.name, price = XEL.money(p.price) }), sign.reach)
					table.insert(signs, { id = p.id, model = sign.model, x = p.sign.x, y = p.sign.y, z = p.sign.z, heading = p.sign.heading + (sign.turn or 0) })
				end
			elseif here == p.id and base.points.inside then
				add(p, "inside", base.points.inside, say("promptLeave"))
			end
			for name, text in PROMPTS do
				local point = base.points[name]
				if point and who.zone == world_of(p, point) and XEL.distance(point, at) <= AROUND and may(p, player.citizenid) then
					add(p, name, point, say(text))
				end
			end
		end
	end
	table.sort(list, function(a, b)
		return a.far < b.far
	end)
	local out = {}
	for i = 1, math.min(#list, TOLD) do
		list[i].far = nil
		out[i] = list[i]
	end
	-- The order changes as they walk; what is shown doesn't.
	table.sort(out, function(a, b)
		return a.id < b.id or (a.id == b.id and a.point < b.point)
	end)
	local key = ""
	for _, d in out do
		key ..= `{d.id},{d.point},{d.x},{d.y},{d.z},{d.text}|`
	end
	if source and shown[source] ~= key then
		shown[source] = key
		net.emit(source, "xel_housing:near", out)
	end
	table.sort(signs, function(a, b)
		return a.id < b.id
	end)
	for _, s in signs do
		board ..= `{s.id},{s.model},{s.x},{s.y},{s.z},{s.heading}|`
	end
	if source and at and signed[source] ~= board then
		signed[source] = board
		net.emit(source, "xel_housing:signs", signs)
	end
	-- In an inside: their game makes no people of its own there. In a ready-made one, its real door is a way out too.
	local home = source and all[inside[source]]
	local point = home and base_of(home).points.inside
	local state = if not point then "" elseif point.ready then "ready" else "in"
	if source and (housed[source] or "") ~= state then
		housed[source] = state
		net.emit(source, "xel_housing:home", state)
	end
end

local function mark(player)
	local source = player.source
	local who = source and record(source)
	local at = who and who.pos
	if not at then
		return
	end
	local list, theirs, vacant = {}, {}, {} -- of the buildings: one of theirs in it, one for sale in it
	for _, u in all do
		if u.parent then
			theirs[u.parent] = theirs[u.parent] or may(u, player.citizenid)
			vacant[u.parent] = vacant[u.parent] or not u.owner
		end
	end
	for _, p in all do
		if not p.parent then
			local units = kind_of(p).units
			local mine, open = may(p, player.citizenid) or (units and theirs[p.id]), if units then vacant[p.id] else not p.owner
			if (mine and Config.map.own) or (open and Config.map.forSale) then
				table.insert(list, {
					far = (mine and 0 or 1e6) + XEL.distance(p.entry, at),
					x = p.entry.x, y = p.entry.y, z = p.entry.z, kind = "place", icon = kind_of(p).icon, icon_colour = mine and "green" or "grey",
					label = mine and p.name or say("mapSale", { name = p.name }),
				})
			end
		end
	end
	table.sort(list, function(a, b)
		return a.far < b.far
	end)
	local out, key = {}, ""
	for i = 1, math.min(#list, Config.map.most) do
		list[i].far = nil
		out[i] = list[i]
	end
	table.sort(out, function(a, b)
		return a.x < b.x or (a.x == b.x and a.y < b.y)
	end)
	for _, m in out do
		key ..= `{m.x},{m.y},{m.label},{m.icon_colour}|`
	end
	if marked[source] ~= key then
		marked[source] = key
		net.emit(source, "xel_housing:marks", out)
	end
end

function Housing.tell_all()
	for _, player in XEL.getPlayers() do
		tell(player)
		mark(player)
	end
end

---------------------------------------------------------------------------
-- Going in and out
---------------------------------------------------------------------------

Housing.shut = shut

local function go_in(player, p): boolean
	local point = base_of(p).points.inside
	local source = player.source
	if not worlds or not point or not source then
		return false
	end
	-- Kept first: whoever leaves the game in there comes back at the entrance.
	player:setMeta("housing", p.id)
	if player.source ~= source or not free(player) then
		return false
	end
	inside[source], coming[source] = p.id, now()
	set_zone(source, WORLDS + p.id)
	player:teleport(point)
	return true
end
Housing.go_in = go_in

local function go_out(player, entry)
	local source = player.source
	if not source then
		return
	end
	inside[source], coming[source] = nil, nil
	Decor.quit(source)
	set_zone(source, 0)
	if entry then
		player:teleport(entry)
	end
	player:setMeta("housing", nil)
end

-- It has another owner, or none: whoever was in there without a key now is outside, and its doors are locked. A flat's doors are
-- its building's, which the others who live there keep as they are.
function Housing.changed_hands(p)
	Housing.put_out(p, function(who)
		return may(p, who.citizenid)
	end)
	Decor.stop_all(p)
	for _, door in p.parent and {} or p.doors do
		call("xel_doors", "setDoor", door, true)
	end
end

-- Whoever is in there is at its door again, save those `stays` answers true for.
function Housing.put_out(p, stays)
	for source, id in table.clone(inside) do
		local who = all[id] and (id == p.id or all[id].parent == p.id) and XEL.getPlayer(source)
		if who and not (stays and stays(who)) then
			go_out(who, base_of(p).entry)
		end
	end
end

local function ring(player, p)
	if not XEL.cooldown(player.source, "ring", 8) then
		return
	end
	gesture(player, "ring")
	player:notify(say("rang"), "info")
	local asked = false
	for source, id in table.clone(inside) do
		local host = id == p.id and XEL.getPlayer(source)
		if host and may(p, host.citizenid) then
			asked = true
			XEL.thread(function()
				local yes = host:confirm(say("letIn", { name = player.fullname }), say("letInText"))
				if yes and inside[source] == p.id and at_point(player, p, "entry") then
					go_in(player, p)
				end
			end)
		end
	end
	if not asked then
		player:notify(say("nobody"), "info")
	end
end

---------------------------------------------------------------------------
-- Buying and selling
---------------------------------------------------------------------------

-- Runs `fn` while nobody else buys or sells it.
local function alone(player, p, fn)
	if busy[p.id] then
		return player:notify(say("taken"), "warning")
	end
	busy[p.id] = true
	local ok, problem = pcall(fn)
	busy[p.id] = nil
	if not ok then
		error(problem, 0)
	end
end

local function hand_to(p, player, paid: number)
	p.owner, p.ownerName, p.paid = player.citizenid, player.fullname, paid
	p.keys, p.till, p.part = {}, 0, 0
end

-- What the city gives for it: never more than it asks itself, whatever one player paid another.
local function city_price(p): number
	return math.floor(math.min(p.paid or p.price, p.price) * Config.resale)
end

-- `where`: the point they stand at, "entry" or "sign".
local function buy(player, p, where: string)
	if Config.most > 0 and owned_by(player.citizenid) >= Config.most then
		return player:notify(say("tooMany", { most = Config.most }), "warning")
	end
	local ways = {}
	for _, account in Config.accounts do
		table.insert(ways, { label = say(account), right = XEL.money(player:getMoney(account)), disabled = player:getMoney(account) < p.price, value = account })
	end
	local price = p.price
	local account = player:menu({ title = p.name, subtitle = XEL.money(price), items = ways, game = true })
	if not account or not at_point(player, p, where) then
		return
	end
	if not player:confirm(say("buyAsk", { name = p.name }), say("buyText", { price = XEL.money(price), account = say(account) })) then
		return
	end
	-- They took their time: look again.
	if not at_point(player, p, where) then
		return player:notify(say("walked"), "warning")
	elseif all[p.id] ~= p or p.owner or p.price ~= price then
		return player:notify(say("taken"), "warning")
	elseif Config.most > 0 and owned_by(player.citizenid) >= Config.most then
		return player:notify(say("tooMany", { most = Config.most }), "warning")
	end
	alone(player, p, function()
		local ok, why = player:removeMoney(account, price, say("buyReason", { name = p.name }))
		if not ok then
			return player:notify(say(why == "not_enough_money" and "poor" or "failed"), "error")
		end
		hand_to(p, player, price)
		if not saved(p) or all[p.id] ~= p then
			p.owner, p.ownerName, p.paid = nil, nil, nil
			local back, problem = player:addMoney(account, price, say("refund", { name = p.name }))
			if not back then
				print(`owed: {price} ({account}) to {player.fullname} {player.citizenid}, property {p.id}: {problem}`)
			end
			return player:notify(say("failed"), "error")
		end
		player:notify(say("bought", { name = p.name }), "success")
		gesture(player, "sign")
		emit("xel_housing:bought", p.id, player.citizenid, price)
		Housing.changed_hands(p)
		Housing.tell_all()
	end)
end

-- Nothing in its storage, nothing in its till: what is left would be lost.
local function cleared(player, p): boolean
	if (p.till or 0) > 0 then
		player:notify(say("tillFirst"), "warning")
		return false
	end
	for _, which in STORAGES do
		local storage, why = XEL.call("inventory.get", stash_of(p, which))
		if storage and type(storage.items) == "table" and next(storage.items) then
			player:notify(say("notEmpty"), "warning")
			return false
		elseif not storage and why and why ~= "not_found" then
			player:notify(say("failed"), "error")
			return false
		end
	end
	return true
end

local function sell_city(player, p)
	-- Its furniture goes with it, and is paid for as when one sells it piece by piece.
	local price, furniture = city_price(p), Decor.worth(p)
	if price <= 0 or not cleared(player, p) then
		return
	end
	local total = price + furniture
	if not player:confirm(say("sellAsk", { name = p.name }), say(furniture > 0 and "sellTextDecor" or "sellText", { price = XEL.money(total), furniture = XEL.money(furniture) })) then
		return
	end
	if not at_point(player, p, "entry") or not is_owner(p, player.citizenid) or city_price(p) ~= price or Decor.worth(p) ~= furniture then
		return player:notify(say("walked"), "warning")
	end
	alone(player, p, function()
		shut(p) -- and nobody opens one until it is done
		if not cleared(player, p) or not is_owner(p, player.citizenid) or all[p.id] ~= p or Decor.worth(p) ~= furniture then
			return
		end
		local before = { p.owner, p.ownerName, p.paid, p.keys, p.turn }
		p.owner, p.ownerName, p.paid, p.keys, p.turn = nil, nil, nil, {}, p.turn + 1
		if not saved(p) then
			p.owner, p.ownerName, p.paid, p.keys, p.turn = table.unpack(before, 1, 5)
			return player:notify(say("failed"), "error")
		end
		Decor.wipe(p)
		local ok, problem = player:addMoney("bank", total, say("soldReason", { name = p.name }))
		if not ok then
			print(`owed: {total} (bank) to {player.fullname} {player.citizenid}, property {p.id} sold: {problem}`)
		end
		player:notify(say("sold", { name = p.name, price = XEL.money(total) }), "success")
		emit("xel_housing:sold", p.id, player.citizenid, price)
		Housing.changed_hands(p)
		Housing.tell_all()
	end)
end

local function someone_near(player, p)
	return (XEL.nearestPlayer(player.source, Config.offerReach, function(other)
		return free(other) and not is_owner(p, other.citizenid)
	end))
end

local function sell_player(player, p)
	local other = someone_near(player, p)
	if not other then
		return player:notify(say("noOneNear"), "warning")
	elseif not cleared(player, p) then
		return
	end
	local form = player:input({
		title = say("sellPlayer"), text = other.fullname,
		fields = { { name = "price", label = say("sellPrice"), type = "number", min = 1, max = 1000000000, default = p.paid or p.price, required = true } },
	})
	local price = form and XEL.int(form.price, 1, 1000000000)
	if not price or not is_owner(p, player.citizenid) or not at_point(player, p, "entry") then
		return
	end
	player:notify(say("offerWait"), "info")
	if not other:confirm(say("offer", { seller = player.fullname, name = p.name }), say("offerText", { price = XEL.money(price) })) then
		return player:notify(say("offerNo"), "info")
	end
	if not at_point(player, p, "entry") or not free(other) or not other:isNear(player, Config.offerReach + GRACE) then
		player:notify(say("walked"), "warning")
		return other:notify(say("walked"), "warning")
	elseif Config.most > 0 and owned_by(other.citizenid) >= Config.most then
		player:notify(say("offerNo"), "info")
		return other:notify(say("tooMany", { most = Config.most }), "warning")
	end
	alone(player, p, function()
		shut(p)
		if not cleared(player, p) or not is_owner(p, player.citizenid) or all[p.id] ~= p then
			return
		end
		local ok, why = other:transferMoney(player, "bank", price, say("buyReason", { name = p.name }))
		if not ok then
			player:notify(say("offerNo"), "info")
			return other:notify(say(why == "not_enough_money" and "poor" or "failed"), "error")
		end
		local before = { p.owner, p.ownerName, p.paid, p.keys, p.turn, p.till }
		hand_to(p, other, price)
		p.turn += 1
		if not saved(p) or all[p.id] ~= p then
			p.owner, p.ownerName, p.paid, p.keys, p.turn, p.till = table.unpack(before, 1, 6)
			local back, problem = player:transferMoney(other, "bank", price, say("refund", { name = p.name }))
			if not back then
				print(`owed: {price} (bank) by {player.fullname} {player.citizenid} to {other.fullname} {other.citizenid}, property {p.id}: {problem}`)
			end
			player:notify(say("failed"), "error")
			return other:notify(say("failed"), "error")
		end
		player:notify(say("sold", { name = p.name, price = XEL.money(price) }), "success")
		other:notify(say("bought", { name = p.name }), "success")
		gesture(player, "key_give")
		gesture(other, "key_take")
		emit("xel_housing:bought", p.id, other.citizenid, price)
		Housing.changed_hands(p)
		Housing.tell_all()
	end)
end

---------------------------------------------------------------------------
-- Keys and the till
---------------------------------------------------------------------------

local function keys(player, p)
	while is_owner(p, player.citizenid) and at_point(player, p, "entry") do
		local items = { { label = say("giveKey"), icon = "plus", value = "give" } }
		for _, key in p.keys do
			table.insert(items, { label = key.name, icon = "key", right = key.decor and say("keyDecor") or nil, description = say("keyChange"), value = key.id })
		end
		local choice = player:menu({ title = say("keys"), subtitle = p.name, items = items })
		if not choice or not is_owner(p, player.citizenid) then
			return
		elseif choice == "give" then
			local other = (XEL.nearestPlayer(player.source, Config.offerReach, function(one)
				return not may(p, one.citizenid)
			end))
			if #p.keys >= Config.keys then
				player:notify(say("keysFull", { most = Config.keys }), "warning")
			elseif not other then
				player:notify(say("noOneNear"), "warning")
			else
				table.insert(p.keys, { id = other.citizenid, name = other.fullname })
				Housing.save(p)
				gesture(player, "key_give")
				gesture(other, "key_take")
				player:notify(say("keyGiven", { name = other.fullname }), "success")
				other:notify(say("keyGot", { name = p.name }), "success")
			end
		else
			local holder
			for _, key in p.keys do
				holder = key.id == choice and key or holder
			end
			local act = holder and player:menu({ title = holder.name, subtitle = p.name, items = {
				{ label = say(holder.decor and "decorDeny" or "decorAllow"), icon = "move", value = "decor", description = say("decorAllowHelp"), disabled = Config.decor.most <= 0 },
				{ label = say("takeKey"), icon = "trash", value = "take" },
			} })
			if not act or not is_owner(p, player.citizenid) or not at_point(player, p, "entry") then
				continue
			end
			for i, key in p.keys do
				if key == holder and act == "decor" then
					key.decor = not key.decor or nil
					Housing.save(p)
					Decor.stop_all(p)
					local them = key.decor and XEL.getPlayerByCitizenId(key.id)
					if them then
						them:notify(say("decorGranted", { name = p.name }), "success")
					end
					break
				elseif key == holder then
					table.remove(p.keys, i)
					Housing.save(p)
					player:notify(say("keyTaken", { name = key.name }), "info")
					Decor.stop_all(p)
					local them = XEL.getPlayerByCitizenId(key.id)
					if them and them.source and inside[them.source] == p.id then
						go_out(them, base_of(p).entry)
					end
					if them and them.source then
						shut(p, them.source)
					end
					break
				end
			end
		end
	end
end

local function empty_till(player, p)
	local sum = p.till or 0
	if sum <= 0 then
		return player:notify(say("tillEmpty"), "info")
	end
	p.till = 0 -- before the wait: taken once
	local ok, why = player:addMoney("cash", sum, say("tillReason", { name = p.name }))
	if not ok then
		-- After a timeout nobody knows: better not paid twice, and said.
		if why == "timeout" then
			print(`till of property {p.id}: {sum} to {player.citizenid}, no answer`)
		else
			p.till += sum
		end
		Housing.save(p)
		return player:notify(say("failed"), "error")
	end
	Housing.save(p)
	gesture(player, "till")
	player:notify(say("tillTook", { price = XEL.money(sum) }), "success")
end

---------------------------------------------------------------------------
-- The points
---------------------------------------------------------------------------

local function door_menu(player, p, where: string)
	if where == "sign" then
		if p.owner then
			return player:notify(say("taken"), "warning")
		end
		buy(player, p, "sign") -- there is nothing else to do there
		return
	end
	while at_point(player, p, "entry") and all[p.id] == p do
		local items = {}
		local mine, owner = may(p, player.citizenid), is_owner(p, player.citizenid)
		local can_enter = worlds and base_of(p).points.inside ~= nil
		if mine then
			if can_enter then
				table.insert(items, { label = say("enter"), value = "enter" })
			end
			if Decor.can(player, p) then
				table.insert(items, { label = say("decorate"), value = "decorate" })
			end
			if owner then
				if kind_of(p).business then
					table.insert(items, { label = say("till"), right = XEL.money(p.till or 0), value = "till" })
				end
				table.insert(items, { label = say("keys"), right = tostring(#p.keys), value = "keys" })
				if city_price(p) > 0 then
					table.insert(items, { label = say("sellCity"), right = XEL.money(city_price(p) + Decor.worth(p)), value = "city" })
				end
				table.insert(items, { label = say("sellPlayer"), value = "player" })
			end
		elseif not p.owner then
			table.insert(items, { label = say("buy"), right = XEL.money(p.price), value = "buy" })
		elseif can_enter then
			table.insert(items, { label = say("ring"), value = "ring" })
		end
		if #items == 0 then
			table.insert(items, { label = say("keyOf"), disabled = true })
		end
		local choice = player:menu({ title = p.name, subtitle = words.get("kinds", p.kind) or p.kind, items = items, game = true })
		if not choice or not at_point(player, p, "entry") then
			return
		end
		-- What they may do is asked again: the menu may have been open a while.
		mine, owner = may(p, player.citizenid), is_owner(p, player.citizenid)
		if choice == "buy" and not p.owner then
			return buy(player, p, "entry")
		elseif choice == "ring" then
			return ring(player, p)
		elseif choice == "enter" and mine then
			go_in(player, p)
			return
		elseif choice == "decorate" and mine then
			-- In a world of its own they go in first. Else they are at its door already.
			if not can_enter or go_in(player, p) then
				Decor.start(player, p, true)
			end
			return
		elseif choice == "till" and owner then
			empty_till(player, p)
		elseif choice == "keys" and owner then
			keys(player, p)
		elseif choice == "city" and owner then
			return sell_city(player, p)
		elseif choice == "player" and owner then
			return sell_player(player, p)
		else
			return
		end
	end
end

-- At its sign: the flats for sale only.
local function building(player, p, where: string)
	while at_point(player, p, where) do
		local items, open = {}, 0
		local units = units_of(p)
		for _, u in units do
			local state = if is_owner(u, player.citizenid) then say("yours") elseif may(u, player.citizenid) then say("keyOf") elseif u.owner then say("owned") else XEL.money(u.price)
			open += u.owner and 0 or 1
			if where == "entry" or not u.owner then
				table.insert(items, { label = u.name, right = state, value = u.id, first = may(u, player.citizenid) })
			end
		end
		table.sort(items, function(a, b)
			return a.first ~= b.first and a.first or a.first == b.first and a.value < b.value
		end)
		local id = player:menu({ title = p.name, subtitle = say("units", { free = open, all = #units }), items = items, game = #items <= 12 })
		local u = id and all[id]
		if not u or u.parent ~= p.id then
			return
		end
		door_menu(player, u, where)
	end
end

-- Its garage: a vehicle put away here waits here. xel_garage's own rule holds: one whose garage is gone comes out anywhere.
-- A car whose garage is gone, or is that of a property they no longer have: it can be taken out here.
local function homeless(name, citizen): boolean
	local id = type(name) == "string" and tonumber(string.match(name, "^property%-(%d+)$"))
	if id then
		return not (all[id] and may(all[id], citizen))
	end
	local known = XEL.getPlaces("garage")
	for _, place in known or {} do
		if place.name == name then
			return false
		end
	end
	return known ~= nil
end

local function garage(player, p)
	local name = `property-{p.id}`
	local list = player:getVehicles()
	local me = player.source and record(player.source)
	if not list or not at_point(player, p, "garage") then
		return
	end
	local items = {}
	for _, v in list do
		if v.state == "out" and v.position and XEL.distance(v.position, base_of(p).points.garage) <= 15 then
			table.insert(items, 1, { label = say("garagePut", { label = v.label }), right = v.plate, value = { store = v.id, label = v.label } })
		elseif v.state == "stored" and (v.garage == name or homeless(v.garage, player.citizenid)) then
			table.insert(items, { label = v.label, right = v.plate, value = { out = v.id, label = v.label } })
		end
	end
	if me and type(me.car) == "table" then
		-- At the wheel, the key means "put it away".
		for _, v in list do
			if v.object == me.car.object then
				local ok = XEL.vehicles.store(player, name, v.id)
				return player:notify(ok and say("garageStored", { label = v.label }) or say("failed"), ok and "success" or "error")
			end
		end
		return player:notify(say("notYours"), "error")
	end
	if #items == 0 then
		return player:notify(say("garageEmpty"), "info")
	end
	local choice = player:menu({ title = p.name, subtitle = say("promptGarage"), items = items, game = true })
	if type(choice) ~= "table" or not at_point(player, p, "garage") or not may(p, player.citizenid) then
		return
	end
	-- The menu may have been open a while: is it still theirs, and still where it was?
	local theirs = false
	for _, v in player:getVehicles() or {} do
		if v.id == (choice.store or choice.out) then
			theirs = if choice.store then v.state == "out" else v.state == "stored" and (v.garage == name or homeless(v.garage, player.citizenid))
		end
	end
	if not theirs or not at_point(player, p, "garage") or not may(p, player.citizenid) then
		return player:notify(say("failed"), "error")
	end
	if choice.store then
		local ok = XEL.vehicles.store(player, name, choice.store)
		player:notify(ok and say("garageStored", { label = choice.label }) or say("failed"), ok and "success" or "error")
	else
		local point = base_of(p).points.garage
		-- They stand on the point: the vehicle comes out ahead of it, the way the staff faced; else in front of them.
		local heading = point.heading or 0
		local h = math.rad(heading)
		local ahead = { x = point.x - math.sin(h) * 5, y = point.y + math.cos(h) * 5, z = point.z }
		local ok, reason = XEL.vehicles.takeOut(player, choice.out, { spots = { { at = ahead, heading = heading } } })
		if not ok and reason == "no_space" then
			ok = XEL.vehicles.takeOut(player, choice.out)
		end
		player:notify(say(ok and "garageOut" or "garageNo", { label = choice.label }), ok and "success" or "error")
	end
end

local using = {} -- source -> true: one point at a time

net.on("xel_housing:use", function(source, id, point)
	local player = XEL.getPlayer(source)
	local p = type(id) == "number" and all[id]
	if not player or not p or type(point) ~= "string" or using[source] or not XEL.cooldown(source, "property", 0.4) then
		return
	end
	if not at_point(player, p, point) then
		return
	elseif busy[p.id] and PROMPTS[point] then
		return player:notify(say("taken"), "warning") -- it is changing hands
	end
	using[source] = true
	XEL.thread(function()
		local ok, problem = pcall(function()
			if (point == "entry" or point == "sign" and for_sale(p)) and not p.parent then
				if kind_of(p).units then
					building(player, p, point)
				else
					door_menu(player, p, point)
				end
			elseif point == "inside" and inside[source] == p.id then
				local what = "out"
				if Decor.can(player, p) then
					what = player:menu({ title = p.name, items = { { label = say("promptLeave"), value = "out" }, { label = say("decorate"), value = "decorate" } }, game = true })
				end
				if what == "decorate" then
					Decor.start(player, p)
				elseif what == "out" and inside[source] == p.id and at_point(player, p, "inside") then
					go_out(player, base_of(p).entry)
				end
			elseif point == "stash" and may(p, player.citizenid) then
				local size = kind_of(p).stash or {}
				gesture(player, "storage")
				player:openStash(stash_of(p), { label = p.name, slots = size.slots, maxWeight = size.weight })
			elseif (point == "wardrobe" or point == "locker") and may(p, player.citizenid) then
				local size = Config[point]
				gesture(player, "storage")
				player:openStash(stash_of(p, point), { label = say(point, { name = p.name }), slots = size.slots, maxWeight = size.weight, only = point == "locker" and "weapons" or nil })
			elseif point == "garage" and may(p, player.citizenid) then
				garage(player, p)
			end
		end)
		using[source] = nil
		if not ok then
			print(`property {id}, {point}: {problem}`)
		end
	end)
end)

---------------------------------------------------------------------------
-- For other scripts
---------------------------------------------------------------------------

-- call("xel_housing", "opens", citizenid, 12): whether they open the lock number 12 of xel_doors. A flat's keys open the doors of its building.
provide("opens", function(citizenid, door)
	if type(citizenid) ~= "string" then
		return false
	end
	for _, p in all do
		if table.find(base_of(p).doors, door) and may(p, citizenid) then
			return true
		end
	end
	return false
end)

provide("properties", function(citizenid)
	local list = {}
	for _, p in all do
		if citizenid == nil or may(p, citizenid) then
			table.insert(list, { id = p.id, name = p.name, kind = p.kind, owner = p.owner, x = base_of(p).entry.x, y = base_of(p).entry.y, z = base_of(p).entry.z })
		end
	end
	return list
end)

-- A shop sold something: its owner's part goes to the till.
on("xel:sale", function(sale)
	if type(sale) ~= "table" or type(sale.total) ~= "number" or sale.total <= 0 or type(sale.x) ~= "number" then
		return
	end
	local best, least = nil, math.huge
	for _, p in all do
		local kind = kind_of(p)
		if p.owner and kind.business and table.find(kind.business, sale.type) then
			local far = XEL.distance(p.entry, sale)
			local zone = zones[p.id]
			local here = if zone and zone.kind then zone:contains(sale) else far <= Config.businessReach
			if here and far < least then
				best, least = p, far
			end
		end
	end
	if best then
		-- Many small sales make a whole: what is less than 1 is kept for the next.
		local part = (best.part or 0) + sale.total * (kind_of(best).share or 0)
		local whole = math.floor(part + 1e-6)
		best.till, best.part = (best.till or 0) + whole, math.max(part - whole, 0)
		Housing.save(best)
	end
end)

---------------------------------------------------------------------------
-- Loading, and the clock
---------------------------------------------------------------------------

XEL.thread(function()
	db.run("CREATE TABLE IF NOT EXISTS xel_properties(id INTEGER PRIMARY KEY, data TEXT NOT NULL)", {}, function(_, problem)
		if problem then
			print("database: " .. tostring(problem))
		end
	end)
	local rows, problem = XEL.await(function(resolve)
		db.all("SELECT id, data FROM xel_properties", {}, resolve)
	end)
	if not rows then
		return print(`no properties until a restart: the database can't be read ({problem})`)
	end
	for _, row in rows do
		local ok, p = pcall(json.decode, row.data)
		local id = tonumber(row.id)
		if ok and type(p) == "table" and id and type(p.entry) == "table" then
			p.id, p.keys, p.points, p.doors, p.turn, p.till = id, p.keys or {}, p.points or {}, p.doors or {}, p.turn or 1, p.till or 0
			Housing.last = math.max(Housing.last, id)
			all[id] = p
			Housing.follow_zone(p)
			if not Config.kinds[p.kind] then
				print(`property {id} "{p.name}": no kind called "{p.kind}" in config.luau`)
			end
		end
	end
	Decor.load()
	Housing.ready = true
	Housing.tell_all()
end)

-- Whoever is in one of our worlds without being in a property any more goes back to everyone's.
local function look_inside(player)
	local source = player.source
	local who = source and record(source)
	if not who or not who.pos then
		return
	end
	local id = inside[source]
	if id then
		local p = all[id]
		local point = p and base_of(p).points.inside
		if not point then
			go_out(player, p and base_of(p).entry)
		elseif who.zone == WORLDS + id then
			if XEL.distance(who.pos, point) <= OUTSIDE then
				coming[source] = nil
			elseif not coming[source] then
				go_out(player, nil)
			elseif now() - coming[source] > ARRIVE then
				go_out(player, base_of(p).entry) -- they never got there
			end
		end
	elseif who.zone > WORLDS and who.zone <= WORLDS + Housing.last then
		-- Only ours: other scripts and the platform have worlds too. This script started again while they were in there.
		local p = all[who.zone - WORLDS]
		if p and base_of(p).points.inside then
			inside[source] = p.id
		else
			go_out(player, nil)
		end
	end
end

set_interval(1000, function()
	if not Housing.ready then
		return
	end
	for _, player in XEL.getPlayers() do
		if worlds then
			XEL.thread(look_inside, player)
		end
		tell(player)
		Decor.tell(player)
		Decor.look(player)
	end
end)
set_interval(5000, function()
	for _, player in Housing.ready and XEL.getPlayers() or {} do
		mark(player)
	end
end)

-- Through the real door of a ready-made inside: the street behind it isn't theirs. Their game says so, and can only put them out.
net.on("xel_housing:out", function(source)
	local player = XEL.getPlayer(source)
	local p = player and all[inside[source]]
	local point = p and base_of(p).points.inside
	local who = point and point.ready and not coming[source] and record(source)
	if who and who.zone == WORLDS + p.id and free(player) and XEL.distance(who.pos, point) <= OUTSIDE then
		XEL.thread(go_out, player, base_of(p).entry)
	end
end)

net.on("xel_housing:hello", function(source)
	Decor.forget_player(source)
	shown[source], marked[source], signed[source], housed[source] = nil, nil, nil, nil
end)

XEL.on("playerLoaded", function(player)
	local source = player.source
	shown[source], marked[source], signed[source], housed[source] = nil, nil, nil, nil
	-- They left the game in there: back at the entrance, or they would stand in the same rooms in everyone's world.
	local id = player:getMeta("housing")
	if not id then
		return
	end
	XEL.thread(function()
		-- After a restart of this script they are there before the properties are.
		while not Housing.ready do
			XEL.wait(200)
			if player.source ~= source or XEL.getPlayer(source) ~= player then
				return
			end
		end
		local who = record(source)
		if inside[source] or not who then
			return
		end
		local p = all[id]
		if p and base_of(p).points.inside and who.zone == WORLDS + p.id then
			inside[source] = p.id -- still in there: only this script started again
		else
			go_out(player, p and base_of(p).entry)
		end
	end)
end)

XEL.on("playerUnloaded", function(_, _, source)
	Decor.forget_player(source)
	if inside[source] and worlds then
		set_zone(source, 0)
	end
	inside[source], coming[source], shown[source], marked[source], signed[source], housed[source] = nil, nil, nil, nil, nil, nil
end)

on("player_left", function(who)
	Decor.forget_player(who.id)
	inside[who.id], coming[who.id], shown[who.id], marked[who.id], signed[who.id], housed[who.id], using[who.id] = nil, nil, nil, nil, nil, nil, nil
end)

-- A lock that is gone: its number may be another door's one day.
on("xel_doors:removed", function(door)
	for _, p in all do
		local i = table.find(p.doors, door)
		if i then
			table.remove(p.doors, i)
			Housing.save(p)
		end
	end
end)

-- Put down anywhere with /place: everyone has their own weapons in it.
XEL.registerPlaceType("locker", {
	label = function()
		return say("ownLocker")
	end,
	prompt = function()
		return say("promptLocker")
	end,
}, function(player)
	local size = Config.locker
	gesture(player, "storage")
	player:openStash("locker:" .. player.citizenid, { label = say("ownLocker"), slots = size.slots, maxWeight = size.weight, only = "weapons" })
end)

---------------------------------------------------------------------------
-- The app in the game's phone (xel_phone)
---------------------------------------------------------------------------

local LISTED = 12 -- of those for sale, the nearest first

function Housing.phone(player, go)
	local at = player:position()
	local mine, sale = {}, {}
	for _, p in all do
		if not kind_of(p).units or p.parent then
			local far = at and XEL.distance(base_of(p).entry, at) or 0
			if may(p, player.citizenid) then
				local text = if not is_owner(p, player.citizenid)
					then say("phoneKey", { name = p.name })
					elseif (p.till or 0) > 0 then say("phoneTill", { name = p.name, price = XEL.money(p.till) })
					else p.name
				table.insert(mine, { text = text, go = tostring(p.id), name = p.name })
			elseif not p.owner then
				table.insert(sale, { text = say("phoneSale", { name = p.name, price = XEL.money(p.price) }), go = tostring(p.id), far = far })
			end
		end
	end
	table.sort(mine, function(a, b)
		return a.name < b.name or (a.name == b.name and a.go < b.go)
	end)
	table.sort(sale, function(a, b)
		return a.far < b.far or (a.far == b.far and a.go < b.go)
	end)
	local rows = {}
	for _, row in mine do
		table.insert(rows, { text = row.text, go = row.go })
	end
	for i = 1, math.min(#sale, LISTED) do
		table.insert(rows, { text = sale[i].text, go = sale[i].go })
	end
	local route
	if type(go) == "string" and XEL.cooldown(player.source, "phone", 0.5) then
		if go == "nearest" then
			go = sale[1] and sale[1].go or ""
		end
		local p = all[tonumber(go) or 0]
		-- The way to one that isn't theirs and isn't for sale is nobody's business.
		if p and (may(p, player.citizenid) or not p.owner) then
			local base = base_of(p)
			local entry = not may(p, player.citizenid) and sign_of(base) and base.sign or base.entry
			route = { x = entry.x, y = entry.y, z = entry.z }
		elseif player.source then
			player:notify(say("phoneNoSale"), "info")
		end
	end
	return {
		name = say("phoneApp"),
		head = say("phoneApp"),
		under = if #mine == 0 then say("phoneNone") else say("phoneCount", { count = #mine }),
		first = { text = say("phoneNearest"), go = "nearest" },
		list = say("phoneMine"),
		rows = #rows > 0 and rows or { say("phoneNone") },
		route = route,
	}
end
XEL.registerCallback("phone", Housing.phone)
