-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Selling to the game's own people in the street (Config.street). They are each game's own, so this server doesn't see them: a
-- changed game can make one up. Nothing hangs on its word, then: the product, how many, the price and the answer are decided
-- here, and what bounds the sales is counted on the character (each one asked, refusals too) and on the place.

local say = Grow.say
local rule = type(Config.street) == "table" and Config.street or { on = false } -- a config from before this has none: off
local record = player -- the platform's player(id): elsewhere `player` is a character

local KEY = "xel_grow_street" -- the character's hour: {since, asked}, in os.time()
local HOUR = 3600
local deals = {} -- {x, y, zone, at}: the last sales, wherever they were
local rode = {} -- source -> true: their game saw the one being asked get into a vehicle

local function terms()
	if not rule.on then
		return false
	end
	local items = {}
	for name in Config.buyer.prices do
		items[name] = true
	end
	return { items = items, word = say("streetSell"), reach = rule.reach, stay = math.clamp(math.ceil(rule.ms / 1000) + 3, 1, 120) }
end

net.on("xel_grow:street", function(source)
	if XEL.getPlayer(source) and XEL.cooldown(source, "xel_grow_street", 2) then
		net.emit(source, "xel_grow:street", terms())
	end
end)

local function where(player)
	local r = player.source and record(player.source)
	return r and r.pos and r or nil
end

-- How many sales there were around here lately.
local function around(at, zone: number): number
	local n = 0
	for i = #deals, 1, -1 do
		local d = deals[i]
		if os.time() - d.at >= rule.area.minutes * 60 then
			table.remove(deals, i)
		elseif d.zone == zone and math.sqrt((d.x - at.x) ^ 2 + (d.y - at.y) ^ 2) <= rule.area.radius then
			n += 1
		end
	end
	return n
end

-- One more asked in this hour; nil when there have been enough.
local function hour(player)
	local h = player.metadata[KEY]
	local since, asked = type(h) == "table" and tonumber(h.since) or 0, type(h) == "table" and tonumber(h.asked) or 0
	local t = os.time()
	if t - since >= HOUR or since > t then
		since, asked = t, 0
	end
	return if asked >= rule.perHour then nil else { since = since, asked = asked + 1 }
end

-- Whether that shared object, when their game names one, is somebody of the street near them.
local function real(object, at): boolean
	if object == nil then
		return true
	end
	for _, o in objects() do
		if o.id == object then
			return o.kind == "ped" and o.ambient == true and not o.driving and XEL.distance(o.pos, at) <= rule.reach + 6 -- places come a moment late
		end
	end
	return false
end

local function alert(at)
	if type(call) ~= "function" then
		return
	end
	-- Not to the metre: a witness says about where.
	local a, d = math.random() * 2 * math.pi, math.random() * rule.alert.radius / 2
	pcall(call, "xel_jobs", "alert", {
		x = at.x + math.cos(a) * d, y = at.y + math.sin(a) * d, z = at.z,
		place = say("streetPlace"), text = say("streetAlert"), label = say("streetLabel"),
		icon = rule.alert.icon, colour = rule.alert.colour, radius = rule.alert.radius, seconds = rule.alert.seconds, jobs = rule.alert.jobs,
	})
end

-- What this one takes from: any stack in the pockets, and the bag's only when the pockets have none.
local function pick(list)
	local pockets = {}
	for _, line in list do
		if not line.inBag then
			table.insert(pockets, line)
		end
	end
	local from = if #pockets > 0 then pockets else list
	return from[math.random(#from)]
end

local function sell(player, who)
	local r = where(player)
	if not r or not Grow.able(player) or XEL.distance(r.pos, who) > rule.reach + 1.5 or not real(who.object, r.pos) then
		return player:notify(say("streetGone"), "warning")
	elseif Grow.law(player) then
		return player:notify(say("unable"), "error")
	elseif #(Grow.sellable(player)) == 0 then
		return player:notify(say("nothing"), "warning")
	elseif not hour(player) then
		return player:notify(say("streetHour"), "warning")
	elseif around(r.pos, r.zone or 0) >= rule.area.most then
		return player:notify(say("streetTired"), "warning")
	end
	local source = player.source
	rode[source] = nil
	local done = Grow.work(player, nil, "streetOffer", rule.ms, nil, function()
		return rode[source] == true
	end)
	-- Nothing taken, nothing counted: they were never asked to the end.
	if rode[source] then
		rode[source] = nil
		return player:notify(say("streetGone"), "warning")
	elseif not done then
		return
	end
	r = where(player)
	if not r or XEL.distance(r.pos, who) > rule.reach + 3 then
		return player:notify(say("streetGone"), "warning")
	end
	-- What they have now, not before the bar.
	local list = Grow.sellable(player)
	local count = hour(player)
	if #list == 0 or not count then
		return player:notify(say(if count then "nothing" else "streetHour"), "warning")
	elseif around(r.pos, r.zone or 0) >= rule.area.most then -- somebody else sold the last one here meanwhile
		return player:notify(say("streetTired"), "warning")
	end
	if math.random(100) <= rule.refuse then
		-- Counted first: nobody asks again for free.
		local ok = player:setMeta(KEY, count)
		local calls = math.random(100) <= rule.call
		player:notify(say(if calls and ok then "streetCalls" else "streetNo"), "warning")
		if calls then
			alert(r.pos)
		end
		return
	end
	local line = pick(list)
	local n = math.random(math.min(line.count, math.max(1, rule.most)))
	local money = math.max(1, math.floor(Grow.worth(line.name, line.purity, n, line.metadata) * rule.price))
	local deal = { x = r.pos.x, y = r.pos.y, zone = r.zone or 0, at = os.time() }
	table.insert(deals, deal)
	Grow.add_sold(line.name, n)
	local ok, reason = player:exchange({
		take = { { name = line.name, count = n, slot = line.slot, inBag = line.inBag, metadata = line.metadata or {} } },
		money = money, account = Config.account, meta = { [KEY] = count },
	}, say("saleReason"))
	if ok then
		return player:notify(say("streetSold", { count = n, item = Grow.label_of(line.name), price = XEL.money(money) }), "success")
	end
	Grow.add_sold(line.name, -n)
	local i = table.find(deals, deal)
	if i then
		table.remove(deals, i)
	end
	player:notify(Grow.why_not(reason), "error")
end

net.on("xel_grow:rides", function(source)
	rode[source] = true
end)

net.on("xel_grow:sell", function(source, who)
	local character = XEL.getPlayer(source)
	if not rule.on or not character or type(who) ~= "table" then
		return
	end
	local at = {}
	for _, k in { "x", "y", "z" } do
		local n = who[k]
		if type(n) ~= "number" or n ~= n or math.abs(n) > 100000 then
			return
		end
		at[k] = n
	end
	at.object = type(who.object) == "number" and who.object or nil
	XEL.thread(Grow.alone, character, sell, at)
end)
