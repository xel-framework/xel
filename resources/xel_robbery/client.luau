-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own shop robberies (the platform's robbery event): where ours threatened a clerk is told to the server, which
-- makes it a robbery of XEL's (police, alarm, cooldown), and the cash the game gives there (`money_changed`) is told
-- too, to be paid in dirty money, and taken back from the game's wallet where the platform can (`wallet.add`).
-- Shows what the server says: XEL's own prompt at a register or a case while a robbery lasts (and the game's targeting
-- on it where the platform has one), the robbery on the HUD, marks on the ground at what is left, the alarm on the police's
-- map. Holding a place up: XEL's prompt near the clerk while a weapon is in hand, always, so that it works whatever the
-- build can or can't say; aiming at XEL's clerk (the core tells the server), and threatening the game's own clerk where
-- the platform shares the game's shop robberies (`sixm:robbery`), start it too. Any weapon: the server says why one won't
-- do, rather than nothing showing. What goes back is only "this one, now".
local can_prompt = type(call) == "function"
local can_map = type(map) == "table" and type(map.marks) == "function"
local can_mark = type(marker) == "table" and type(marker.set) == "function" and type(marker.clear) == "function"
local can_target = type(target) == "table" and type(target.add) == "function" and type(target.remove) == "function"

local settings = nil -- {start, reach, holdUp, holdups, money, takeBack, grace}
local places = {} -- what can be held up: {id, x, y, z, at?, person, label}
local state = nil -- the robbery they are in: {id, label, zone, spots, text, left, count}
local heard = 0 -- when the server last said so: it does every 5 s while it lasts
local alerts = {} -- for the police: {x, y, z, label, till}

net.on("xel_robbery:config", function(c)
	settings = type(c) == "table" and c or nil
end)
net.on("xel_robbery:places", function(list)
	places = type(list) == "table" and list or {}
end)
net.on("xel_robbery:state", function(s)
	state = type(s) == "table" and s or nil
	heard = now()
end)
net.on("xel_robbery:alerts", function(list)
	alerts = {}
	for _, a in type(list) == "table" and list or {} do
		table.insert(alerts, { x = a.x, y = a.y, z = a.z, label = a.label, till = now() + (tonumber(a.seconds) or 0) })
	end
end)

local function position()
	local self = me()
	local p = self and player(self.id)
	return p and p.pos
end

-- The robbery they are in is over for this game too when the server says no more of it (a restart, the word that ended it
-- lost), or when they are well out of its zone: its text would stay on the screen for good.
local SILENCE, OUT = 12, 15 -- seconds; metres past the zone
local function forget()
	local zone = state and state.zone
	local at = type(zone) == "table" and position()
	if state and (now() - heard > SILENCE or (at and XEL.distance(zone, at) > (tonumber(zone.radius) or 20) + OUT)) then
		state = nil
	end
end

local function menus(): boolean
	return XEL.shared ~= nil and XEL.shared.config ~= nil and XEL.shared.config.interaction == "menus"
end

local BARE = tonumber("5595784f", 16)

-- Something in hand. Which weapon is the server's to judge, and to say.
local function holding(): boolean
	if not settings or type(weapon) ~= "table" or type(weapon.current) ~= "function" then
		return false
	end
	local ok, hand = pcall(weapon.current)
	local n = ok and type(hand) == "string" and tonumber(hand, 16)
	return n ~= nil and n ~= false and n ~= 0 and n ~= BARE
end

---------------------------------------------------------------------------
-- What the key does here
---------------------------------------------------------------------------

-- The nearest spot of the robbery that can be worked, within reach.
local function nearest_spot(at)
	local best, least = nil, (settings and settings.reach or 2)
	for _, s in state and state.spots or {} do
		local d = s.state == "ready" and XEL.distance(s, at)
		if d and d <= least then
			best, least = s, d
		end
	end
	return best
end

-- A place to hold up with our prompt. It shows even where aiming at the clerk can do it (the platform after build 196): the
-- clerk players aim at is often the game's own, not XEL's, and the aim isn't seen in every game. Never nothing.
local function nearest_place(at)
	if state or not holding() or settings.holdups == false then
		return nil
	end
	-- As far as the server lets a place be held up from: across the shop, not only at the counter.
	local best, least = nil, math.clamp(tonumber(settings.start) or 3, 1, 15)
	for _, p in places do
		local d = math.min(XEL.distance(p, at), p.at and XEL.distance(p.at, at) or math.huge)
		if d <= least then
			best, least = p, d
		end
	end
	return best
end

local asked = nil -- what our prompt is for: {kind, id}
set_interval(100, function()
	if not can_prompt then
		return
	end
	local at = XEL.isLoaded() and position()
	local spot = at and nearest_spot(at)
	local place = at and not spot and nearest_place(at)
	local text = spot and spot.label or place and settings and settings.holdUp or false
	local ok, pressed = pcall(call, "xel_core", "prompt", "xel_robbery", text)
	if not ok then
		return
	end
	if pressed and asked then
		net.emit(asked.kind == "spot" and "xel_robbery:act" or "xel_robbery:start", asked.id)
	end
	asked = spot and { kind = "spot", id = spot.id } or place and { kind = "place", id = place.id } or nil
end)

---------------------------------------------------------------------------
-- The game's own shop robberies (the platform after build 196)
---------------------------------------------------------------------------

-- The server sends the games near a robbery of the game's own `"site", robber, x, y, z, ...` every second while it
-- lasts. Ours threatened the clerk there: the server is asked to make it one of XEL's (the nearest place, with every
-- check, and a refusal says why). Once for a site, and again every 15 s while it lasts: police may have come on duty.
local site_told, site_at = nil, -100
local robbing = nil -- where ours robs one of the game's shops: {x, y, z, till}
local robbed = {} -- the same by the shop's interior, as two next to each other can go on at once: its id -> until when
net.on("sixm:robbery", function(kind, robber, x, y, z, _, room)
	local self = me()
	if kind ~= "site" or not self or robber ~= self.id or not settings then
		return
	end
	if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
		return
	end
	robbing = { x = x, y = y, z = z, till = now() + math.clamp(tonumber(settings.grace) or 20, 1, 120) }
	if type(room) == "number" then
		robbed[room] = robbing.till
	end
	if state then
		return
	end
	local key = `{math.floor(x)},{math.floor(y)}`
	if key == site_told and now() - site_at < 15 then
		return
	end
	site_told, site_at = key, now()
	net.emit("xel_robbery:site", x, y, z)
end)

-- The cash the game gives while ours robs one of its shops, and a little after: the server is told how much, and pays
-- it (`native.pay`) if it holds. The game's own cash is taken back (the platform after p11.202: `wallet.add`), so that it
-- isn't money twice; taking it back is a fall, never told. Before that build `money_changed` never comes.
on("money_changed", function(after, before)
	if not robbing or now() > robbing.till or not settings or not settings.money then
		return
	end
	if type(after) ~= "table" or type(before) ~= "table" then
		return
	end
	local gain = math.floor((tonumber(after.cash) or 0) - (tonumber(before.cash) or 0))
	if gain <= 0 then
		return
	end
	net.emit("xel_robbery:took", gain, robbing.x, robbing.y, robbing.z)
	if settings.takeBack and type(wallet) == "table" and type(wallet.add) == "function" then
		pcall(wallet.add, "cash", -gain)
	end
end)

-- No bag, no robbery (`bag`): the server says so, but the game's own goes on, and it hangs a bag of its own on whoever
-- takes something there. So in the shop they rob, and there only, its button on tills and notes is gone until they have a
-- bag. Should something be taken all the same (a glass case broken before anybody was threatened), the game's bag goes
-- as it comes.
-- With one, during a robbery the server took, the game's actions that take things in a shop are given back: the core keeps them
-- off with "pickup" (`weapons.gameActions`). What is taken goes into our bag: the entry the game keeps of it goes too.
local INTERACT = 0xF2BB78BB -- the game's control behind that button
local TAKE = { "fcf9e410", "cbea2bf0" } -- the game's actions that take the notes of a till, and jewels
local BAG_PLACES = { ["2a0de6f6"] = true, ["42ed18b0"] = true } -- where the game puts a bag of its own on somebody
local can_block = type(input) == "table" and type(input.block) == "function"
local can_look = type(world) == "table" and type(world.interior) == "function"
local can_empty = type(items) == "table" and type(items.list) == "function" and type(items.remove) == "function"

local function has_bag(): boolean
	for name, count in XEL.player and XEL.player.items or {} do
		local def = XEL.shared.items[name]
		if def and def.holds and count ~= 0 then
			return true
		end
	end
	return false
end

local shut = false
local function hold_back(on_: boolean)
	if can_block and on_ ~= shut and pcall(input.block, INTERACT, on_, "bag") then
		shut = on_
	end
end

local taking = false
set_interval(500, function()
	local inside = nil
	if can_look and settings and XEL.isLoaded() then
		local ok, room = pcall(world.interior)
		inside = ok and type(room) == "table" and room.id or nil
	end
	local ready = settings ~= nil and (not settings.bag or has_bag())
	hold_back(inside ~= nil and not ready and (robbed[inside] or 0) >= now())
	local take = inside ~= nil and ready and state ~= nil
	-- Said again while it lasts: a core that restarts has forgotten it.
	if take or taking then
		local done = true
		for _, action in TAKE do
			done = pcall(call, "xel_core", "freeAction", "xel_robbery", action, take) and done
		end
		taking = take or not done
	end
	if inside and settings.bag and can_empty then
		local ok, list = pcall(items.list, 0)
		for _, row in ok and type(list) == "table" and list or {} do
			if BAG_PLACES[row.slot] then
				pcall(items.remove, row.id)
			end
		end
	end
end)

---------------------------------------------------------------------------
-- The game's own targeting, on what can be worked now
---------------------------------------------------------------------------

local targeted = {} -- spot id -> the action's id
if can_target then
	on("target_selected", function(id)
		for spot, action in targeted do
			if action == id then
				net.emit("xel_robbery:act", spot)
			end
		end
	end)
end

local function retarget()
	if not can_target then
		return
	end
	local wanted = {}
	if not menus() then
		for _, s in state and state.spots or {} do
			if s.state == "ready" then
				wanted[s.id] = s
			end
		end
	end
	for spot, action in targeted do
		if not wanted[spot] then
			pcall(target.remove, action)
			targeted[spot] = nil
		end
	end
	for spot, s in wanted do
		if not targeted[spot] then
			local ok, action = pcall(target.add, {
				kind = "zone",
				label = s.label,
				zone = { x = s.x, y = s.y, z = s.z, radius = 1 },
				distance = math.clamp(settings and settings.reach or 2, 0.5, 10),
			})
			if ok and action then
				targeted[spot] = action
			end
		end
	end
end

---------------------------------------------------------------------------
-- The HUD, the ground and the map
---------------------------------------------------------------------------

local drawn = {}
local on_map = ""
local asked_at = -10
set_interval(1000, function()
	-- Nothing came (this half started after the server sent it): ask.
	if not settings and XEL.isLoaded() and now() - asked_at >= 3 then
		asked_at = now()
		net.emit("xel_robbery:hello")
	end
	forget()
	retarget()
	if can_prompt then
		local some = state and state.count > 0 -- a robbery of the game's own has no spots of ours to count
		pcall(call, "xel_core", "task", "xel_robbery", state and { title = state.label, text = state.text, done = some and state.count - state.left or nil, count = some and state.count or nil } or false)
	end
	-- A mark on the ground at each spot that can be worked, as XEL's places have them.
	if can_mark then
		local wanted = {}
		local usual = XEL.shared and XEL.shared.config and type(XEL.shared.config.markers) == "table" and XEL.shared.config.markers or {}
		for _, s in state and usual.enabled ~= false and state.spots or {} do
			if s.state == "ready" then
				local id = "spot" .. s.id
				if pcall(marker.set, id, { x = s.x, y = s.y, z = s.z - 0.95, kind = usual.kind or "cylinder", colour = "red", scale = math.clamp((tonumber(usual.scale) or 0.3) * 0.6, 0.1, 10) }) then
					wanted[id] = true
				end
			end
		end
		for id in drawn do
			if not wanted[id] then
				pcall(marker.clear, id)
			end
		end
		drawn = wanted
	end
	-- The alarm on the map, for the police.
	if can_map then
		local list, key = {}, ""
		for _, a in alerts do
			if a.till > now() then
				table.insert(list, { x = a.x, y = a.y, z = a.z, kind = "place", icon = "blip_cash_robbery", colour = "red", label = a.label })
				key ..= `{a.x},{a.y};`
			end
		end
		if key ~= on_map then
			on_map = key
			if not pcall(map.marks, list) then
				for _, m in list do
					m.icon, m.colour, m.kind = nil, nil, "after" -- a build without icons on the map: a plain mark
				end
				pcall(map.marks, list)
			end
		end
	end
end)
