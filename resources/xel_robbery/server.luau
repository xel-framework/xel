-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Robberies. The game's own, in its shops (the platform's robbery event): the police told, the money taken there paid in
-- dirty money. And XEL's own hold-ups (`holdups`): a clerk held at gunpoint, then registers, cases, safes and vaults
-- worked one by one, dirty money and things for it. Everything is decided here. A player's game only says that they
-- aim at a clerk (the core checks where they stand and that their hand isn't empty), that they threatened the game's
-- own clerk here, that the game gave them cash there, that they pressed the prompt, or picked an action:
-- each is checked again against where the server sees them, what is in their hand and pockets, and the robbery's state.

local record = player -- the platform's player(id): elsewhere `player` is a character

local function texts()
	return Config.text[XEL.language(Config.locale)] or Config.text.en
end

local function say(key: string, values): string
	local t = texts()[key] or Config.text.en[key] or key
	return (t:gsub("{(%w+)}", function(k)
		local v = values and values[k]
		return v ~= nil and tostring(v) or "{" .. k .. "}"
	end))
end

-- A word of one of the lists of the texts: what.case, kinds.bank.
local function word(list: string, key: string): string
	local own = texts()[list]
	return own and own[key] or Config.text.en[list][key] or key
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
	})
end

---------------------------------------------------------------------------
-- Cooldowns of places, kept in our own database
---------------------------------------------------------------------------

local HOUR = 3600
local cooldowns = {} -- place id -> os.time() until which it can't be robbed
local paid = {} -- citizen id -> {since, amount}: `native.perHour`
local loaded = false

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

XEL.thread(function()
	if not write("CREATE TABLE IF NOT EXISTS xel_robbery(place INTEGER PRIMARY KEY, until_at BIGINT NOT NULL)", {}) then
		return print("no robberies until a restart: the database can't be written")
	end
	write("DELETE FROM xel_robbery WHERE until_at < ?", { os.time() })
	local rows, problem = XEL.await(function(resolve)
		db.all("SELECT place, until_at FROM xel_robbery", {}, resolve)
	end)
	if not rows then
		return print(`no robberies until a restart: the database can't be read ({problem})`)
	end
	for _, row in rows do
		cooldowns[tonumber(row.place)] = tonumber(row.until_at)
	end
	-- What each character was paid for the game's own robberies, and since when: leaving doesn't start it again.
	write("CREATE TABLE IF NOT EXISTS xel_robbery_paid(citizen TEXT PRIMARY KEY, since_at BIGINT NOT NULL, amount BIGINT NOT NULL)", {})
	write("DELETE FROM xel_robbery_paid WHERE since_at < ?", { os.time() - HOUR })
	for _, row in XEL.await(function(resolve)
		db.all("SELECT citizen, since_at, amount FROM xel_robbery_paid", {}, resolve)
	end) or {} do
		paid[row.citizen] = { since = tonumber(row.since_at), amount = tonumber(row.amount) }
	end
	loaded = true
end)

-- How much more the game's robberies may pay this character in this hour.
local function left_for(citizen: string): number
	local most = tonumber(Config.native.perHour or 4000) or 0
	if most <= 0 then
		return math.huge
	end
	local had = paid[citizen]
	if not had or os.time() - had.since >= HOUR then
		return most
	end
	return math.max(0, most - had.amount)
end

local function count_paid(citizen: string, amount: number)
	if (tonumber(Config.native.perHour or 4000) or 0) <= 0 then
		return
	end
	local had = paid[citizen]
	if not had or os.time() - had.since >= HOUR then
		had = { since = os.time(), amount = 0 }
		paid[citizen] = had
	end
	had.amount = math.max(0, had.amount + amount)
	XEL.thread(write, "INSERT INTO xel_robbery_paid(citizen, since_at, amount) VALUES(?, ?, ?) ON CONFLICT(citizen) DO UPDATE SET since_at = excluded.since_at, amount = excluded.amount",
		{ citizen, had.since, had.amount })
end

local function cool(id: number, seconds: number)
	local till = os.time() + math.max(0, math.floor(seconds))
	cooldowns[id] = till
	XEL.thread(write, "INSERT INTO xel_robbery(place, until_at) VALUES(?, ?) ON CONFLICT(place) DO UPDATE SET until_at = excluded.until_at", { id, till })
end

---------------------------------------------------------------------------
-- What can be robbed: "robbery" places, shops of xel_shops, and their spots
---------------------------------------------------------------------------

local targets = {} -- place id -> {place, kind, spots = {{id, x, y, z, what}}}
-- The game's own shops robbed far from any place of ours (`native.anywhere`): numbers below 0, by where they are, so
-- that their cooldowns are kept like a place's. Only in memory: after a restart the cooldown finds the shop again.
local sites = {} -- id -> {place, kind, spots = {}}
local listed = "" -- what players' games were last sent, as one text
local spot_of = {} -- spot id -> the place id it belongs to

-- Where the clerk stands: beside the point if an admin put them there.
local function clerk_of(place)
	local at = type(place.data) == "table" and place.data.pedAt
	if type(at) == "table" and type(at.x) == "number" and type(at.y) == "number" and type(at.z) == "number" then
		return { x = at.x, y = at.y, z = at.z }
	end
	return nil
end

local function for_clients()
	local list = {}
	for id, t in targets do
		local p = t.place
		if id < 0 then
			continue -- a game's shop: nothing of ours to show there
		end
		table.insert(list, {
			id = id,
			x = p.x, y = p.y, z = p.z,
			at = clerk_of(p),
			person = tostring(p.data.ped) ~= "none", -- someone to aim at stands there
			label = p.label,
		})
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

-- Waits: the places as they are now. Admins change them in game.
local function refresh()
	local robberies = XEL.getPlaces("robbery") or {}
	local shops = next(Config.shops) and XEL.getPlaces("shop") or {}
	local spots = XEL.getPlaces("robbery_spot") or {}
	local list, by_name = {}, { robbery = {}, shop = {} }
	for _, p in robberies do
		local kind = tostring(p.data.kind or "store")
		if Config.kinds[kind] then
			list[p.id] = { place = p, kind = kind, spots = {} }
			by_name.robbery[p.name] = p.id
		end
	end
	for _, p in shops do
		local kind = Config.shops[tostring(p.data.stock or "general")]
		if kind and Config.kinds[kind] then
			list[p.id] = { place = p, kind = kind, spots = {} }
			by_name.shop[p.name] = p.id
		end
	end
	local owners = {}
	for _, s in spots do
		local owner = (s.data.robbery ~= nil and by_name.robbery[tostring(s.data.robbery)])
			or (s.data.shop ~= nil and by_name.shop[tostring(s.data.shop)])
		local t = owner and list[owner]
		local what = tostring(s.data.what or "")
		if t and Config.kinds[t.kind].steps[what] then
			table.insert(t.spots, { id = s.id, x = s.x, y = s.y, z = s.z, what = what })
			owners[s.id] = owner
		end
	end
	for id, t in sites do
		list[id] = t
	end
	-- Without spots of its own, the counter is the register. Not a game's shop: there the game's own are.
	for id, t in list do
		table.sort(t.spots, function(a, b)
			return a.id < b.id
		end)
		if id > 0 and #t.spots == 0 and Config.kinds[t.kind].steps.register then
			t.spots = { { id = id, x = t.place.x, y = t.place.y, z = t.place.z, what = "register" } }
			owners[id] = id
		end
	end
	targets, spot_of = list, owners
	local shown = for_clients()
	local key = ""
	for _, t in shown do
		key ..= `{t.id},{t.x},{t.y},{t.z},{t.person},{t.at and t.at.x},{t.label};`
	end
	if key ~= listed then
		listed = key
		for _, p in XEL.getPlayers() do
			net.emit(p.source, "xel_robbery:places", shown)
		end
	end
end

---------------------------------------------------------------------------
-- Who is who
---------------------------------------------------------------------------

local function is_police(p): boolean
	return p.job ~= nil and p.job.onDuty == true and table.find(Config.police, p.job.type) ~= nil
end

local function police_count(): number
	local n = 0
	for _, p in XEL.getPlayers() do
		if is_police(p) then
			n += 1
		end
	end
	return n
end

-- Free to act, on foot, here.
local function able(p): boolean
	local who = p.source and record(p.source)
	return who ~= nil and who.zone == 0 and who.pos ~= nil and type(who.car) ~= "table"
		and not p.metadata.isDead and not p.metadata.cuffed
end

-- Whether they have what a robbery takes (`bag`): any item that `holds` things, on their back.
local function has_bag(p): boolean
	if Config.bag == false then
		return true
	end
	for name in p.items or {} do
		local def = XEL.shared.items[name]
		if def and def.holds and p:hasItem(name) then
			return true
		end
	end
	return false
end

local BARE = tonumber("5595784f", 16) -- what the platform says of an empty hand

-- A gun of theirs in their hand, as their game says it: the item in the pockets and its weapon in the hand. Else the
-- text that says why: nothing in hand, something that is no gun, or a gun that isn't one of theirs.
local function armed(p): (boolean, string?)
	local who = p.source and record(p.source)
	local hand = who and type(who.weapon) == "string" and tonumber(who.weapon, 16)
	if not hand or hand == 0 or hand == BARE then
		return false, "notArmed"
	end
	local gun = false
	local function this(item: string, hash: string?): boolean
		if hash and tonumber(hash, 16) == hand then
			gun = true
			return p:hasItem(item) == true
		end
		return false
	end
	for item, hash in Config.weapons do
		if this(item, hash) then
			return true
		end
	end
	if Config.guns ~= false then
		for name, item in XEL.shared.items do
			if this(name, item.gun) then
				return true
			end
		end
	end
	return false, gun and "notOwnGun" or "wrongWeapon"
end

-- What does it, in words: "a gun", or "ES9 pistol or Laird 350 sniper rifle".
local function guns(): string
	if Config.guns ~= false then
		return say("anyGun")
	end
	local names = {}
	for item in Config.weapons do
		table.insert(names, label_of(item))
	end
	table.sort(names)
	if #names <= 1 then
		return names[1] or "-"
	end
	return table.concat(names, ", ", 1, #names - 1) .. " " .. say("orWord") .. " " .. names[#names]
end

-- Says it, but not again and again to someone who keeps aiming.
local function refuse(p, key: string, values, quiet: boolean?)
	if not quiet or XEL.cooldown(p.source, "robbery_said_" .. key, 5) then
		p:notify(say(key, values), "error")
	end
end

---------------------------------------------------------------------------
-- Robberies
---------------------------------------------------------------------------

local active = {} -- place id -> robbery
-- Robbers of the game's own shops we said no to, by "source:place": when their site was last heard. The game's robbery
-- goes on without us, so it stays refused while it lasts (the site is heard again within REFUSED seconds), and nothing
-- taken there is paid, even if the reason goes away meanwhile (police come on duty).
local refused = {}
local bagless = {} -- the same mark -> it was for want of a bag
local REFUSED = 30
local recent = {} -- place id -> a robbery over less than `native.grace` seconds ago: the game's money may come late
local alerts = {} -- {id, x, y, z, label, till}

local function in_zone(p, r): boolean
	return p:isNear(r.place, r.def.zone)
end

-- Why a spot can't be worked yet: "first" and the kind of spot to do before, or "wait" and the seconds left.
local function blocked(r, step): (string?, any)
	if not step.after then
		return nil
	end
	for _, s in r.spots do
		if s.what == step.after then
			if not r.done[s.id] then
				return "first", s.what
			end
			local at = r.opens[s.id]
			if at and now() < at then
				return "wait", math.ceil(at - now())
			end
		end
	end
	return nil
end

local function left_count(r): number
	local n = 0
	for _, s in r.spots do
		if not r.done[s.id] then
			n += 1
		end
	end
	return n
end

-- What the crew's games show: the spots and what can be done at each.
local function state_of(r)
	local spots = {}
	for _, s in r.spots do
		local step = r.def.steps[s.what]
		local state = "ready"
		if r.done[s.id] then
			state = "done"
		elseif r.busy[s.id] or blocked(r, step) then
			state = "wait"
		end
		table.insert(spots, { id = s.id, x = s.x, y = s.y, z = s.z, what = s.what, label = word("what", s.what), state = state })
	end
	local left = left_count(r)
	return {
		id = r.id,
		label = r.place.label,
		zone = { x = r.place.x, y = r.place.y, z = r.place.z, radius = r.def.zone },
		spots = spots,
		text = if #r.spots == 0 then say("nativeTask") else say("taskText", { left = left }),
		left = left,
		count = #r.spots,
	}
end

local function tell_crew(r)
	local state = state_of(r)
	for source in r.crew do
		net.emit(source, "xel_robbery:state", state)
	end
	r.told = now()
end

local function send_alerts(only: number?)
	local list = {}
	for _, a in alerts do
		local seconds = math.ceil(a.till - now())
		if seconds > 0 then
			table.insert(list, { x = a.x, y = a.y, z = a.z, label = a.label, seconds = seconds })
		end
	end
	for _, p in XEL.getPlayers() do
		if (not only or p.source == only) and is_police(p) then
			net.emit(p.source, "xel_robbery:alerts", list)
		end
	end
end

-- The alarm through xel_jobs' dispatch: a flashing zone on the police's map, and a question each officer answers with
-- a key (yes: their GPS route there). False where it isn't running, or `dispatch` is off: then our own mark, as before.
local function dispatched(r, text: string): boolean
	if not Config.dispatch then
		return false
	end
	local ok, id = pcall(call, "xel_jobs", "alert", {
		x = r.place.x, y = r.place.y, z = r.place.z,
		place = r.place.label,
		text = text,
		label = say("alarmMap"),
		icon = "blip_cash_robbery",
		colour = "red",
		jobs = Config.police,
		seconds = Config.alertSeconds,
		radius = Config.alertRadius,
	})
	if ok and type(id) == "number" then
		r.alert = id
		return true
	end
	return false
end

local function alarm(r)
	if r.over or r.alarmed then
		return
	end
	r.alarmed = true
	local text = say("alarm", { place = r.place.label })
	if not dispatched(r, text) then
		table.insert(alerts, { id = r.id, x = r.place.x, y = r.place.y, z = r.place.z, label = say("alarmMap"), till = now() + Config.alertSeconds })
		for _, p in XEL.getPlayers() do
			if is_police(p) then
				p:notify(text, "warning", 12000)
				net.emit(p.source, "chat:add", { kind = "system", text = text })
			end
		end
		send_alerts()
	end
	for source in r.crew do
		local p = XEL.getPlayer(source)
		if p then
			p:notify(say("robbers"), "warning")
		end
	end
end

local function finish(r)
	if r.over then
		return
	end
	r.over = true
	r.ended = now()
	active[r.id] = nil
	recent[r.id] = r
	-- The robbers are gone: it isn't left on the police's map for the rest of its five minutes.
	if r.alert then
		pcall(call, "xel_jobs", "alertEnd", r.alert, Config.alertAfter)
	end
	for _, a in alerts do
		if a.id == r.id then
			a.till = math.min(a.till, now() + Config.alertAfter)
			send_alerts()
		end
	end
	if r.id > 0 then
		XEL.thread(XEL.placePose, r.id, "stand") -- without waiting: the caller may be walking through `active`
	end
	for source in r.crew do
		net.emit(source, "xel_robbery:state", false)
		local p = XEL.getPlayer(source)
		if p then
			p:notify(say("over", { place = r.place.label }), "info")
		end
	end
end

local function join(r, p)
	if r.crew[p.source] then
		return
	end
	r.crew[p.source] = true
	r.ever[p.source] = true
	p:notify(say("joined", { place = r.place.label }), "info")
	tell_crew(r)
end

-- Waits. `quiet`: from aiming, said again every few seconds; refusals then aren't repeated. `site`: one of the game's
-- own robberies, which goes on in the game whatever we say: a refusal is said once, with that it will bring nothing.
-- Every refusal says why: a player who presses the key and sees nothing thinks it is broken.
local function start(p, id: number, quiet: boolean?, site: boolean?)
	if not XEL.cooldown(p.source, "robbery_start", 1) then
		return
	end
	local mark = `{p.source}:{id}`
	if bagless[mark] and has_bag(p) then
		refused[mark], bagless[mark] = nil, nil -- they went and got one
	end
	if site and refused[mark] and now() - refused[mark] < REFUSED then
		refused[mark] = now()
		return
	end
	local function no(key: string, values)
		if not site then
			return refuse(p, key, values, quiet)
		end
		refused[mark] = now()
		if key == "needBag" then
			bagless[mark] = true -- nothing can be taken there without one: no need to say what it is worth
			return p:notify(say(key), "error", 10000)
		end
		p:notify(say(key, values) .. " " .. say("worthless"), "error", 10000)
	end
	if not loaded then
		return no("notReady", nil)
	end
	refresh()
	local t = targets[id]
	if XEL.getPlayer(p.source) ~= p then
		return
	elseif not t then
		return no("notHere", nil)
	elseif not able(p) then
		return no("notAble", nil)
	elseif not has_bag(p) and (Config.lawCanRob or not is_police(p)) then
		return no("needBag", nil)
	end
	local r = active[id]
	if r then
		-- Another robber of the same crew, aiming too: in it, if they are there.
		if r.crew[p.source] then
			return
		elseif is_police(p) and not Config.lawCanRob then
			return no("isPolice", nil)
		elseif not in_zone(p, r) then
			return no("tooFar", nil)
		end
		return join(r, p)
	end
	local def = Config.kinds[t.kind]
	if is_police(p) and not Config.lawCanRob then
		return no("isPolice", nil)
	end
	-- One of the game's own was measured already, against where the game's is (`native`): it begins from further than ours,
	-- a gun drawn at the door is enough, and refusing it stops nothing.
	local near = site or p:isNear(t.place, Config.start) or p:isNear(clerk_of(t.place) or t.place, Config.start)
	if not near then
		return no("tooFar", nil)
	end
	local ok, why = armed(p)
	if not ok then
		return no(why :: string, { guns = guns() })
	end
	if (cooldowns[id] or 0) > os.time() then
		return no("cooldown", { minutes = math.ceil((cooldowns[id] - os.time()) / 60) })
	end
	local police = police_count()
	if police < def.police then
		return no("noPolice", { count = def.police, have = police })
	end
	local crew = {}
	local n = 0
	for _, other in XEL.getPlayers() do
		if able(other) and has_bag(other) and other:isNear(t.place, def.zone) and not (is_police(other) and not Config.lawCanRob) then
			crew[other.source] = true
			n += 1
		end
	end
	crew[p.source] = true
	if n < def.crew then
		return no("noCrew", { count = def.crew })
	end
	-- Nothing has waited since the checks: the place is theirs now.
	r = {
		id = id,
		place = t.place,
		kind = t.kind,
		def = def,
		spots = if Config.holdups then t.spots else {}, -- XEL's own spots off: the game's registers are the loot
		crew = crew,
		ever = table.clone(crew), -- whoever was in it, for money the game books after they walked out
		done = {},
		busy = {},
		opens = {},
		started = now(),
	}
	active[id] = r
	cool(id, def.cooldown)
	for source in crew do
		local other = XEL.getPlayer(source)
		if other then
			other:notify(say("started", { place = t.place.label }), "warning")
		end
	end
	tell_crew(r)
	if id > 0 then
		XEL.placePose(id, "hands_up")
	end
	set_timeout(math.max(0, def.alarm) * 1000, function()
		XEL.thread(alarm, r)
	end)
end

-- What they got, in words.
local function got(money: number, give): string
	local parts = {}
	if money > 0 then
		table.insert(parts, XEL.money(money))
	end
	for _, g in give do
		table.insert(parts, `{g.count} {label_of(g.name)}`)
	end
	return #parts > 0 and table.concat(parts, ", ") or "-"
end

-- Waits. They work on spot `spot_id`.
local function act(p, spot_id: number)
	if not XEL.cooldown(p.source, "robbery_act", Config.pause) then
		return
	end
	local owner = spot_of[spot_id]
	local r = owner and active[owner]
	if not r or not able(p) or XEL.getPlayer(p.source) ~= p then
		return
	end
	local spot = nil
	for _, s in r.spots do
		if s.id == spot_id then
			spot = s
		end
	end
	if not spot or r.done[spot.id] then
		return
	end
	if is_police(p) and not Config.lawCanRob then
		return refuse(p, "isPolice")
	elseif not has_bag(p) then
		return refuse(p, "needBag")
	end
	if not in_zone(p, r) or not p:isNear(spot, Config.reach + 1) then
		return refuse(p, "tooFar")
	end
	if r.busy[spot.id] then
		return refuse(p, "busy")
	end
	local step = r.def.steps[spot.what]
	local why, value = blocked(r, step)
	if why == "first" then
		return refuse(p, "notYet", { what = word("names", value) })
	elseif why == "wait" then
		return refuse(p, "doorWait", { seconds = value })
	end
	if step.item and not p:hasItem(step.item) then
		return refuse(p, "needItem", { item = label_of(step.item) })
	end
	join(r, p)
	r.busy[spot.id] = p.source
	tell_crew(r)
	local finished = p:progress({
		label = word("working", spot.what),
		ms = step.ms,
		stop = function()
			return r.over or not p:isNear(spot, Config.reach + 1)
		end,
	})
	r.busy[spot.id] = nil
	-- The world changed meanwhile.
	if not finished or r.over or r.done[spot.id] or not able(p) or XEL.getPlayer(p.source) ~= p
		or not p:isNear(spot, Config.reach + 1) then
		if not r.over then
			tell_crew(r)
		end
		return
	end
	local money = step.dirty and math.random(step.dirty[1], step.dirty[2]) or 0
	local give = {}
	for _, it in step.items or {} do
		local n = math.random(it.count[1], it.count[2])
		if n > 0 then
			table.insert(give, { name = it.name, count = n })
		end
	end
	local deal = { give = give, bag = true }
	if money > 0 then
		deal.money, deal.account = money, "dirty"
	end
	if step.item and step.use then
		deal.take = { { name = step.item, count = 1 } }
	end
	if money > 0 or #give > 0 or deal.take then
		local ok, reason = p:exchange(deal, "Robbery: " .. r.place.label)
		if not ok then
			tell_crew(r)
			local reasons = texts().reasons or {}
			return p:notify(say("failed", { reason = reasons[reason] or Config.text.en.reasons[reason] or reason }), "error")
		end
	end
	r.done[spot.id] = true
	if step.opens then
		r.opens[spot.id] = now() + step.opens
		for source in r.crew do
			local other = XEL.getPlayer(source)
			if other then
				other:notify(say("doorOpening", { seconds = step.opens }), "info")
			end
		end
	end
	p:notify(say("taken", { what = got(money, give) }), "success")
	if left_count(r) == 0 then
		for source in r.crew do
			local other = XEL.getPlayer(source)
			if other then
				other:notify(say("nothingLeft"), "warning")
			end
		end
	end
	tell_crew(r)
end

-- Once a second: who left, a door that opened, a robbery that lasted too long, alerts that are over.
set_interval(1000, function()
	XEL.thread(function()
		for id, r in active do
			if now() - r.started > r.def.limit then
				finish(r)
				continue
			end
			local changed = false
			for source in r.crew do
				local p = XEL.getPlayer(source)
				if not p or not able(p) or not in_zone(p, r) then
					r.crew[source] = nil
					changed = true
					net.emit(source, "xel_robbery:state", false)
					if p then
						p:notify(say("left"), "warning")
					end
				end
			end
			if not next(r.crew) then
				finish(r)
				continue
			end
			for spot, at in r.opens do
				if at <= now() then
					r.opens[spot] = nil
					changed = true
					for source in r.crew do
						local p = XEL.getPlayer(source)
						if p then
							p:notify(say("doorOpen"), "success")
						end
					end
				end
			end
			if changed or now() - (r.told or 0) >= 5 then
				tell_crew(r)
			end
		end
		for id, r in recent do
			if now() - r.ended > Config.native.grace then
				recent[id] = nil
			end
		end
		for mark, at in refused do
			if now() - at > REFUSED + Config.native.grace then
				refused[mark], bagless[mark] = nil, nil
			end
		end
		for i = #alerts, 1, -1 do
			if alerts[i].till <= now() then
				table.remove(alerts, i)
			end
		end
	end)
end)

-- The places change in game: a new one reaches players' games within 5 seconds (only what changed is sent). Police go
-- on duty: they are told of the alarms now and then.
set_interval(5000, function()
	XEL.thread(refresh)
end)
set_interval(15000, function()
	XEL.thread(send_alerts)
end)

---------------------------------------------------------------------------
-- How players get there
---------------------------------------------------------------------------

-- Admins put them down with /place. A "robbery" has someone standing there but no key of the core: holding it up is
-- our own prompt with a weapon in hand (client.luau), or aiming at them, or threatening the game's own clerk there.
XEL.registerPlaceType("robbery", {
	label = function() return say("robbery") end,
	prompt = function() return say("holdUp") end,
	description = function() return say("robberyHelp") end,
	quiet = true,
	blip = false,
	ped = "random",
	group = "robbery",
	fields = function() return { kind = say("fieldKind") } end,
}, function() end)

XEL.registerPlaceType("robbery_spot", {
	label = function() return say("spot") end,
	description = function() return say("spotHelp") end,
	hidden = true,
	group = "robbery",
	fields = function() return { robbery = say("fieldRobbery"), shop = say("fieldShop"), what = say("fieldWhat") } end,
}, function() end)

if next(Config.fence) then
	XEL.registerPlaceType("fence", {
		label = function() return say("fence") end,
		prompt = function() return say("fencePrompt") end,
		description = function() return say("fenceHelp") end,
		blip = false,
		group = "robbery",
	}, function(p, place)
		local take, total = {}, 0
		local inside = {} -- in the bag they carry
		local bag = p:getBag()
		for _, item in bag and bag.items or {} do
			inside[item.name] = (inside[item.name] or 0) + item.count
		end
		for name, price in Config.fence do
			local n = p:itemCount(name) + (inside[name] or 0)
			if n > 0 then
				table.insert(take, { name = name, count = n })
				total += n * price
			end
		end
		if #take == 0 then
			return p:notify(say("fenceNothing"), "info")
		end
		if not p:confirm(say("fenceTitle"), say("fenceSell", { money = XEL.money(total) })) or not p:isNear(place, place.radius + 3) then
			return
		end
		local ok, reason = p:exchange({ take = take, bag = true, money = total, account = "dirty" }, "Fence")
		if not ok then
			local reasons = texts().reasons or {}
			return p:notify(say("failed", { reason = reasons[reason] or reason }), "error")
		end
		p:notify(say("fenceSold", { money = XEL.money(total) }), "success")
	end)
end

-- The game says they aim at someone who stands at a place (the core checked where and that the hand isn't empty).
XEL.on("placeAimed", function(p, place)
	if Config.holdups and targets[place.id] then
		start(p, place.id, true)
	end
end)

net.on("xel_robbery:start", function(source, id)
	local p = XEL.getPlayer(source)
	if Config.holdups and p and type(id) == "number" then
		XEL.thread(start, p, id)
	end
end)

net.on("xel_robbery:act", function(source, id)
	local p = XEL.getPlayer(source)
	if p and type(id) == "number" then
		XEL.thread(act, p, id)
	end
end)

---------------------------------------------------------------------------
-- The game's own robberies: XEL alerts the police and pays dirty money
---------------------------------------------------------------------------

-- A shop of the game's own robbed far from any place of ours: a robbery of `native.kind` there. Its number says where it
-- is, in squares of CELL metres, so that its cooldown is kept like a place's. After a restart only the cooldowns are
-- left: a square beside this one that is still cooling is the same shop, seen from a step away.
local CELL = 20
local function cell_id(cx: number, cy: number): number
	return -((cx + 5000) * 10000 + (cy + 5000) + 1)
end

-- A robbery of one of the game's banks, or jewellers: at a "robbery" place of that kind, or where the city has one and no
-- other shop is nearer. The notes themselves don't say: a shop's till and a bank's drawer hold the same ones.
local BESIDE = 60 -- metres: its map marks the door, or the middle of the building
local function is_one(r, kind: string, list): boolean
	if r.kind == kind then
		return true
	end
	local function nearest(list): number
		local least = math.huge
		for _, s in list do
			least = math.min(least, (s[1] - r.place.x) ^ 2 + (s[2] - r.place.y) ^ 2)
		end
		return least
	end
	local d = nearest(list)
	return d <= BESIDE * BESIDE and d <= nearest(Shops)
end

local function site_target(site): number?
	if not Config.native.anywhere or not Config.kinds[Config.native.kind] then
		return nil
	end
	for id, t in sites do
		if XEL.distance(t.place, site) <= Config.native.reach then
			return id
		end
	end
	local cx, cy = math.floor(site.x / CELL), math.floor(site.y / CELL)
	local id = cell_id(cx, cy)
	for dx = -1, 1 do
		for dy = -1, 1 do
			local other = cell_id(cx + dx, cy + dy)
			if (cooldowns[other] or 0) > os.time() then
				id = other
			end
		end
	end
	local target = {
		place = { id = id, x = site.x, y = site.y, z = site.z, label = say("siteLabel"), data = {} },
		kind = Config.native.kind,
		spots = {},
	}
	-- What the police reads. The rules stay those of `native.kind`.
	local kinds = texts().kinds or Config.text.en.kinds
	if is_one(target, "jewellery", Jewellers) then
		target.place.label = kinds.jewellery or target.place.label
	elseif is_one(target, "bank", Banks) then
		target.place.label = kinds.bank or target.place.label
	end
	sites[id] = target
	return id
end

-- Pays `n` taken in the game's own robbery `r` to `p`: dirty money or marked bills (`native.pay`, `native.payBank`), never more than `native.max` for
-- one robbery and `native.perHour` for one character. Bills go into the bag, then the pockets. No room in either: dirty
-- money, so that nothing is lost.
local function pay(p, r, n: number)
	local citizen, left = p.citizenid, left_for(p.citizenid)
	if left <= 0 and not r.enough then
		r.enough = true -- said once
		p:notify(say("billsEnough"), "warning")
	end
	local amount = math.min(n, Config.native.max - (r.native or 0), left)
	if amount <= 0 then
		return
	end
	r.native = (r.native or 0) + amount -- counted before the wait: two at once can't both pay
	count_paid(citizen, amount)
	local why = "Robbery: " .. r.place.label
	local how = if is_one(r, "bank", Banks) then Config.native.payBank or "item" else Config.native.pay
	local bills = how == "item" and XEL.shared.items[Config.native.item] ~= nil
	local left_over = amount
	if bills then
		local put = p:stow(Config.native.item, amount) or 0
		if put > 0 then
			p:notify(say("bills", { money = XEL.money(put) }), "success")
		end
		left_over -= put
		if left_over <= 0 then
			return
		end
	end
	if p:addMoney("dirty", left_over, why) then
		return p:notify(say(if bills then "billsNoRoom" else "billsDirty", { money = XEL.money(left_over) }), if bills then "warning" else "success")
	end
	r.native -= left_over
	count_paid(citizen, -left_over)
end

-- Gives `n` of an item taken in the game's own robbery `r` to `p`: up to `native.maxThings` for the robbery, and what a fence
-- pays for them counts in `native.perHour` as money does. They go into the bag, then the pockets; what finds no room in
-- either stays behind.
local function give(p, r, name: string, n: number)
	local citizen, price = p.citizenid, tonumber(Config.fence[name]) or 0
	local most = math.min(n, (tonumber(Config.native.maxThings) or 0) - (r.things or 0))
	if price > 0 then
		most = math.min(most, left_for(citizen) // price)
	end
	if most <= 0 then
		if not r.enough then
			r.enough = true -- said once
			p:notify(say("billsEnough"), "warning")
		end
		return
	end
	r.things = (r.things or 0) + most -- counted before the wait, as money is
	count_paid(citizen, most * price)
	local had = p:stow(name, most) or 0
	r.things -= most - had
	count_paid(citizen, (had - most) * price)
	if had > 0 then
		p:notify(say("taken", { what = got(0, { { name = name, count = had } }) }), "success")
	end
	if had < most then
		p:notify(say("thingsNoRoom", { what = got(0, { { name = name, count = most - had } }) }), "warning")
	end
end

-- A model in hex, however it is written: "0x001A2B" and "1a2b" are the same.
local function plain(model: any): string
	return (tostring(model):lower():gsub("^0x", ""):gsub("^0+", ""))
end
local by_model = {} -- of `native.takes`
for key, is in type(Config.native.takes) == "table" and Config.native.takes or {} do
	by_model[plain(key)] = is
end

local TAKEN, EMPTIED = 3, 2 -- what the platform says was done to a thing

-- What a thing taken or emptied in the robbery `r` is (`native.takes`): "money", an item {name, count}, or false. A jeweller's
-- trays are emptied and stay there; anywhere else what is emptied is a till.
local function taken_is(r, model: string, done: number)
	local takes = Config.native.takes
	if not Config.native.things or type(takes) ~= "table" then
		return "money"
	end
	local is = by_model[model]
	if is == nil and is_one(r, "jewellery", Jewellers) then
		is = takes.jewellery
	elseif is == nil and done == TAKEN then
		is = takes[if is_one(r, "bank", Banks) then "bank" else r.kind]
	end
	return if is == nil then "money" else is
end

-- What the server says was taken, emptied or used in the game's own robbery `r` by `p`.
local function worth(done: number): number
	local range = if done == TAKEN then Config.native.bundle elseif done == EMPTIED then Config.native.register else nil
	if type(range) ~= "table" or (tonumber(range[2]) or 0) < 1 then
		return 0
	end
	local least = math.max(0, math.floor(tonumber(range[1]) or 0))
	return math.random(least, math.max(least, math.floor(range[2])))
end

local function loot(p, r, things)
	local money, items = 0, {}
	for _, thing in things do
		if type(thing) ~= "table" then
			continue
		end
		local done, model = tonumber(thing.done) or 0, plain(thing.model)
		local is = if done == TAKEN or done == EMPTIED then taken_is(r, model, done) else "money"
		if done >= EMPTIED and Config.native.tell then
			print(`robbery: {p.fullname} {if done == TAKEN then "took" else "emptied"} {model} at {r.place.label}: {if type(is) == "table" then is.name else is}`)
		end
		if type(is) == "table" then
			-- Emptied, then taken: one thing.
			local key = `{model} {math.floor((tonumber(thing.x) or 0) * 10)} {math.floor((tonumber(thing.y) or 0) * 10)}`
			r.got = r.got or {}
			if r.got[key] then
				continue
			end
			r.got[key] = true
		end
		if is == "money" then
			money += worth(done)
		elseif type(is) == "table" and XEL.shared.items[is.name] then
			local count = type(is.count) == "table" and is.count or { 1, 1 }
			items[is.name] = (items[is.name] or 0) + math.random(count[1], math.max(count[1], count[2]))
		end
	end
	if money > 0 and Config.native.money then
		pay(p, r, money)
	end
	for name, n in items do
		give(p, r, name, n)
	end
end

-- Whether one of the city's shops is there.
local function at_shop(site): boolean
	for _, s in Shops do
		if (s[1] - site.x) ^ 2 + (s[2] - site.y) ^ 2 <= BESIDE * BESIDE then
			return true
		end
	end
	return false
end
local strayed = {} -- citizen id -> when they last began one away from every shop

-- `"start"`: holds up the nearest place within `native.reach` of the site (or the game's shop there, `native.anywhere`),
-- with every check. `"loot"`: money taken there, or `things` as the server tells them, for someone who is or was in that
-- robbery, near the site, during it or within `native.grace` seconds after it.
local function native(source: number, kind: string, site, amount: any, things: any)
	local p = XEL.getPlayer(source)
	if not p or not p:isNear(site, Config.native.reach) then
		return
	end
	refresh()
	local best, least = nil, Config.native.reach
	for id, t in targets do
		local d = XEL.distance(t.place, site)
		if d <= least then
			best, least = id, d
		end
	end
	if kind == "start" then
		if best then
			return start(p, best, true, true)
		end
		best = site_target(site)
		if not best then
			return
		elseif active[best] or at_shop(site) then
			return start(p, best, true, true)
		end
		local wait = tonumber(Config.native.elsewhere or 3600) or 0
		if now() - (strayed[p.citizenid] or -math.huge) < wait then
			return p:notify(say("worthless"), "error", 10000)
		end
		start(p, best, true, true)
		if active[best] then
			strayed[p.citizenid] = now()
		end
		return
	end
	if best and refused[`{source}:{best}`] then
		return -- a robbery we refused: what the game gave there is worth nothing
	end
	local r = best and (active[best] or recent[best])
	local n = XEL.int(amount, 1)
	if not r or not (n or things) or not r.ever[source] or (r.over and now() - r.ended > Config.native.grace) then
		return
	end
	if XEL.getPlayer(source) ~= p or p.metadata.cuffed or p.metadata.isDead then
		return
	elseif not has_bag(p) then
		-- They began with one, and it is gone: taken off them, or put down.
		r.bagless = r.bagless or {}
		if not r.bagless[source] then
			r.bagless[source] = true
			p:notify(say("needBag"), "error")
		end
		return
	elseif things then
		loot(p, r, things)
	else
		pay(p, r, n)
	end
end

-- Another server resource that hears of the game's own robberies some other way tells us of one:
-- call("xel_robbery", "nativeRobbery", source, "start", x, y, z), call(..., source, "loot", x, y, z, amount).
provide("nativeRobbery", function(source, kind, x, y, z, amount)
	if type(source) ~= "number" or (kind ~= "start" and kind ~= "loot") or type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
		return false
	end
	XEL.thread(native, source, kind, { x = x, y = y, z = z }, amount)
	return true
end)

-- A player's own game says they threatened the clerk of one of the game's shops, here (the platform's robbery event, heard
-- in their game: client.luau). As the hook's "start": only ever a start, with every check; never any loot.
net.on("xel_robbery:site", function(source, x, y, z)
	local p = XEL.getPlayer(source)
	if p and type(x) == "number" and type(y) == "number" and type(z) == "number" and XEL.cooldown(source, "robbery_site", 2) then
		XEL.thread(native, source, "start", { x = x, y = y, z = z })
	end
end)

-- A server with `shop_robbery` tells scripts of the game's own robberies itself,
-- checked there: a fresh position near the site, only things inside a shop being robbed, each told once. A start goes
-- the way their game's `xel_robbery:site` goes (every check, the police dispatch), and what is taken is paid as the
-- cash claims below are (`native.pay`, to someone in that robbery, near, up to `native.max`). The game doesn't say how
-- much a bundle of notes held: `native.bundle` is what each is worth. The server knows where the player is, but that
-- there is a shop at all is still their game's word: like the claims, no money is paid unless `native.money` is on, and
-- `native.perHour` holds here too. Things are another matter (`native.things`): they need one of the city's jewellers, or
-- a place of the owner's, and the server knows where those are. Once the server has told one, it is the one
-- that pays: their games' cash claims are no longer paid (the game's cash is still taken back), so nothing is paid twice.
local serverTells = false
on("shop_robbery", function(sp, w)
	if type(sp) ~= "table" or type(sp.id) ~= "number" or type(w) ~= "table" then
		return
	end
	local site = { x = tonumber(w.x), y = tonumber(w.y), z = tonumber(w.z) }
	if not site.x or not site.y or not site.z then
		return
	end
	serverTells = true
	if w.kind == "start" then
		XEL.thread(native, sp.id, "start", site)
	elseif w.kind == "loot" and type(w.things) == "table" then
		XEL.thread(native, sp.id, "loot", site, nil, w.things)
	end
end)

-- A player's own game says the game gave it this much cash at the site of its robbery (the platform's `money_changed`, after
-- p11.202): a claim. Paid only as the hook's "loot" is (a robbery of ours there, with them in it, near, up to
-- `native.max`), and at most `native.reports` claims in 10 seconds.
local claims = {} -- source -> times of their last claims
net.on("xel_robbery:took", function(source, amount, x, y, z)
	local p = XEL.getPlayer(source)
	if serverTells or not Config.native.money or not p or type(amount) ~= "number" or type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
		return
	end
	local kept = {}
	for _, at in claims[source] or {} do
		if now() - at < 10 then
			table.insert(kept, at)
		end
	end
	if #kept >= Config.native.reports then
		claims[source] = kept
		return
	end
	table.insert(kept, now())
	claims[source] = kept
	XEL.thread(native, source, "loot", { x = x, y = y, z = z }, amount)
end)

on("player_left", function(p)
	claims[type(p) == "table" and p.id or p] = nil
end)

-- What their game needs to show anything: the settings, the places, the alarms. Also when it asks, because a game
-- whose half of this resource started after the server sent them (a restart) would otherwise never show a prompt.
-- Waits: the places as they are now.
local function welcome(p)
	refresh()
	if not p.source then
		return
	end
	net.emit(p.source, "xel_robbery:config", {
		start = Config.start,
		reach = Config.reach,
		holdUp = say("holdUp"),
		holdups = Config.holdups, -- false: no Hold up prompt of ours
		-- The game's cash taken in its robbery is told (money_changed). Not where the game's cash is the character's
		-- (the core's `money.game`): the core puts back what the game gives, and every payment would look like loot.
		money = Config.native.money and not XEL.shared.config.gameMoney,
		takeBack = Config.native.takeBack, -- and taken back from the game's wallet (wallet.add)
		grace = Config.native.grace,
		bag = Config.bag ~= false, -- no robbery without a bag: nothing is taken there with empty shoulders
	})
	net.emit(p.source, "xel_robbery:places", for_clients())
	send_alerts(p.source)
end

XEL.on("playerLoaded", welcome)

net.on("xel_robbery:hello", function(source)
	local p = XEL.getPlayer(source)
	if p and XEL.cooldown(source, "robbery_hello", 2) then
		XEL.thread(welcome, p)
	end
end)

XEL.on("jobChanged", function(p)
	send_alerts(p.source)
end)

XEL.on("ready", function()
	refresh()
end)
