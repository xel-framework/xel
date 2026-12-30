-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The dispatch's alerts in this player's game (the server decides who gets them: alerts.luau). On the map, each one's
-- icon and its zone, a disc of the game's own that flashes for a while; on a platform that draws none, a ring of points. The question asked with it is answered with a
-- key: what goes back is only "yes" or "no" to that one; the server then says where to drive, and the GPS route goes
-- there. Every platform function is looked for first: a build without one draws less, never fails.

local can_map = type(map) == "table" and type(map.marks) == "function"
local MOST = 100 -- marks a resource may give the map (20 on builds before 195: then fewer, see below)

local alerts = {} -- {x, y, z, label, icon?, colour?, radius, till, flash_till}
local look = { ring = 8, blink = 0.5, build = false }
local offer = nil -- what they are asked now: {id, till, yes, no}

local function number(v): number?
	local n = tonumber(v)
	return n and n == n and math.abs(n) < 100000 and n or nil
end

-- An icon on a pin and one without take their colour under different names.
local pins = {}
local function has_pin(icon: string): boolean
	if pins[icon] == nil then
		local ok, pin = pcall(call, "xel_core", "blipHasPin", icon)
		pins[icon] = not (ok and pin == false)
	end
	return pins[icon]
end

net.on("xel_jobs:alerts", function(list, settings)
	if type(settings) == "table" then
		look = {
			ring = math.clamp(math.floor(tonumber(settings.ring) or 0), 0, 16),
			blink = math.clamp(tonumber(settings.blink) or 0.5, 0.1, 5),
			build = settings.build == true,
		}
	end
	alerts = {}
	for _, a in type(list) == "table" and list or {} do
		local x, y, z = number(a.x), number(a.y), number(a.z)
		if x and y and z then
			table.insert(alerts, {
				x = x, y = y, z = z,
				label = type(a.label) == "string" and a.label:sub(1, 32) or nil,
				icon = type(a.icon) == "string" and a.icon or nil,
				colour = type(a.colour) == "string" and a.colour or nil,
				radius = math.clamp(tonumber(a.radius) or 0, 0, 1000),
				till = now() + (tonumber(a.seconds) or 0),
				flash_till = now() + (tonumber(a.flash) or 0),
			})
		end
	end
end)

---------------------------------------------------------------------------
-- The map
---------------------------------------------------------------------------

-- The marks for now. `step`: 1 everything, 2 without the rings (a build that takes fewer marks), 3 plain marks without
-- icons (a build from before icons, which also refuses `place`).
-- `areas`: the zones are drawn as discs, which flash by themselves: the icon stays.
local function marks(step: number, areas: boolean)
	local list = {}
	local shown = math.floor(now() / look.blink) % 2 == 0
	for _, a in alerts do
		if a.till <= now() then
			continue
		end
		local disc = areas and a.radius > 0
		local flashing = a.flash_till > now() and not disc
		if flashing and not look.build and not shown then
			continue -- the dark half of a flash
		end
		local function add(m)
			if #list < MOST then
				if flashing and look.build then
					m.flash = true -- the game blinks it (the platform with `flash` on map.marks)
				end
				table.insert(list, m)
			end
		end
		if step == 3 then
			add({ x = a.x, y = a.y, z = a.z, kind = "after", label = a.label })
			continue
		end
		local m = { x = a.x, y = a.y, z = a.z, kind = "place", label = a.label, icon = a.icon }
		if a.icon and a.colour then
			m[if has_pin(a.icon) then "colour" else "icon_colour"] = a.colour
		end
		add(m)
		if step == 1 and a.radius > 0 and not disc then
			for i = 1, look.ring do
				local turn = (i - 1) / look.ring * 2 * math.pi
				add({ x = a.x + a.radius * math.cos(turn), y = a.y + a.radius * math.sin(turn), z = a.z, kind = "place", label = a.label })
			end
		end
	end
	return list
end

local function key_of(list): string
	local parts = {}
	for _, m in list do
		table.insert(parts, `{m.kind}{m.x},{m.y}{m.icon or ""}{m.flash and "!" or ""}`)
	end
	return table.concat(parts, ";")
end

-- The zones, by the core, which has the only list of them. Sent when they change, and again before they are forgotten.
local zones, zones_at, discs = "", 0, false
local function draw_areas(): boolean
	local list, parts = {}, {}
	for _, a in alerts do
		if a.till > now() and a.radius > 0 and #list < 50 then
			local flashing = a.flash_till > now()
			table.insert(list, { x = a.x, y = a.y, z = a.z, radius = a.radius, label = a.label, flashing = flashing })
			table.insert(parts, `{a.x},{a.y},{a.radius}{flashing and "!" or ""}`)
		end
	end
	local key = table.concat(parts, ";")
	if key ~= zones or (key ~= "" and now() - zones_at > 30) then
		zones, zones_at = key, now()
		local ok, done = pcall(call, "xel_core", "areas", "xel_jobs", list)
		discs = ok and done == true
	end
	return discs
end

local on_map = ""
local step = 1 -- the most this build has taken
local function draw()
	local areas = draw_areas()
	if not can_map then
		return
	end
	local list = marks(step, areas)
	local key = key_of(list)
	if key == on_map then
		return
	end
	while not pcall(map.marks, list) do
		if step == 3 then
			return -- nothing this build takes: tried again when the list changes
		end
		step += 1
		list = marks(step, areas)
		key = key_of(list)
	end
	on_map = key
end
set_interval(100, draw)

---------------------------------------------------------------------------
-- The question
---------------------------------------------------------------------------

local function key_name(v, default: string): string
	if type(v) ~= "string" then
		return default
	end
	if type(input.has_key) == "function" then
		local ok, known = pcall(input.has_key, v)
		if not ok or not known then
			return default
		end
	end
	return v
end

-- The question's notice (sent by the server with this tag) off the screen: it is not left for its 20 s once answered,
-- withdrawn, timed out or the officer is off duty. A build without the core's `closeNotice` leaves it to fade.
local function close_notice()
	if type(call) == "function" then
		pcall(call, "xel_core", "closeNotice", "xel_jobs:ask")
	end
end

net.on("xel_jobs:offer", function(o)
	if type(o) ~= "table" or type(o.id) ~= "number" then
		if offer then
			offer = nil
			close_notice()
		end
		return
	end
	offer = {
		id = o.id,
		till = now() + math.clamp(tonumber(o.seconds) or 20, 1, 120),
		yes = key_name(o.yes, "y"),
		no = key_name(o.no, "n"),
	}
end)

local function pressed(key: string): boolean
	local ok, yes = pcall(input.pressed, key)
	return ok and yes == true
end

-- Typing in the chat, the console, a menu of XEL's open: the key is theirs, not an answer.
local function busy(): boolean
	if type(input.overlay_busy) == "function" and input.overlay_busy() then
		return true
	end
	if type(call) == "function" then
		local ok, open = pcall(call, "xel_core", "menuOpen")
		return ok and open == true
	end
	return false
end

on("tick", function()
	if not offer then
		return
	end
	if now() > offer.till then
		offer = nil -- the server has moved on too
		close_notice()
		return
	end
	local yes = pressed(offer.yes)
	local no = not yes and pressed(offer.no)
	if (yes or no) and not busy() then
		local id = offer.id
		offer = nil
		close_notice()
		net.emit("xel_jobs:answer", id, yes)
	end
end)

XEL.on("playerUnloaded", function()
	if offer then
		offer = nil
		close_notice()
	end
end)

-- Yes, and the server agreed: the GPS route there. The player's own waypoint is replaced, as a click on the map would.
net.on("xel_jobs:route", function(r)
	if type(r) ~= "table" then
		return
	end
	local x, y, z = number(r.x), number(r.y), number(r.z)
	if not (x and y and z) then
		return
	end
	local set = false
	if type(map) == "table" and type(map.waypoint) == "function" then
		local ok, took = pcall(map.waypoint, x, y, z)
		set = ok and took == true
	end
	if not set and type(r.fail) == "string" then
		XEL.notify(r.fail, 6000)
	end
end)
