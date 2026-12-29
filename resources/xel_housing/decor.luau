-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The furniture of a property: what was there and is taken out, what is bought, put down, moved, put away and sold. A player's game
-- shows where a piece would stand and says where it was left; the right, the price, the place and the number are looked at here.

local record = player -- the platform's player(id): below, `player` is a character
local all, say, words = Housing.all, Housing.say, Housing.words
local S = Config.decor

local ARM = 7 -- metres: how far from them a piece is put down or taken out
local ROUND = 45 -- metres from its rooms: who is told of the furniture of a place in everyone's world
local AWAY = 45 -- seconds to get to its rooms: their game may load the place first
local GONE = 3 -- seconds out of them, once there, before they are done
local GATHER = 12 -- what stands on a piece goes with it: at most so many things
local WAY_IN = 0.9 -- metres kept free around the point where one arrives

Decor = {}

-- id of a property -> {pieces = {{n, key, paid, x?, y?, z?, h?}}, gone = {{n, g, m, x, y, z}}, last, rev}
-- pieces: bought; one without a place is put away. gone: the game's own, out of sight; `g` is the piece they went with.
local kept = {}
local at_work = {} -- source -> {id, hold?, seen}: who is decorating what. hold: {act = "buy" | "set", n?}, the piece in their hands
local told = {} -- source -> {[id] = rev}
local busy = Housing.busy -- id -> true: it is being sold, or something in it paid. One lock for both
local asking = {} -- source -> true: one menu at a time
local goods, category = {}, {} -- key -> its line of catalogue.luau, and its category

for _, c in Catalogue or {} do
	for _, piece in c.pieces do
		goods[piece.key], category[piece.key] = piece, c
	end
end

local function label(def): string
	local l = def and def.label
	if type(l) == "table" then
		l = l[XEL.language(Config.locale)] or l.en
	end
	return type(l) == "string" and l or "?"
end

local function word(name: string): string
	return words.get("things", name) or name
end

---------------------------------------------------------------------------
-- Its rooms, and who may
---------------------------------------------------------------------------

-- {world, contains(at), x, y, z}: where furniture may stand. Nil: nobody said.
local function rooms_of(p)
	local base = Housing.base_of(p)
	local point = base.points.inside
	if not point and p.parent then
		return nil -- flats without an inside of their own share one door, and nothing says whose room is whose
	end
	local ready = point and point.ready and (Config.insides or {})[point.ready]
	local box = ready and ready.rooms or not (point and point.ready) and base.rooms or nil
	local world = point and Housing.WORLDS + p.id or 0
	if box and (box.own == true) == (point ~= nil) or ready and box then
		return {
			world = world, x = (box.x1 + box.x2) / 2, y = (box.y1 + box.y2) / 2, z = (box.z1 + box.z2) / 2,
			contains = function(at, more: number?)
				local m = more or 0
				return at.x >= box.x1 - m and at.x <= box.x2 + m and at.y >= box.y1 - m and at.y <= box.y2 + m and at.z >= box.z1 - m and at.z <= box.z2 + m
			end,
		}
	elseif point then
		-- Alone in there: around where one arrives will do.
		return {
			world = world, x = point.x, y = point.y, z = point.z,
			contains = function(at, more: number?)
				local m = more or 0
				return math.sqrt((at.x - point.x) ^ 2 + (at.y - point.y) ^ 2) <= S.around + m and math.abs(at.z - point.z) <= 6 + m
			end,
		}
	end
	return nil
end
Decor.rooms_of = rooms_of

local function may_decorate(p, citizenid: string): boolean
	if S.most <= 0 then
		return false
	elseif Housing.is_owner(p, citizenid) then
		return true
	end
	for _, key in p.keys do
		if key.id == citizenid then
			return key.decor == true
		end
	end
	return false
end

-- For the menus: there is something to furnish, and they may.
function Decor.can(player, p): boolean
	return may_decorate(p, player.citizenid) and rooms_of(p) ~= nil
end

-- Whether they are in its rooms, in the right world and on their feet: where they stand if so.
local function there(player, p, more: number?)
	local who = player.source and record(player.source)
	local rooms = rooms_of(p)
	if not who or not who.pos or not rooms or who.zone ~= rooms.world or not Housing.free(player) or not rooms.contains(who.pos, more or 2) then
		return nil
	end
	return who.pos
end

local function decor_of(p)
	local d = kept[p.id]
	if not d then
		d = { pieces = {}, gone = {}, last = 0, rev = 1 }
		kept[p.id] = d
	end
	return d
end

local function find(list, n)
	for i, one in list do
		if one.n == n then
			return one, i
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Keeping it
---------------------------------------------------------------------------

-- Waits. False: it isn't kept, and what was done must be undone.
local function store(p): boolean
	local d = kept[p.id]
	if not d or all[p.id] ~= p then
		return false
	end
	local problem = XEL.await(function(resolve)
		db.run("INSERT INTO xel_property_decor(property, data) VALUES(?, ?) ON CONFLICT(property) DO UPDATE SET data = excluded.data",
			{ p.id, json.encode({ pieces = d.pieces, gone = d.gone, last = d.last }) }, function(_, why)
				resolve(why or false)
			end)
	end)
	if problem then
		print(`database: the furniture of property {p.id} is not saved: {problem}`)
	end
	return not problem
end

local function forget(id: number)
	db.run("DELETE FROM xel_property_decor WHERE property = ?", { id }, function(_, problem)
		if problem then
			print(`database: the furniture of property {id} is not removed: {problem}`)
		end
	end)
end

-- Called once, when the properties are known. Waits. False: it can't be read, and nothing may be written over it.
function Decor.load(): boolean
	-- A restart of this script alone leaves their games' half running: whoever decorated is done, and what they held is let go.
	for _, who in players() do
		net.emit(who.id, "xel_housing:work")
	end
	db.run("CREATE TABLE IF NOT EXISTS xel_property_decor(property INTEGER PRIMARY KEY, data TEXT NOT NULL)", {}, function(_, problem)
		if problem then
			print("database: " .. tostring(problem))
		end
	end)
	local rows, problem = XEL.await(function(resolve)
		db.all("SELECT property, data FROM xel_property_decor", {}, resolve)
	end)
	if not rows then
		print(`the furniture can't be read ({problem}): nobody decorates until a restart`)
		S.most = 0
		return false
	end
	for _, row in rows do
		local id = tonumber(row.property)
		local ok, d = pcall(json.decode, row.data)
		if id and not all[id] then
			forget(id) -- its number may be given again
		elseif id and ok and type(d) == "table" then
			for _, piece in d.pieces or {} do
				if not goods[piece.key] then
					piece.x, piece.y, piece.z, piece.h = nil, nil, nil, nil -- no longer in catalogue.luau: with those put away, to be sold
				end
			end
			kept[id] = { pieces = d.pieces or {}, gone = d.gone or {}, last = d.last or 0, rev = 1 }
		end
	end
	return true
end

---------------------------------------------------------------------------
-- What games show
---------------------------------------------------------------------------

local function public(d)
	local pieces, gone = {}, {}
	for _, piece in d.pieces do
		local def = goods[piece.key]
		if piece.x and def then
			table.insert(pieces, { n = piece.n, m = def.model, x = piece.x, y = piece.y, z = piece.z, h = piece.h, t = label(def) })
		end
	end
	for _, g in d.gone do
		table.insert(gone, { n = g.n, m = g.m, x = g.x, y = g.y, z = g.z })
	end
	return { pieces = pieces, gone = gone }
end

-- Everybody in there, or near its rooms if they are in everyone's world, sees the same.
function Decor.tell(player)
	local source = player.source
	local who = source and record(source)
	if not who or not who.pos then
		return
	end
	local before, after = told[source] or {}, {}
	for id, d in kept do
		local p = all[id]
		local rooms = p and (#d.pieces > 0 or #d.gone > 0) and rooms_of(p)
		if rooms and rooms.world == who.zone and (rooms.world ~= 0 or XEL.distance(rooms, who.pos) <= ROUND) then
			after[id] = d.rev
		end
	end
	-- What goes first: two flats may share the same rooms.
	for id in before do
		if not after[id] then
			net.emit(source, "xel_housing:decor", id)
		end
	end
	for id, rev in after do
		if before[id] ~= rev then
			net.emit(source, "xel_housing:decor", id, public(kept[id]))
		end
	end
	told[source] = after
end

local function changed(p)
	local d = decor_of(p)
	d.rev += 1
	for _, player in XEL.getPlayers() do
		Decor.tell(player)
	end
end

function Decor.forget_player(source: number)
	told[source], at_work[source], asking[source] = nil, nil, nil
end

---------------------------------------------------------------------------
-- Decorating
---------------------------------------------------------------------------

local function show_work(source: number)
	local w = at_work[source]
	local p = w and all[w.id]
	if not p then
		return net.emit(source, "xel_housing:work")
	end
	net.emit(source, "xel_housing:work", {
		id = p.id, title = p.name, note = say("decorCount", { count = #decor_of(p).pieces, most = S.most }), prompt = say("decorate"),
		things = words.get("things"), keys = say("decorKeys"), more = say("decorMore"),
	})
end

local function stop(source: number)
	if at_work[source] then
		at_work[source] = nil
		show_work(source)
	end
end

Decor.quit = stop -- they go out: done at once, with nothing left in their hands

-- `arriving`: they are on their way in.
function Decor.start(player, p, arriving: boolean?)
	if not player.source or not Decor.can(player, p) then
		return
	elseif not arriving and not there(player, p) then
		return player:notify(say("decorWhere"), "info")
	end
	at_work[player.source] = { id = p.id, seen = now() }
	show_work(player.source)
end

-- It changed hands, or its rooms did: those who may not any more are done.
function Decor.stop_all(p)
	for source, w in table.clone(at_work) do
		local player = XEL.getPlayer(source)
		if w.id == p.id and not (player and Decor.can(player, p)) then
			stop(source)
		end
	end
end

-- Each second: those who left are done.
function Decor.look(player)
	local source = player.source
	local w = source and at_work[source]
	if not w then
		return
	end
	local p = all[w.id]
	if not p or not Decor.can(player, p) then
		stop(source)
	elseif there(player, p, 12) then
		w.seen, w.been = now(), true
	elseif now() - w.seen > (if w.been then GONE else AWAY) or not Housing.free(player) then
		stop(source)
	end
end

-- The one they decorate, if they still may and are in there.
local function working(player)
	local w = player.source and at_work[player.source]
	local p = w and all[w.id]
	if p and Decor.can(player, p) and there(player, p) then
		return p, w
	end
	return nil
end

local function number(v): number?
	return type(v) == "number" and v == v and math.abs(v) < 100000 and v or nil
end

-- A place a game told of, once it is one: in the rooms, within reach.
local function place(player, p, t)
	local at = type(t) == "table" and { x = number(t.x), y = number(t.y), z = number(t.z) }
	local me = there(player, p)
	if not at or not at.x or not at.y or not at.z or not me then
		return nil, "failed"
	elseif XEL.distance(at, me) > ARM then
		return nil, "decorFar"
	elseif not (rooms_of(p) :: any).contains(at) then
		return nil, "decorOutside"
	end
	return at
end

-- What a piece brings back: a part of what was paid, or of its price of today if that is lower.
local function worth(piece): number
	local def = goods[piece.key]
	return math.floor(math.min(piece.paid or 0, def and def.price or math.huge) * math.clamp(S.resale, 0, 1))
end

-- Of all of them, for when the city takes the property back.
function Decor.worth(p): number
	local sum = 0
	for _, piece in (kept[p.id] or { pieces = {} }).pieces do
		sum += worth(piece)
	end
	return sum
end

-- Its rooms are as the game made them, and nothing in there is anyone's.
function Decor.wipe(p)
	if kept[p.id] then
		kept[p.id] = nil
		forget(p.id)
		for _, player in XEL.getPlayers() do
			Decor.tell(player)
		end
	end
	Decor.stop_all(p)
end

-- It has other rooms now: what was bought is put away, and waits there.
function Decor.pack(p)
	local list = Housing.units_of(p)
	table.insert(list, p)
	for _, one in list do
		local d = kept[one.id]
		if d then
			for _, piece in d.pieces do
				piece.x, piece.y, piece.z, piece.h = nil, nil, nil, nil
			end
			d.gone = {}
			changed(one)
			XEL.thread(store, one)
		end
		Decor.stop_all(one)
	end
end

-- Its rooms were marked again: what is no longer in them is put away, and the game's own things out there are back.
function Decor.fit(p)
	local list = Housing.units_of(p)
	table.insert(list, p)
	for _, one in list do
		local d, rooms = kept[one.id], rooms_of(one)
		if d and rooms then
			for _, piece in d.pieces do
				if piece.x and not rooms.contains(piece) then
					piece.x, piece.y, piece.z, piece.h = nil, nil, nil, nil
				end
			end
			for i = #d.gone, 1, -1 do
				if not rooms.contains(d.gone[i]) then
					table.remove(d.gone, i)
				end
			end
			changed(one)
			XEL.thread(store, one)
		end
	end
end

local function sorted(list)
	table.sort(list, function(a, b)
		return a.label < b.label or (a.label == b.label and a.n < b.n)
	end)
	return list
end

-- Runs `fn` while no payment and no other change of its furniture is under way.
local function alone(player, p, fn)
	if busy[p.id] then
		return player:notify(say("decorBusy"), "warning")
	end
	busy[p.id] = true
	local ok, problem = pcall(fn)
	busy[p.id] = nil
	if not ok then
		error(problem, 0)
	end
end

-- In their hands: their game shows it in front of them until it is put down or let go.
local function hold(player, p, act: string, list, at: number, n: number?)
	local w = at_work[player.source]
	if w and w.id == p.id then
		w.hold = { act = act, n = n }
		net.emit(player.source, "xel_housing:hold", { list = list, at = at, n = n })
	end
end

local function shown(def, price: boolean?)
	return { key = def.key, model = def.model, wall = def.wall == true or nil, label = label(def), price = price and XEL.money(def.price) or nil }
end

local function full(player, p): boolean
	if #decor_of(p).pieces >= S.most then
		player:notify(say("decorFull", { most = S.most }), "warning")
		return true
	end
	return false
end

local function shop(player, p)
	while working(player) == p and not full(player, p) do
		local items = {}
		for i, c in Catalogue do
			table.insert(items, { label = label(c), right = tostring(#c.pieces), value = i })
		end
		local c = Catalogue[player:menu({ title = say("decorBuy"), subtitle = p.name, items = items, game = true, near = false })]
		if not c then
			return
		end
		items = {}
		local list = {}
		for i, def in c.pieces do
			table.insert(items, { label = label(def), right = XEL.money(def.price), value = i })
			table.insert(list, shown(def, true))
		end
		local i = player:menu({ title = label(c), subtitle = p.name, items = items, game = true, near = false })
		if i and working(player) == p then
			return hold(player, p, "buy", list, i)
		end
	end
end

local function sell(player, p, piece)
	local price = worth(piece)
	if not Housing.is_owner(p, player.citizenid) or price <= 0 then
		return
	end
	if not player:confirm(say("decorSellAsk", { name = label(goods[piece.key]) }), say("decorSellText", { price = XEL.money(price) })) then
		return
	end
	if working(player) ~= p or not Housing.is_owner(p, player.citizenid) then
		return
	end
	alone(player, p, function()
		local d = decor_of(p)
		local one, i = find(d.pieces, piece.n)
		if not one or worth(one) ~= price then
			return player:notify(say("failed"), "error")
		end
		table.remove(d.pieces, i)
		if not store(p) then
			table.insert(d.pieces, one)
			return player:notify(say("failed"), "error")
		end
		local reason = say("decorSold", { name = label(goods[one.key]) })
		local ok, problem = player:addMoney("bank", price, reason)
		if not ok then
			print(`owed: {price} (bank) to {player.fullname} {player.citizenid}, furniture of property {p.id}: {problem}`)
		end
		player:notify(say("decorGot", { name = label(goods[one.key]), price = XEL.money(price) }), "success")
		changed(p)
		show_work(player.source)
	end)
end

local function put_away(player, p, n: number)
	alone(player, p, function()
		local piece = find(decor_of(p).pieces, n)
		if not piece or not piece.x then
			return
		end
		local x, y, z, h = piece.x, piece.y, piece.z, piece.h
		piece.x, piece.y, piece.z, piece.h = nil, nil, nil, nil
		if not store(p) then
			piece.x, piece.y, piece.z, piece.h = x, y, z, h
			return player:notify(say("failed"), "error")
		end
		changed(p)
	end)
end

local function away(player, p)
	while working(player) == p do
		local items = {}
		for _, piece in decor_of(p).pieces do
			if not piece.x then
				table.insert(items, { label = label(goods[piece.key]), n = piece.n, value = piece.n })
			end
		end
		if #items == 0 then
			return
		end
		local n = player:menu({ title = say("decorAway"), subtitle = p.name, items = sorted(items), game = #items <= 12, near = false })
		local piece = n and find(decor_of(p).pieces, n)
		if not piece or piece.x or working(player) ~= p then
			return
		end
		local def, act = goods[piece.key], "set"
		if Housing.is_owner(p, player.citizenid) and worth(piece) > 0 then
			act = player:menu({ title = label(def), subtitle = p.name, game = true, near = false, items = {
				{ label = say("decorPut"), value = "set", disabled = def == nil },
				{ label = say("decorSell"), right = XEL.money(worth(piece)), value = "sell" },
			} })
		end
		if act == "sell" then
			sell(player, p, piece)
		elseif act == "set" and def and working(player) == p then
			return hold(player, p, "set", { shown(def) }, 1, n)
		end
	end
end

-- What was taken out, to have it back. `g`: only what went with that one; nil, everything.
local function give_back(player, p, g: number?)
	alone(player, p, function()
		local d = decor_of(p)
		local before, left = d.gone, {}
		for _, one in before do
			if g and one.g ~= g then
				table.insert(left, one)
			end
		end
		d.gone = left
		if not store(p) then
			d.gone = before
			return player:notify(say("failed"), "error")
		end
		changed(p)
	end)
end

local function gone(player, p)
	while working(player) == p do
		local items, me = {}, there(player, p) :: any
		for _, one in decor_of(p).gone do
			if one.g == one.n and me then
				table.insert(items, { label = word(Pieces_word(one.m) or "thing"), right = `{math.floor(XEL.distance(one, me) + 0.5)} m`, n = one.n, value = one.n })
			end
		end
		if #items == 0 then
			return
		end
		sorted(items)
		if #items > 1 then
			table.insert(items, 1, { label = say("decorAllBack"), value = "all" })
		end
		local g = player:menu({ title = say("decorGone"), subtitle = p.name, items = items, game = #items <= 12, near = false })
		if not g or working(player) ~= p then
			return
		end
		give_back(player, p, g ~= "all" and g or nil)
	end
end

-- One of the game's own, and what stands on it. All that a game says of them is looked at: what they are goes by pieces.luau.
local function take_out(player, p, list)
	local d = decor_of(p)
	if #d.gone + #list > S.gone then
		return player:notify(say("decorGoneFull", { most = S.gone }), "warning")
	end
	alone(player, p, function()
		local before = d.gone
		d.gone = table.clone(before)
		local g
		for _, one in list do
			d.last += 1
			g = g or d.last
			table.insert(d.gone, { n = d.last, g = g, m = one.m, x = one.x, y = one.y, z = one.z })
		end
		if not store(p) then
			d.gone = before
			return player:notify(say("failed"), "error")
		end
		changed(p)
	end)
end

local function read_original(player, p, t)
	if type(t) ~= "table" or type(t.m) ~= "string" or not t.m:match("^0x%x+$") or not Pieces_word(t.m) then
		return nil
	end
	local at = place(player, p, t)
	if not at then
		return nil
	end
	for _, one in decor_of(p).gone do
		if one.m == t.m and XEL.distance(one, at) < 0.05 then
			return nil
		end
	end
	return { m = t.m, x = at.x, y = at.y, z = at.z }
end

-- They pressed the key: on one of their pieces ({n}), on one of the game's ({m, x, y, z, on = {...}}), or on nothing.
local function press(player, what)
	local p = working(player)
	if not p then
		return
	end
	local d = decor_of(p)
	local piece = type(what) == "table" and find(d.pieces, what.n)
	piece = piece and piece.x and piece or nil
	local list = {}
	if not piece and type(what) == "table" and what.m then
		list[1] = read_original(player, p, what)
		if list[1] and type(what.on) == "table" then
			for i = 1, GATHER do
				local one = read_original(player, p, what.on[i])
				table.insert(list, one)
			end
		end
	end
	local items, title = {}, p.name
	if piece then
		title = label(goods[piece.key])
		table.insert(items, { label = say("decorMove"), value = "move" })
		table.insert(items, { label = say("decorStore"), value = "store" })
		if Housing.is_owner(p, player.citizenid) and worth(piece) > 0 then
			table.insert(items, { label = say("decorSell"), right = XEL.money(worth(piece)), value = "sell" })
		end
	elseif list[1] then
		title = word(Pieces_word(list[1].m) :: string)
		table.insert(items, { label = say("decorTake", { name = title }), value = "take" })
	end
	table.insert(items, { label = say("decorBuy"), value = "shop" })
	local stored, out = 0, 0
	for _, one in d.pieces do
		stored += one.x and 0 or 1
	end
	for _, one in d.gone do
		out += one.g == one.n and 1 or 0
	end
	if stored > 0 then
		table.insert(items, { label = say("decorAway"), right = tostring(stored), value = "away" })
	end
	if out > 0 then
		table.insert(items, { label = say("decorGone"), right = tostring(out), value = "gone" })
	end
	table.insert(items, { label = say("decorDone"), value = "done" })
	local act = player:menu({ title = title, subtitle = say("decorate"), items = items, game = true, near = false })
	if act == "done" then
		return player.source and stop(player.source)
	elseif not act or working(player) ~= p then
		return
	elseif act == "shop" then
		shop(player, p)
	elseif act == "away" then
		away(player, p)
	elseif act == "gone" then
		gone(player, p)
	elseif act == "take" then
		take_out(player, p, list)
	elseif piece and act == "store" then
		put_away(player, p, piece.n)
	elseif piece and act == "sell" then
		sell(player, p, piece)
	elseif piece and act == "move" and piece.x and goods[piece.key] and find(d.pieces, piece.n) then
		hold(player, p, "set", { shown(goods[piece.key]) }, 1, piece.n)
	end
end

net.on("xel_housing:piece", function(source, what)
	local player = XEL.getPlayer(source)
	if not player or not at_work[source] or at_work[source].hold or asking[source] or not XEL.cooldown(source, "piece", 0.3) then
		return
	end
	asking[source] = true
	XEL.thread(function()
		local ok, problem = pcall(press, player, what)
		asking[source] = nil
		if not ok then
			print(`furniture: {problem}`)
		end
	end)
end)

---------------------------------------------------------------------------
-- Putting down
---------------------------------------------------------------------------

local function pay(player, price: number, reason: string): (string?, string?)
	for _, account in Config.accounts do
		if player:getMoney(account) >= price then
			local ok, why = player:removeMoney(account, price, reason)
			return ok and account or nil, why
		end
	end
	return nil, "not_enough_money"
end

local function buy(player, p, key: string, at): string?
	local def, d = goods[key], decor_of(p)
	local world = (rooms_of(p) :: any).world
	if #d.pieces >= S.most then
		return "decorFull"
	end
	local account, why = pay(player, def.price, say("decorReason", { name = label(def) }))
	if not account then
		return why == "not_enough_money" and "poor" or "failed"
	end
	d = decor_of(p)
	d.last += 1
	local piece = { n = d.last, key = key, paid = def.price, x = at.x, y = at.y, z = at.z, h = at.h }
	-- The staff gave it other rooms while it was being paid for: with those put away.
	local rooms = rooms_of(p)
	if not rooms or rooms.world ~= world or not rooms.contains(at) then
		piece.x, piece.y, piece.z, piece.h = nil, nil, nil, nil
	end
	table.insert(d.pieces, piece)
	-- Paying took a moment: it may have been sold meanwhile.
	if not may_decorate(p, player.citizenid) or not store(p) then
		local _, i = find(d.pieces, piece.n)
		if i then
			table.remove(d.pieces, i)
		end
		local back, problem = player:addMoney(account, def.price, say("decorRefund", { name = label(def) }))
		if not back then
			print(`owed: {def.price} ({account}) to {player.fullname} {player.citizenid}, furniture of property {p.id}: {problem}`)
		end
		return "failed"
	end
	return nil
end

local function set(p, n: number, at): string?
	local piece = find(decor_of(p).pieces, n)
	if not piece then
		return "failed"
	end
	local x, y, z, h = piece.x, piece.y, piece.z, piece.h
	piece.x, piece.y, piece.z, piece.h = at.x, at.y, at.z, at.h
	if not store(p) then
		piece.x, piece.y, piece.z, piece.h = x, y, z, h
		return "failed"
	end
	return nil
end

-- {key, x, y, z, h}: where they left it. Anything else: they let go.
net.on("xel_housing:put", function(source, what)
	local player = XEL.getPlayer(source)
	local w = at_work[source]
	if not player or not w or not w.hold then
		return
	elseif type(what) ~= "table" then
		w.hold = nil
		return net.emit(source, "xel_housing:held", true)
	elseif w.hold.under or not XEL.cooldown(source, "put", 0.3) then
		return
	end
	local held = w.hold
	held.under = true
	XEL.thread(function()
		local why
		local ok, problem = pcall(function()
			local p = working(player)
			if not p then
				why = "decorWhere"
				return
			end
			local at, no = place(player, p, what)
			local h = number(what.h)
			local point = Housing.base_of(p).points.inside
			if not at or not h then
				why = no or "failed"
			elseif held.act == "buy" and not goods[what.key] then
				why = "failed"
			elseif rooms_of(p).world ~= 0 and point and math.sqrt((at.x - point.x) ^ 2 + (at.y - point.y) ^ 2) < WAY_IN and not (goods[what.key] or {}).wall then
				why = "decorWayIn"
			elseif busy[p.id] then
				why = "decorBusy"
			else
				(at :: any).h = h % 360
				alone(player, p, function()
					why = if held.act == "buy" then buy(player, p, what.key, at) else set(p, held.n, at)
				end)
				if not why then
					changed(p)
				end
			end
		end)
		held.under = nil
		if not ok then
			print(`furniture: {problem}`)
			why = "failed"
		end
		if why and player.source then
			player:notify(say(why, { most = S.most }), "warning")
		elseif w.hold == held then
			w.hold = nil
		end
		if at_work[source] == w then
			net.emit(source, "xel_housing:held", why == nil)
			show_work(source)
		end
	end)
end)

---------------------------------------------------------------------------
-- The command
---------------------------------------------------------------------------

XEL.registerCommand("decorate", { help = function() return say("decorHelp") end, playersOnly = true }, function(ctx)
	local player = ctx.player
	if player.source and at_work[player.source] then
		return stop(player.source)
	end
	for _, p in Housing.ready and all or {} do
		if Decor.can(player, p) and there(player, p) then
			return Decor.start(player, p)
		end
	end
	player:notify(say("decorWhere"), "info")
end)
