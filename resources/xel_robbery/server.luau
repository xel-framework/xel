-- Hold-ups: a clerk held at gunpoint, then registers, cases, safes and vaults worked one by one, the police told,
-- dirty money and things for it. Everything is decided here. A player's game only says that they aim at a clerk (the
-- core checks where they stand and that their hand isn't empty), that they pressed the prompt, or picked an action:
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

local cooldowns = {} -- place id -> os.time() until which it can't be robbed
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
	loaded = true
end)

local function cool(id: number, seconds: number)
	local till = os.time() + math.max(0, math.floor(seconds))
	cooldowns[id] = till
	XEL.thread(write, "INSERT INTO xel_robbery(place, until_at) VALUES(?, ?) ON CONFLICT(place) DO UPDATE SET until_at = excluded.until_at", { id, till })
end

---------------------------------------------------------------------------
-- What can be robbed: "robbery" places, shops of xel_shops, and their spots
---------------------------------------------------------------------------

local targets = {} -- place id -> {place, kind, spots = {{id, x, y, z, what}}}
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
	-- Without spots of its own, the counter is the register.
	for id, t in list do
		table.sort(t.spots, function(a, b)
			return a.id < b.id
		end)
		if #t.spots == 0 and Config.kinds[t.kind].steps.register then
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

-- A gun of theirs in their hand, as their game says it: the item in the pockets and its weapon in the hand.
local function armed(p): boolean
	local who = p.source and record(p.source)
	local hand = who and type(who.weapon) == "string" and tonumber(who.weapon, 16)
	if not hand then
		return false
	end
	for item, hash in Config.weapons do
		if tonumber(hash, 16) == hand and p:hasItem(item) then
			return true
		end
	end
	return false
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
		text = say("taskText", { left = left }),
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

local function alarm(r)
	if r.over or r.alarmed then
		return
	end
	r.alarmed = true
	table.insert(alerts, { id = r.id, x = r.place.x, y = r.place.y, z = r.place.z, label = say("alarmMap"), till = now() + Config.alertSeconds })
	local text = say("alarm", { place = r.place.label })
	for _, p in XEL.getPlayers() do
		if is_police(p) then
			p:notify(text, "warning", 12000)
			net.emit(p.source, "chat:add", { kind = "system", text = text })
		end
	end
	send_alerts()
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
	active[r.id] = nil
	XEL.thread(XEL.placePose, r.id, "stand") -- without waiting: the caller may be walking through `active`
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
	p:notify(say("joined", { place = r.place.label }), "info")
	tell_crew(r)
end

-- Waits. `quiet`: from aiming, said again every few seconds; refusals then aren't repeated.
local function start(p, id: number, quiet: boolean?)
	if not loaded or not XEL.cooldown(p.source, "robbery_start", 1) then
		return
	end
	refresh()
	local t = targets[id]
	if not t or not able(p) or XEL.getPlayer(p.source) ~= p then
		return
	end
	local r = active[id]
	if r then
		-- Another robber of the same crew, aiming too: in it, if they are there.
		if not r.crew[p.source] and in_zone(p, r) and not (is_police(p) and not Config.lawCanRob) then
			join(r, p)
		end
		return
	end
	local def = Config.kinds[t.kind]
	if is_police(p) and not Config.lawCanRob then
		return refuse(p, "isPolice", nil, quiet)
	end
	local near = p:isNear(t.place, Config.start) or p:isNear(clerk_of(t.place) or t.place, Config.start)
	if not near then
		return refuse(p, "tooFar", nil, quiet)
	end
	if not armed(p) then
		return refuse(p, "notArmed", nil, quiet)
	end
	if (cooldowns[id] or 0) > os.time() then
		return refuse(p, "cooldown", nil, quiet)
	end
	if police_count() < def.police then
		return refuse(p, "noPolice", { count = def.police }, quiet)
	end
	local crew = {}
	local n = 0
	for _, other in XEL.getPlayers() do
		if able(other) and other:isNear(t.place, def.zone) and not (is_police(other) and not Config.lawCanRob) then
			crew[other.source] = true
			n += 1
		end
	end
	crew[p.source] = true
	if n < def.crew then
		return refuse(p, "noCrew", { count = def.crew }, quiet)
	end
	-- Nothing has waited since the checks: the place is theirs now.
	r = {
		id = id,
		place = t.place,
		kind = t.kind,
		def = def,
		spots = t.spots,
		crew = crew,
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
	XEL.placePose(id, "hands_up")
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
	local deal = { give = give }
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
		for i = #alerts, 1, -1 do
			if alerts[i].till <= now() then
				table.remove(alerts, i)
			end
		end
	end)
end)

-- The places change in game, and police go on duty: both are told now and then.
set_interval(15000, function()
	XEL.thread(function()
		refresh()
		send_alerts()
	end)
end)

---------------------------------------------------------------------------
-- How players get there
---------------------------------------------------------------------------

-- Admins put them down with /place. A "robbery" has someone standing there but no key: holding it up is aiming at
-- them, or our own prompt where the game can't tell (client.luau).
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
		for name, price in Config.fence do
			local n = p:itemCount(name)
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
		local ok, reason = p:exchange({ take = take, money = total, account = "dirty" }, "Fence")
		if not ok then
			local reasons = texts().reasons or {}
			return p:notify(say("failed", { reason = reasons[reason] or reason }), "error")
		end
		p:notify(say("fenceSold", { money = XEL.money(total) }), "success")
	end)
end

-- The game says they aim at someone who stands at a place (the core checked where and that the hand isn't empty).
XEL.on("placeAimed", function(p, place)
	if targets[place.id] then
		start(p, place.id, true)
	end
end)

net.on("xel_robbery:start", function(source, id)
	local p = XEL.getPlayer(source)
	if p and type(id) == "number" then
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
-- A hook for the game's own robberies
---------------------------------------------------------------------------

-- Another server resource that reads the game's own robberies (FasterMP's `sixm:robbery`, heard in players' games)
-- tells us of one here, so that it is one of ours: the same checks, cooldown, police and alarm, and its loot paid in
-- dirty money. call("xel_robbery", "nativeRobbery", source, "start", x, y, z) when a player threatens the clerk at a
-- site; call(..., source, "loot", x, y, z, amount) for money they took there. Only a robbery of ours that is under way
-- at the nearest place, with them in it, pays, and never more than Config.native.max for one robbery.
local function native(source: number, kind: string, site, amount: any)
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
	if not best then
		return
	end
	if kind == "start" then
		return start(p, best, true)
	end
	local r = active[best]
	local n = XEL.int(amount, 1)
	if not r or not n or not r.crew[source] or not in_zone(p, r) or not able(p) then
		return
	end
	local pay = math.min(n, Config.native.max - (r.native or 0))
	if pay <= 0 then
		return
	end
	r.native = (r.native or 0) + pay -- counted before the wait: two at once can't both pay
	local ok = p:addMoney("dirty", pay, "Robbery: " .. r.place.label)
	if not ok then
		r.native -= pay
	end
end

provide("nativeRobbery", function(source, kind, x, y, z, amount)
	if type(source) ~= "number" or (kind ~= "start" and kind ~= "loot") or type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
		return false
	end
	XEL.thread(native, source, kind, { x = x, y = y, z = z }, amount)
	return true
end)

XEL.on("playerLoaded", function(p)
	net.emit(p.source, "xel_robbery:config", {
		weapons = (function()
			local list = {}
			for _, hash in Config.weapons do
				table.insert(list, hash:lower())
			end
			return list
		end)(),
		start = Config.start,
		reach = Config.reach,
		holdUp = say("holdUp"),
	})
	net.emit(p.source, "xel_robbery:places", for_clients())
	send_alerts(p.source)
end)

XEL.on("jobChanged", function(p)
	send_alerts(p.source)
end)

XEL.on("ready", function()
	refresh()
end)
