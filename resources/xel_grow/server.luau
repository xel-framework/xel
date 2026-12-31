-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Plants that grow on the server's clock, and stations that turn what they give into something to sell. Each one is a
-- real object in the world (the platform's prop.place), saved in this resource's own database, and decided here: a
-- player's game only says that a key was pressed near one.
--
-- Items move in the core's database and plants in ours, so a server killed in between could give a harvest twice. A
-- change that gives or takes items is therefore marked on the plant first (its claim), and the exchange of items carries
-- a receipt into the character's data, in the same step. A claim still there afterwards is settled by that receipt: there
-- it is done, else it is undone. Nothing is given twice, and nothing is lost.

local record = player -- the platform's player(id): elsewhere `player` is a character

-- What the other files of this resource share. Kinds of station: kind name -> {status, words, rows, actions, ready,
-- contents, tick?}, each called with the station and its settings (lab.luau adds its own).
Grow = { kinds = {} }
local HOUR = 3600
local RECEIPTS = 30 -- receipts kept with a character
local SETTLE = 30 -- seconds a claim is left to its exchange before it is settled by its receipt

local function texts()
	return Config.text[XEL.language(Config.locale)] or Config.text.en
end

local function say(key: string, values): string
	local text = texts()[key] or Config.text.en[key] or key
	return (text:gsub("{(%w+)}", function(k)
		local v = values and values[k]
		return v ~= nil and tostring(v) or "{" .. k .. "}"
	end))
end

local function item_text(name: string)
	local items = texts().items or {}
	return items[name] or Config.text.en.items[name] or { name, "" }
end

local function label_of(name: string): string
	local item = XEL.shared.items[name]
	return item and item.label or name
end

for name, def in Config.items do
	XEL.registerItem(name, {
		label = function() return item_text(name)[1] end,
		description = function() return item_text(name)[2] end,
		weight = def.weight,
		stack = def.stack,
	})
end

---------------------------------------------------------------------------
-- What is in the world
---------------------------------------------------------------------------

-- id -> thing. Saved: id, kind ("plant" or "station"), type (a key of Config.plants or Config.stations), owner (a
-- citizen id), x, y, z, h, zone, born, and for a plant at, growth, water, feed, health, care, total, ripeAt, dead; for a
-- station batch = {count, purity, ready}. claim = {op, by, at, after} while items move; pending while it is being made.
-- Kept here only: prop, model, words, busy.
local things = {}
local by_prop = {} -- prop id -> thing
local last_id = 0
local loaded = false

local SAVED = { "id", "kind", "type", "owner", "x", "y", "z", "h", "zone", "born", "at", "growth", "water", "feed", "health",
	"care", "total", "ripeAt", "dead", "batch", "claim", "pending", "saved" }

-- Waits. Whether it was written.
local function write(sql: string, values): boolean
	local ok, problem = XEL.await(function(resolve)
		db.run(sql, values, function(_, problem)
			resolve(problem == nil, problem)
		end)
	end)
	if not ok then
		print(`database: {problem}`)
	end
	return ok == true
end

local function save(t): boolean
	t.saved = os.time()
	local row = {}
	for _, key in SAVED do
		row[key] = t[key]
	end
	return write("INSERT INTO xel_grow(id, kind, data) VALUES(?, ?, ?) ON CONFLICT(id) DO UPDATE SET kind = excluded.kind, data = excluded.data",
		{ t.id, t.kind, json.encode(row) })
end

local function plant_def(t)
	return t.kind == "plant" and Config.plants[t.type] or nil
end

local function station_def(t)
	return t.kind == "station" and Config.stations[t.type] or nil
end

---------------------------------------------------------------------------
-- Growing
---------------------------------------------------------------------------

-- Share of `dt` seconds during which a need that starts at `level` and goes down `rate` an hour is above 0; and the
-- level after.
local function drain(level: number, rate: number, dt: number): (number, number)
	local after = level - rate * dt / HOUR
	if level <= 0 then
		return 0, 0
	elseif after >= 0 or rate <= 0 then
		return 1, math.max(after, 0)
	end
	return level / (rate * dt / HOUR), 0
end

-- Brings a plant to `now`, a minute at a time, so that a plant brought there in one go or in many ends the same.
local function advance(t, now: number)
	local def = plant_def(t)
	if not def or t.dead or t.pending then
		t.at = now
		return
	end
	while t.at < now do
		local dt = math.min(60, now - t.at)
		local wet, water = drain(t.water, def.water, dt)
		local fed, feed = drain(t.feed, def.feed, dt)
		t.water, t.feed = water, feed
		if t.growth < 1 then
			t.growth = math.min(1, t.growth + dt / (def.minutes * 60) * wet * (1 + (def.boost - 1) * fed))
			t.care += dt * wet * (0.7 + 0.3 * fed)
			t.total += dt
			if t.growth >= 1 then
				t.ripeAt = t.at + dt
			end
		end
		t.health = math.clamp(t.health - def.dry * dt / HOUR * (1 - wet) + def.heal * dt / HOUR * wet, 0, 100)
		t.at += dt
		if t.health <= 0 or (t.ripeAt and t.at - t.ripeAt > def.ripeHours * HOUR) then
			t.dead = true
			t.at = now
			return
		end
	end
end

-- How well it was looked after, from 0 to 1.
local function quality(t): number
	local care = t.total > 0 and t.care / t.total or 0
	return math.clamp(care * t.health / 100, 0, 1)
end

local function between(range, q: number): number
	return math.floor(range[1] + (range[2] - range[1]) * q + 0.5)
end

local function ripe(t): boolean
	return t.kind == "plant" and not t.dead and t.growth >= 1
end

local function thirsty(t): boolean
	return t.kind == "plant" and not t.dead and t.water < 30
end

local function kind_of(t)
	local def = station_def(t)
	return def and Grow.kinds[def.kind or "dry"], def
end

-- Something is there to take.
local function ready(t): boolean
	local kind, def = kind_of(t)
	return kind ~= nil and kind.ready(t, def) == true
end

local function model_of(t): string?
	local def = plant_def(t)
	if def then
		if t.dead then
			return def.dead
		end
		local model = nil
		for _, stage in def.stages do
			if t.growth >= stage.at then
				model = stage.model
			end
		end
		return model
	end
	local station = station_def(t)
	return station and station.model
end

local function words_of(t): string
	if t.kind == "station" then
		local kind, def = kind_of(t)
		return kind.words(t, def)
	elseif t.dead then
		return say("promptDead")
	elseif ripe(t) then
		return say("promptHarvest")
	elseif thirsty(t) then
		return say("promptWater")
	end
	return say("promptLook")
end

---------------------------------------------------------------------------
-- The objects in the world
---------------------------------------------------------------------------

-- How players reach them: with the game's own prompt on the object, where the platform has it and the core isn't set
-- to menus; else with XEL's prompt, which this resource's client script shows near them.
local props = type(prop) == "table" and type(prop.place) == "function"
local prompts = props and type(prop.set) == "function"
local menus = false

local function native(): boolean
	return prompts and not menus
end

-- Whether this one carries the game's prompt: not a station set to XEL's (`gamePrompt = false`, a model too small).
local function native_on(t): boolean
	local def = station_def(t)
	return native() and not (def and def.gamePrompt == false)
end

local function hide(t)
	if t.prop then
		by_prop[t.prop] = nil
		pcall(prop.remove, t.prop)
	end
	t.prop, t.model, t.words = nil, nil, nil
end

-- Puts the object as it should be: another model is another object; other words are changed on it.
local function show(t)
	if not props or t.pending then
		return
	end
	local model = model_of(t)
	local words = native_on(t) and words_of(t) or false
	if t.prop and t.model == model then
		if t.words ~= words then
			local ok = pcall(prop.set, t.prop, { interact = words })
			if ok then
				t.words = words
			end
		end
		return
	end
	hide(t)
	if not model then
		return
	end
	local spec = { model = "0x" .. model, x = t.x, y = t.y, z = t.z, heading = t.h, zone = t.zone, data = { grow = t.id } }
	if words then
		spec.interact = words
	end
	local ok, id = pcall(prop.place, spec)
	if not ok and words then
		-- A platform from before prompts on objects: the object alone, and XEL's prompt.
		prompts = false
		spec.interact, words = nil, false
		ok, id = pcall(prop.place, spec)
	end
	if ok and type(id) == "number" then
		t.prop, t.model, t.words = id, model, words
		by_prop[id] = t
	else
		print(`object {t.id}: not shown ({id})`)
	end
end

local function remove(t)
	hide(t)
	things[t.id] = nil
	write("DELETE FROM xel_grow WHERE id = ?", { t.id })
end

---------------------------------------------------------------------------
-- Claims and receipts
---------------------------------------------------------------------------

local function finish(t, after)
	t.claim = nil
	if after.delete then
		return remove(t)
	end
	for key, value in after.set or {} do
		t[key] = value
	end
	if after.clear then
		for _, key in after.clear do
			t[key] = nil
		end
	end
	t.pending = nil
	save(t)
	show(t)
end

local function undo(t)
	t.claim = nil
	if t.pending then
		return remove(t)
	end
	save(t)
end

local function receipts_of(metadata): { string }
	local own = type(metadata) == "table" and metadata.xel_grow
	return type(own) == "table" and type(own.ops) == "table" and own.ops or {}
end

-- Waits. Items in and out for `player` in one step with its receipt, then `after` on the thing: {delete = true},
-- {set = {...}, clear = {...}}. True, or nil and the core's reason.
local function commit(player, t, deal, after): (boolean?, string?)
	local op = `{t.id}-{os.time()}-{math.random(100000, 999999)}`
	t.claim = { op = op, by = player.citizenid, at = os.time(), after = after }
	if not save(t) then
		if t.pending then
			remove(t) -- never put down: nothing of it may stay
		else
			t.claim = nil
		end
		return nil, "database"
	end
	local ops = table.clone(receipts_of(player.metadata))
	table.insert(ops, op)
	while #ops > RECEIPTS do
		table.remove(ops, 1)
	end
	deal.meta = { xel_grow = { ops = ops } }
	local ok, why = player:exchange(deal, say("saleReason"))
	if ok then
		finish(t, after)
		return true
	elseif why ~= "timeout" then
		undo(t)
	end
	-- After a timeout nobody knows: the claim stays, and its receipt settles it.
	return nil, why
end

-- Waits. A claim left by a crash or a timeout: done if its receipt is with the character, else undone.
local function settle(t)
	local claim = t.claim
	if not claim or os.time() - (claim.at or 0) < SETTLE then
		return
	end
	local c, why = XEL.getCharacter(claim.by)
	if t.claim ~= claim or (not c and why ~= "not_found") then
		return -- the core can't say yet (still starting): asked again at the next look
	end
	if c and table.find(receipts_of(c.metadata), claim.op) then
		finish(t, claim.after)
	else
		undo(t)
	end
end

---------------------------------------------------------------------------
-- Loading, and the clock
---------------------------------------------------------------------------

XEL.thread(function()
	local made = write("CREATE TABLE IF NOT EXISTS xel_grow(id INTEGER PRIMARY KEY, kind TEXT NOT NULL, data TEXT NOT NULL)", {})
	local rows, problem = XEL.await(function(resolve)
		db.all("SELECT id, data FROM xel_grow", {}, resolve)
	end)
	if not made or not rows then
		return print(`no plants until a restart: the database can't be read ({problem})`)
	end
	local now = os.time()
	for _, row in rows do
		local ok, t = pcall(json.decode, row.data)
		local id = tonumber(row.id)
		if ok and type(t) == "table" and id and (Config.plants[t.type] or Config.stations[t.type]) then
			t.id = id
			last_id = math.max(last_id, id)
			if t.pending and not t.claim then
				write("DELETE FROM xel_grow WHERE id = ?", { id }) -- one never put down, that an older version kept
				continue
			end
			-- The time the server was off doesn't count: nothing grew, dried out or cooked meanwhile.
			local off = math.max(0, now - (tonumber(t.saved) or now))
			if t.at then
				t.at = math.min(now, t.at + off)
			end
			if t.ripeAt then
				t.ripeAt += off
			end
			if type(t.batch) == "table" then
				for _, key in { "start", "ready" } do
					if tonumber(t.batch[key]) then
						t.batch[key] += off
					end
				end
			end
			advance(t, now)
			things[id] = t
		else
			print(`object {row.id} can't be read: left out`)
		end
	end
	loaded = true
	for _, t in things do
		show(t)
	end
	for _, t in table.clone(things) do
		if t.claim then
			t.claim.at = 0 -- from before the start: no exchange is waiting for it
			settle(t)
		end
	end
end)

local function mode_now()
	local ok, mode = pcall(call, "xel_core", "interaction")
	local before = menus
	menus = ok and mode == "menus"
	if before ~= menus then
		for _, t in things do
			show(t)
		end
	end
end

local since_save = 0
set_interval(Config.tick * 1000, function()
	if not loaded then
		return
	end
	mode_now()
	local now = os.time()
	since_save += Config.tick
	local all = since_save >= 300
	if all then
		since_save = 0
	end
	XEL.thread(function()
		for _, t in table.clone(things) do
			if things[t.id] == t then
				local was = { model_of(t), t.dead, ripe(t), thirsty(t), ready(t) }
				advance(t, now)
				local kind, def = kind_of(t)
				if kind and kind.tick and kind.tick(t, def, now) then
					save(t)
				end
				local changed = was[1] ~= model_of(t) or was[2] ~= t.dead or was[3] ~= ripe(t) or was[4] ~= thirsty(t) or was[5] ~= ready(t)
				if changed or all then
					save(t)
				end
				show(t)
				settle(t)
			end
		end
	end)
end)

---------------------------------------------------------------------------
-- Who stands where
---------------------------------------------------------------------------

local function where(source: number?)
	local r = source and record(source)
	return r and r.pos and r or nil
end

-- Standing, free, and out of any car.
local function able(player): boolean
	local r = where(player.source)
	return r ~= nil and type(r.car) ~= "table" and not player.metadata.isDead and not player.metadata.cuffed
end

local function near(player, t, reach: number?): boolean
	local r = where(player.source)
	local zone = r and (r.zone or 0)
	return r ~= nil and zone == (t.zone or 0) and XEL.distance(r.pos, t) <= (reach or Config.reach) + 1
end

local function nearest(source: number, reach: number)
	local r = where(source)
	if not r then
		return nil
	end
	local best, least = nil, reach
	for _, t in things do
		if not t.pending and (t.zone or 0) == (r.zone or 0) then
			local d = XEL.distance(r.pos, t)
			if d <= least then
				best, least = t, d
			end
		end
	end
	return best
end

local function count_of(citizenid: string, kind: string): number
	local n = 0
	for _, t in things do
		if t.owner == citizenid and t.kind == kind then
			n += 1
		end
	end
	return n
end

local function law(player): boolean
	if not player.job.onDuty or player.job.grade.level < Config.police.grade then
		return false
	end
	local job = XEL.shared.jobs[player.job.name]
	return job ~= nil and table.find(Config.police.types, job.type) ~= nil
end

local function staff(player): boolean
	return player:can("command.grow") == true
end

local function owns(player, t): boolean
	return t.owner == player.citizenid
end

-- The owner, if they are playing.
local function tell_owner(t, key: string)
	local owner = XEL.getPlayerByCitizenId(t.owner)
	if owner then
		owner:notify(say(key), "warning", 8000)
	end
end

---------------------------------------------------------------------------
-- Doing something: one thing at a time, for one player at a time
---------------------------------------------------------------------------

local working = {} -- citizenid -> true

local function gesture(player, name: string)
	local g = Config.gestures[name]
	if g and player.source then
		net.emit(player.source, "xel_grow:act", g[1], g[2])
	end
end

-- Waits. A bar while they work at `t`; false when they stopped, walked away or it went.
local function work(player, t, label: string, ms: number, move: string?, halt: (() -> boolean)?): boolean
	if t and t.busy and t.busy ~= player.source then
		player:notify(say("busy"), "warning")
		return false
	end
	if t then
		t.busy = player.source
	end
	if move then
		gesture(player, move)
	end
	local done = player:progress({
		label = say(label),
		ms = ms,
		stop = function()
			return not able(player) or (halt ~= nil and halt()) or (t ~= nil and (things[t.id] ~= t or not near(player, t)))
		end,
	})
	if move and player.source then
		net.emit(player.source, "xel_grow:act", false)
	end
	if t and t.busy == player.source then
		t.busy = nil
	end
	if t and things[t.id] ~= t then
		player:notify(say("gone"), "warning")
		return false
	elseif not done and halt and halt() then
		return false -- the caller says why
	elseif not done then
		player:notify(say(t and not near(player, t) and "walkedAway" or "stopped"))
		return false
	elseif not able(player) then
		player:notify(say("unable"), "error")
		return false
	end
	return true
end

local function why_not(reason: string?)
	if reason == "too_heavy" or reason == "no_room" then
		return say("pocketsFull")
	elseif reason == "not_enough_items" then
		return say("gone")
	end
	return say("failed")
end

-- Runs fn for a player who isn't doing something else already, and lets go even when it breaks.
local function alone(player, fn, ...)
	local id = player.citizenid
	if working[id] then
		return player:notify(say("slowDown"), "warning")
	elseif not XEL.cooldown(player.source, "xel_grow", Config.pause) then
		return player:notify(say("slowDown"), "warning")
	end
	working[id] = true
	local ok, problem = pcall(fn, player, ...)
	working[id] = nil
	if not ok then
		error(problem, 0)
	end
end

---------------------------------------------------------------------------
-- Putting something down
---------------------------------------------------------------------------

local SLOPE = 0.8 -- metres the ground may be higher or lower that near in front of them

-- Where in front of them, or nil and why not.
local function spot(player, kind: string)
	local r = where(player.source)
	if not r or not able(player) then
		return nil, "unable"
	end
	local h = math.rad(tonumber(r.heading) or 0)
	local at = { x = r.pos.x - math.sin(h) * Config.ahead, y = r.pos.y + math.cos(h) * Config.ahead, z = r.pos.z - Config.down }
	local mine = count_of(player.citizenid, kind)
	local most = kind == "plant" and Config.perPlayer.plants or Config.perPlayer.stations
	if mine >= most then
		return nil, "tooMany", { count = mine }
	end
	local total, around = 0, 0
	for _, t in things do
		total += 1
		if (t.zone or 0) == (r.zone or 0) then
			local d = XEL.distance(t, at)
			if d < Config.spacing then
				return nil, "tooClose"
			elseif t.kind == "plant" and d <= Config.area.radius then
				around += 1
			end
		end
	end
	if total >= Config.most then
		return nil, "full"
	elseif kind == "plant" and around >= Config.area.most then
		return nil, "crowded"
	end
	return { x = at.x, y = at.y, z = at.z, h = tonumber(r.heading) or 0, zone = r.zone or 0 }
end

-- Waits. A plant or a station of `type` where they stand, for the items it takes.
local function put_down(player, kind: string, type_: string, take)
	if not loaded then
		return player:notify(say("failed"), "error")
	end
	local at, why, values = spot(player, kind)
	if not at then
		return player:notify(say(why, values), "error")
	end
	for _, line in take do
		if not player:hasItem(line.name, line.count) then
			return player:notify(say("needItem", { item = label_of(line.name) }), "error")
		end
	end
	if not work(player, nil, kind == "plant" and "planting" or "setting", kind == "plant" and Config.ms.plant or Config.ms.place, kind == "plant" and "plant" or "station") then
		return
	end
	-- The bar took a while: everything again, from where they are now.
	at, why, values = spot(player, kind)
	if not at then
		return player:notify(say(why, values), "error")
	end
	-- On a slope the ground there isn't as high as under their feet, and only their game knows it. Within reach of what the
	-- server sees, whatever it answers.
	local ground = player:ask("ground", 2, { x = at.x, y = at.y, z = at.z })
	if type(ground) == "number" and math.abs(ground - at.z) <= SLOPE then
		at.z = ground
	end
	if not player.source then
		return
	end
	last_id += 1
	local now = os.time()
	local t = {
		id = last_id, kind = kind, type = type_, owner = player.citizenid, x = at.x, y = at.y, z = at.z, h = at.h,
		zone = at.zone, born = now, pending = true,
	}
	if kind == "plant" then
		t.at, t.growth, t.water, t.feed, t.health, t.care, t.total = now, 0, 0, 0, 100, 0, 0
	end
	things[t.id] = t
	local ok, reason = commit(player, t, { take = take }, { set = { at = now } })
	if not ok then
		return player:notify(why_not(reason), "error")
	end
	player:notify(say(kind == "plant" and "planted" or "placed"), "success")
	if not props then
		player:notify(say("noProps"), "info")
	end
end

for type_, def in Config.plants do
	XEL.registerUsableItem(def.seed, function(player)
		local take = { { name = def.seed, count = 1 } }
		if def.pot then
			table.insert(take, { name = def.pot, count = 1 })
		end
		alone(player, put_down, "plant", type_, take)
	end)
end

for type_, def in Config.stations do
	XEL.registerUsableItem(def.item, function(player, item)
		alone(player, put_down, "station", type_, { { name = def.item, count = 1, slot = item and item.slot } })
	end)
end

---------------------------------------------------------------------------
-- Plants
---------------------------------------------------------------------------

local function care(player, t, what: string)
	local c = Config.care[what]
	if not player:hasItem(c.item) then
		return player:notify(say("needItem", { item = label_of(c.item) }), "error")
	end
	if not work(player, t, what == "water" and "watering" or "feeding", c.ms, "water") then
		return
	end
	advance(t, os.time())
	if t.dead or t.claim then
		return player:notify(say("gone"), "warning")
	end
	local ok, reason = player:removeItem(c.item, 1)
	if not ok then
		return player:notify(why_not(reason), "error")
	end
	t[what] = math.min(100, t[what] + c.amount)
	save(t)
	show(t)
	player:notify(say(what == "water" and "watered" or "fed"), "success")
end

local function harvest(player, t)
	local def = plant_def(t)
	if not ripe(t) then
		return player:notify(say("notRipe"), "warning")
	elseif not owns(player, t) and not Config.steal then
		return player:notify(say("notYours"), "error")
	end
	if not work(player, t, "harvesting", Config.ms.harvest, "harvest") then
		return
	end
	advance(t, os.time())
	if not ripe(t) or t.claim then
		return player:notify(say("gone"), "warning")
	end
	local q = quality(t)
	local count, purity = between(def.yield, q), between(def.purity, q)
	local ok, reason = commit(player, t, { give = { { name = def.gives, count = count, metadata = { purity = purity } } } }, { delete = true })
	if not ok then
		return player:notify(why_not(reason), "error")
	end
	player:notify(say("harvested", { count = count, item = label_of(def.gives) }), "success")
	if not owns(player, t) then
		tell_owner(t, "stolen")
	end
end

-- Pulled out by its owner, or by anyone once dead; removed by staff.
local function pull(player, t, by_staff: boolean?)
	if not by_staff and not owns(player, t) and not t.dead then
		return player:notify(say("notYours"), "error")
	end
	if not work(player, t, "pulling", Config.ms.pull, "harvest") then
		return
	end
	if t.claim then
		return player:notify(say("busy"), "warning")
	end
	remove(t)
	player:notify(say(by_staff and "removed" or "pulled"), "success")
end

---------------------------------------------------------------------------
-- Stations
---------------------------------------------------------------------------

local function load_station(player, t)
	local def = station_def(t)
	local stacks = {}
	for _, item in player:getItems() or {} do
		if item.name == def.takes then
			table.insert(stacks, item)
		end
	end
	if #stacks == 0 then
		return player:notify(say("nothingToLoad", { item = label_of(def.takes) }), "warning")
	end
	local stack = stacks[1]
	if #stacks > 1 then
		local rows = {}
		for i, item in stacks do
			local purity = type(item.metadata) == "table" and tonumber(item.metadata.purity) or 0
			table.insert(rows, { label = say("purityRow", { purity = purity }), right = `× {item.count}`, value = i })
		end
		local choice = player:menu({ title = say("loadPick", { item = label_of(def.takes) }), items = rows, game = true })
		stack = choice and stacks[choice]
		if not stack then
			return
		end
	end
	local form = player:input({
		title = say("load", { item = label_of(def.takes) }),
		fields = { { name = "count", label = say("howMany"), type = "number", min = 1, max = math.min(stack.count, def.most), default = math.min(stack.count, def.most), required = true } },
	})
	local count = form and XEL.int(form.count, 1, math.min(stack.count, def.most))
	if not count or things[t.id] ~= t or t.batch or t.claim or not near(player, t) then
		return
	end
	if not work(player, t, "loading", Config.ms.load, "station") then
		return
	end
	if t.batch or t.claim then
		return player:notify(say("busy"), "warning")
	end
	local purity = type(stack.metadata) == "table" and XEL.int(stack.metadata.purity, 0, 100) or 0
	local batch = { count = count, purity = purity, ready = os.time() + math.floor(def.minutes * 60) }
	-- That very stack: another one of the same name may be in its slot by now.
	local ok, reason = commit(player, t, { take = { { name = def.takes, count = count, slot = stack.slot, inBag = stack.inBag, metadata = stack.metadata or {} } } }, { set = { batch = batch } })
	if not ok then
		return player:notify(why_not(reason), "error")
	end
	player:notify(say("loaded", { minutes = math.ceil(def.minutes) }), "success")
end

local function collect(player, t)
	local def = station_def(t)
	if not ready(t) then
		return
	elseif not owns(player, t) and not Config.steal then
		return player:notify(say("notYours"), "error")
	end
	if not work(player, t, "collecting", Config.ms.collect, "station") then
		return
	end
	if not ready(t) or t.claim then
		return player:notify(say("gone"), "warning")
	end
	local count = t.batch.count * def.per
	local ok, reason = commit(player, t, { give = { { name = def.gives, count = count, metadata = { purity = t.batch.purity } } } }, { clear = { "batch" } })
	if not ok then
		return player:notify(why_not(reason), "error")
	end
	player:notify(say("collected", { count = count, item = label_of(def.gives) }), "success")
	if not owns(player, t) then
		tell_owner(t, "stolenStation")
	end
end

Grow.kinds.dry = {
	ready = function(t)
		return t.batch ~= nil and os.time() >= t.batch.ready
	end,
	words = function(t)
		return say(t.batch and os.time() >= t.batch.ready and "promptReady" or "promptStation")
	end,
	status = function(t, def)
		if not t.batch then
			return say("stationEmpty", { item = label_of(def.takes), count = def.most, minutes = math.ceil(def.minutes) })
		elseif os.time() >= t.batch.ready then
			return say("stationReadyStatus", { count = t.batch.count * def.per, item = label_of(def.gives) })
		end
		return say("stationStatus", { count = t.batch.count, item = label_of(def.takes), minutes = math.ceil((t.batch.ready - os.time()) / 60) })
	end,
	rows = function(player, t, def, add)
		if ready(t) and (owns(player, t) or Config.steal) then
			add("collect", say("collect", { count = t.batch.count * def.per, item = label_of(def.gives) }))
		end
		if owns(player, t) and not t.batch then
			add("load", say("load", { item = label_of(def.takes) }))
		end
	end,
	actions = { collect = collect, load = load_station },
	contents = function(t, def)
		if not t.batch then
			return nil
		end
		local done = os.time() >= t.batch.ready
		return { name = done and def.gives or def.takes, count = t.batch.count * (done and def.per or 1), metadata = { purity = t.batch.purity } }
	end,
}

local function pack(player, t)
	local def = station_def(t)
	if not owns(player, t) then
		return player:notify(say("notYours"), "error")
	elseif t.batch then
		return player:notify(say("notEmpty"), "warning")
	end
	if not work(player, t, "packing", Config.ms.place, "station") then
		return
	end
	if t.batch or t.claim then
		return player:notify(say("notEmpty"), "warning")
	end
	local ok, reason = commit(player, t, { give = { { name = def.item, count = 1 } } }, { delete = true })
	player:notify(ok and say("packed") or why_not(reason), ok and "success" or "error")
end

---------------------------------------------------------------------------
-- The police
---------------------------------------------------------------------------

-- What is in it, as evidence: {name, count, metadata} or nil.
local function contents(t)
	local def = plant_def(t)
	if def and ripe(t) then
		local q = quality(t)
		return { name = def.gives, count = between(def.yield, q), metadata = { purity = between(def.purity, q) } }
	end
	local kind, station = kind_of(t)
	return kind and kind.contents(t, station) or nil
end

local function seize(player, t)
	if not law(player) then
		return
	end
	if not work(player, t, "seizing", Config.police.ms, "harvest") then
		return
	end
	if t.claim or not law(player) then
		return player:notify(say("busy"), "warning")
	end
	advance(t, os.time())
	local got = Config.police.keep and contents(t) or nil
	local ok, reason = commit(player, t, { give = got and { got } or nil }, { delete = true })
	if not ok then
		return player:notify(why_not(reason), "error")
	end
	player:notify(got and say("seizedGot", { count = got.count, item = label_of(got.name) }) or say("seized"), "success")
	tell_owner(t, "seizedYours")
end

XEL.registerAction("seize", {
	label = function() return say("seizeAction") end,
	types = Config.police.types,
	grade = Config.police.grade,
	target = "self",
	reach = 3,
	icon = "leaf",
}, function(player)
	local t = nearest(player.source, Config.reach + 1)
	if not t then
		return player:notify(say("nothingNear"), "warning")
	end
	alone(player, seize, t)
end)

---------------------------------------------------------------------------
-- The menu of an object
---------------------------------------------------------------------------

local function status_of(t): string
	local def = plant_def(t)
	if def then
		if t.dead then
			return say("deadStatus")
		end
		local line = say("status", {
			growth = math.floor(t.growth * 100), water = math.floor(t.water), feed = math.floor(t.feed), health = math.floor(t.health),
		})
		if ripe(t) then
			line ..= " " .. say("ripe", { count = between(def.yield, quality(t)) })
		end
		return line
	end
	local kind, station = kind_of(t)
	return kind.status(t, station)
end

-- The lines this player may choose on it, in order.
local function rows_of(player, t)
	local rows = {}
	local function add(value, label, description, disabled, short)
		table.insert(rows, { value = value, label = label, description = description, disabled = disabled or nil, short = short })
	end
	local function need(item)
		return not player:hasItem(item) and say("needItem", { item = label_of(item) }) or nil
	end
	if t.kind == "plant" then
		if ripe(t) and (owns(player, t) or Config.steal) then
			add("harvest", say("harvest"))
		end
		if not t.dead and not ripe(t) then
			local w, f = need(Config.care.water.item), need(Config.care.feed.item)
			add("water", say("water"), w, w ~= nil, `{say("water")} ({math.floor(t.water)}%)`)
			add("feed", say("feed"), f, f ~= nil, `{say("feed")} ({math.floor(t.feed)}%)`)
		end
		if owns(player, t) or t.dead then
			add("pull", say("pull"))
		end
	else
		local kind, def = kind_of(t)
		kind.rows(player, t, def, add)
		if owns(player, t) and not t.batch then
			add("pack", say("pack"))
		end
	end
	if law(player) then
		add("seize", say("seize"))
	end
	if staff(player) then
		add("remove", say("remove"))
	end
	return rows
end

local ACTIONS = {
	harvest = harvest,
	water = function(player, t) care(player, t, "water") end,
	feed = function(player, t) care(player, t, "feed") end,
	pull = pull,
	pack = pack,
	seize = seize,
	remove = function(player, t) pull(player, t, true) end,
}

local function title_of(t): string
	local def = station_def(t)
	return say(def and (def.label or "rack") or "plant")
end

-- Whether it is a choice alone. The game's list has no room for how the thing is doing: where that is what they came to
-- read (nothing to do for the plant, a batch under way, a step whose sign must be told), the page has it.
local function choice_only(t, rows): boolean
	if t.kind ~= "plant" then
		local kind = kind_of(t)
		return not t.batch or (kind.ready ~= nil and kind.ready(t))
	end
	for _, row in rows do
		if not row.disabled and (row.value == "harvest" or row.value == "water" or row.value == "feed") then
			return true
		end
	end
	return false
end

local function open(player, t)
	if not able(player) then
		return player:notify(say("unable"), "error")
	end
	advance(t, os.time())
	local rows = rows_of(player, t)
	local subtitle = status_of(t) .. "\n" .. say(owns(player, t) and "owner" or "notOwner")
	local choice = player:menu({ title = title_of(t), subtitle = subtitle, items = rows, game = choice_only(t, rows) or nil })
	if not choice or things[t.id] ~= t then
		return
	elseif not near(player, t) then
		return player:notify(say("walkedAway"), "warning")
	end
	-- The menu may have been open a while: what they may do is asked again.
	for _, row in rows_of(player, t) do
		if row.value == choice and not row.disabled then
			local kind = kind_of(t)
			return alone(player, ACTIONS[choice] or kind.actions[choice], t)
		end
	end
end

-- The game's own prompt on the object was pressed. The platform checked 4 m from where it put it; here, our reach.
on("prop_interact", function(source, id, data)
	local t = by_prop[id]
	if not t or type(data) ~= "table" or data.grow ~= t.id then
		return
	end
	XEL.thread(function()
		local p = XEL.getPlayer(source)
		if p and near(p, t) and not working[p.citizenid] then
			open(p, t)
		end
	end)
end)

-- The same through the actions menu (F5), for everyone: with interaction = "menus", or a game without prompts on objects.
XEL.registerAction("use", {
	label = function() return say("useAction") end,
	everyone = true,
	target = "self",
	reach = 3,
	icon = "leaf",
	order = 150,
}, function(player)
	local t = nearest(player.source, Config.reach + 0.5)
	if not t then
		return player:notify(say("nothingHere"), "warning")
	elseif not working[player.citizenid] then
		open(player, t)
	end
end)

-- XEL's prompt: their game says the key was pressed. Whatever is nearest them now, as the server sees it.
local offered = {} -- source -> words
net.on("xel_grow:use", function(source)
	XEL.thread(function()
		local p = XEL.getPlayer(source)
		local t = p and offered[source] and nearest(source, Config.reach + 0.5)
		if t and not working[p.citizenid] then
			open(p, t)
		end
	end)
end)

set_interval(400, function()
	if not loaded then
		return
	end
	for _, p in XEL.getPlayers() do
		local source = p.source
		local t = source and nearest(source, Config.reach)
		-- With the game's own prompt on it, XEL's would be a second one.
		local words = t and not (native_on(t) and t.words) and words_of(t) or false
		if (offered[source] or false) ~= words then
			offered[source] = words or nil
			net.emit(source, "xel_grow:offer", words)
		end
	end
end)

on("player_left", function(p)
	offered[type(p) == "table" and p.id or p] = nil
end)

-- The last state of each, as the platform asks: sent now, written after the stop.
on("resource_stopping", function()
	if not loaded then
		return
	end
	local now, batch = os.time(), {}
	-- The platform keeps 64 changes waiting at most: many things go together, each lot as one.
	local function send()
		if #batch > 0 then
			db.transaction(batch, function(ok, problem)
				if not ok then
					print(`database: {problem}`)
				end
			end)
			batch = {}
		end
	end
	for _, t in things do
		if t.pending then
			continue
		end
		advance(t, now)
		t.saved = now
		local row = {}
		for _, key in SAVED do
			row[key] = t[key]
		end
		table.insert(batch, {
			query = "INSERT INTO xel_grow(id, kind, data) VALUES(?, ?, ?) ON CONFLICT(id) DO UPDATE SET kind = excluded.kind, data = excluded.data",
			values = { t.id, t.kind, json.encode(row) },
		})
		if #batch >= 50 then
			send()
		end
	end
	send()
end)

---------------------------------------------------------------------------
-- The sellers and the buyer
---------------------------------------------------------------------------

-- A config from before Config.sellers has the first two under these names. They count before the table's own: whoever
-- took the table over from a newer config keeps the prices they had set.
local sellers = table.clone(type(Config.sellers) == "table" and Config.sellers or {})
for name, old in { grow_supplier = { stock = Config.supplier, label = "supplier", icon = "blip_store_flower" },
	lab_supplier = { stock = Config.chemist, label = "chemist", blip = false } } do
	if type(old.stock) == "table" then
		if sellers[name] then
			print(`config: {if name == "grow_supplier" then "Config.supplier" else "Config.chemist"} counts for {name}, not its line in Config.sellers`)
		end
		sellers[name] = { label = old.label, icon = old.icon, blip = old.blip, account = old.stock.account, items = old.stock.items }
	end
end

local ACCOUNTS = { cash = true, bank = true, dirty = true }
local LISTED = 12 -- items named to staff in /place

-- The lines of a seller that make sense: {name, price}. What is wrong with the others is said once, at the start.
local function lines_of(type_: string, seller)
	local list = {}
	for i, line in type(seller.items) == "table" and seller.items or {} do
		local price = type(line) == "table" and type(line.name) == "string" and XEL.int(line.price, 0)
		if price then
			table.insert(list, { name = line.name, price = price })
		else
			print(`config: {type_}: item {i} needs a name and a price, a whole number: left out`)
		end
	end
	return list
end

-- What a seller has now: an item no running resource has isn't for sale.
local function for_sale(lines)
	local list = {}
	for _, line in lines do
		if XEL.shared.items[line.name] then
			table.insert(list, line)
		end
	end
	return list
end

-- A list of things to buy at a place: stock is {account, lines}.
local function shop(player, place, stock)
	local lines, rows = for_sale(stock.lines), {}
	for i, line in lines do
		table.insert(rows, { label = label_of(line.name), right = XEL.money(line.price), value = i })
	end
	if #rows == 0 then
		return player:notify(say("notForSale"), "warning")
	end
	local choice = player:menu({ title = place.label, items = rows, game = true })
	local line = choice and lines[choice]
	if not line then
		return
	end
	local form = player:input({
		title = label_of(line.name),
		fields = { { name = "count", label = say("howMany"), type = "number", min = 1, max = 20, default = 1, required = true } },
	})
	local count = form and XEL.int(form.count, 1, 20)
	if not count then
		return
	elseif not player:isStillAt(place, 5) then
		return player:notify(say("walkedAway"), "warning")
	elseif not XEL.cooldown(player.source, "xel_grow_buy", 1) then
		return player:notify(say("slowDown"), "warning")
	end
	local total, reason = player:buy({ { name = line.name, count = count, price = line.price } }, stock.account, place.label)
	if total then
		player:notify(say("bought", { price = XEL.money(total) }), "success")
	else
		local poor = reason == "not_enough_money" and Config.text.en.noMoney
		player:notify(say("cantBuy", { reason = if poor then say("noMoney") else why_not(reason) }), "error")
	end
end

local shelves = {} -- a shelf of xel_shops -> the lines sellers put on it

local types = {}
for type_, seller in sellers do
	if type(type_) == "string" and type(seller) == "table" then
		table.insert(types, type_)
	else
		print(`config: sellers: {tostring(type_)} isn't a seller: left out`)
	end
end
table.sort(types)
for _, type_ in types do
	local seller = sellers[type_]
	local account = seller.account or "cash"
	if not ACCOUNTS[account] then
		print(`config: {type_}: no account is called "{tostring(account)}": it takes cash`)
		account = "cash"
	end
	local stock = { account = account, lines = lines_of(type_, seller) }
	if type(seller.stores) == "string" then
		local shelf = shelves[seller.stores] or {}
		shelves[seller.stores] = shelf
		for _, line in stock.lines do
			table.insert(shelf, { name = line.name, price = line.price, group = type_, sort = seller.sort or seller.label or type_ })
		end
	end
	-- What it sells, for staff. Ours by their text: the core may not have them yet.
	local function about(): string
		local names = {}
		for i = 1, math.min(#stock.lines, LISTED) do
			local name = stock.lines[i].name
			table.insert(names, if Config.items[name] then item_text(name)[1] else label_of(name))
		end
		return table.concat(names, ", ") .. (if #stock.lines > LISTED then "..." else "")
	end
	XEL.registerPlaceType(type_, {
		label = function() return say(seller.label or type_) end,
		prompt = function() return say(seller.prompt or "supplierPrompt") end,
		blip = seller.blip ~= false,
		icon = seller.icon,
		ped = seller.ped,
		radius = 2,
		group = "grow",
		retired = seller.retired == true,
		description = about,
	}, function(player, place)
		shop(player, place, stock)
	end)
end

-- What stands on a shelf of xel_shops too (its Config.brought): asked each time somebody opens that shop.
provide("shopLines", function(shelf)
	local list = {}
	for _, line in type(shelf) == "string" and shelves[shelf] or {} do
		table.insert(list, { name = line.name, price = line.price, group = line.group, groupLabel = say(line.sort) })
	end
	return list
end)

local sold = {} -- item -> {count, at}

local function lately(name: string): number
	local s = sold[name]
	return s and math.max(0, s.count - (os.time() - s.at) / 60 * Config.market.back) or 0
end

local function add_sold(name: string, count: number)
	sold[name] = { count = math.max(0, lately(name) + count), at = os.time() }
end

-- What `count` of one stack bring now: each a little less than the one before. `more`: how many of the same thing are
-- sold just before it, in the same sale.
local function worth(name: string, purity: number, count: number, metadata, more: number?): number
	local base = Config.buyer.prices[name] * (Grow.value and Grow.value(name, metadata) or 1)
	local share = (Config.buyer.floor + (100 - Config.buyer.floor) * math.clamp(purity, 0, 100) / 100) / 100
	local before, sum = lately(name) + (more or 0), 0
	for i = 0, count - 1 do
		sum += base * share * math.max(Config.market.lowest, 100 - Config.market.drop * (before + i)) / 100
	end
	return math.floor(sum + 0.001)
end

local function effects_words(metadata): string
	local words = type(metadata) == "table" and metadata.effects
	return type(words) == "string" and words ~= "" and " · " .. words or ""
end

-- Their stacks the buyer takes, those in the bag too: {{slot, inBag, name, count, purity, worth}}, each as if sold alone, and what all of them bring
-- together: the price falls from one stack to the next as it does within one.
local function sellable(player)
	local list, sum, counted = {}, 0, {}
	for _, item in player:getItems() or {} do
		if Config.buyer.prices[item.name] then
			local purity = type(item.metadata) == "table" and XEL.int(item.metadata.purity, 0, 100) or 0
			local value = worth(item.name, purity, item.count, item.metadata)
			table.insert(list, { slot = item.slot, inBag = item.inBag, name = item.name, count = item.count, purity = purity, worth = value, metadata = item.metadata })
			sum += worth(item.name, purity, item.count, item.metadata, counted[item.name])
			counted[item.name] = (counted[item.name] or 0) + item.count
		end
	end
	return list, sum
end

XEL.registerPlaceType("grow_buyer", {
	label = function() return say("buyer") end,
	prompt = function() return say("buyerPrompt") end,
	blip = false,
	radius = 2,
	group = "grow",
	description = "Buys what plants and stations give",
}, function(player, place)
	local list, sum = sellable(player)
	if sum <= 0 then
		return player:notify(say("nothing"), "warning")
	end
	local rows = { { label = say("sellAll"), right = XEL.money(sum), value = 0, worth = sum } }
	for i, line in list do
		table.insert(rows, {
			label = `{line.count} × {label_of(line.name)}`,
			description = say("purityRow", { purity = line.purity }) .. effects_words(line.metadata) .. " · "
				.. say("each", { price = XEL.money(worth(line.name, line.purity, 1, line.metadata)) }),
			right = XEL.money(line.worth),
			item = line.name,
			value = i,
			worth = line.worth,
			short = `{line.count} × {label_of(line.name)}, {say("purityRow", { purity = line.purity })} ({XEL.money(line.worth)})`,
		})
	end
	local choice, row = player:menu({ title = place.label, items = rows, game = true })
	if choice == nil or not player:isNear(place, 5) or not able(player) then
		return
	end
	-- Counted again, at today's price: the menu may have been open a while.
	local wanted = choice ~= 0 and list[choice] or nil
	list, sum = sellable(player)
	if wanted then
		local again = nil
		for _, line in list do
			if line.slot == wanted.slot and line.inBag == wanted.inBag and line.name == wanted.name then
				again = line
			end
		end
		list, sum = again and { again } or {}, again and again.worth or 0
	end
	if sum <= 0 then
		return player:notify(say("gone"), "warning")
	elseif sum < (row and tonumber(row.worth) or 0) then
		return player:notify(say("lower"), "warning")
	elseif not XEL.cooldown(player.source, "xel_grow_sell", 1) then
		return player:notify(say("slowDown"), "warning")
	end
	local take = {}
	for _, line in list do
		table.insert(take, { name = line.name, count = line.count, slot = line.slot, inBag = line.inBag, metadata = line.metadata or {} })
		add_sold(line.name, line.count)
	end
	local ok, reason = player:exchange({ take = take, money = sum, account = Config.account }, say("saleReason"))
	if ok then
		player:notify(say("sold", { price = XEL.money(sum) }), "success")
	else
		for _, line in list do
			add_sold(line.name, -line.count)
		end
		player:notify(why_not(reason), "error")
	end
end)

---------------------------------------------------------------------------
-- /grow, and for other scripts
---------------------------------------------------------------------------

XEL.registerCommand("grow", { help = "Your plants and drying tables", playersOnly = true }, function(ctx)
	local player = ctx.player
	local r = where(player.source)
	local rows = {}
	for _, t in things do
		if t.owner == player.citizenid and not t.pending then
			advance(t, os.time())
			local d = r and math.floor(XEL.distance(r.pos, t)) or 0
			table.insert(rows, {
				label = title_of(t),
				description = status_of(t),
				right = say("away", { distance = d }),
				value = t.id,
				distance = d,
			})
		end
	end
	if #rows == 0 then
		return player:notify(say("none"), "info")
	end
	table.sort(rows, function(a, b) return a.distance < b.distance end)
	player:menu({ title = say("mine"), items = rows })
end)

-- Every plant and station as it is now. For other scripts, and for the tests.
provide("things", function()
	local list = {}
	for _, t in things do
		advance(t, os.time())
		table.insert(list, {
			id = t.id, kind = t.kind, type = t.type, owner = t.owner, x = t.x, y = t.y, z = t.z, zone = t.zone,
			growth = t.growth, water = t.water, feed = t.feed, health = t.health, dead = t.dead, ripe = ripe(t),
			batch = t.batch and table.clone(t.batch), ready = ready(t), model = model_of(t), words = words_of(t),
			prop = t.prop, prompt = t.words or false, pending = t.pending, claim = t.claim ~= nil,
		})
	end
	table.sort(list, function(a, b) return a.id < b.id end)
	return list
end)

-- For lab.luau, which comes after this file.
Grow.say, Grow.label_of, Grow.item_text, Grow.texts, Grow.title_of = say, label_of, item_text, texts, title_of
Grow.near, Grow.tell_owner, Grow.gesture = near, tell_owner, gesture
Grow.commit, Grow.work, Grow.owns, Grow.why_not, Grow.save, Grow.show = commit, work, owns, why_not, save, show
Grow.able, Grow.alone, Grow.law, Grow.sellable, Grow.worth, Grow.add_sold = able, alone, law, sellable, worth, add_sold
