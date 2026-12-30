-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The panel and the lines on screen, and the clips that are tried. The server says who gets them.

local panel = false
local from_server = {}
local frames, fps, since = 0, 0, now()
local has_anim = type(anim) == "table" and type(anim.play) == "function"
local page = type(SendNUIMessage) == "function"

local function send(message)
	if page then
		SendNUIMessage(message)
	end
end

-- The panel hides while a menu or a page of XEL is open: both are drawn on the left of the screen, and neither would
-- read. It is back when they close.
local covered = false
local function xel_open(): boolean
	if type(call) ~= "function" then
		return false
	end
	local ok, open = pcall(call, "xel_core", "menuOpen")
	return ok and open == true
end
local function shown(): boolean
	return panel and not covered
end

net.on("xel_dev:panel", function(on_)
	panel = on_ == true
	covered = panel and xel_open()
	send({ panel = shown() })
end)
net.on("xel_dev:server", function(info)
	from_server = type(info) == "table" and info or {}
end)
net.on("xel_dev:feed", function(kind, text)
	send({ feed = { kind = kind, text = text } })
end)

on("tick", function()
	if not panel then
		return
	end
	frames += 1
	local t = now()
	if t - since >= 1 then
		fps, frames, since = math.floor(frames / (t - since) + 0.5), 0, t
	end
end)

local before, before_at = nil, 0
set_interval(250, function()
	if not panel then
		return
	end
	if xel_open() ~= covered then
		covered = not covered
		send({ panel = shown() })
	end
	if covered then
		return
	end
	local self = me()
	local p = self and player(self.id)
	local at, s = p and p.pos, from_server
	if not at then
		return
	end
	local t, speed = now(), 0
	if before and t > before_at then
		speed = math.sqrt((at.x - before.x) ^ 2 + (at.y - before.y) ^ 2 + (at.z - before.z) ^ 2) / (t - before_at)
	end
	before, before_at = { x = at.x, y = at.y, z = at.z }, t
	local rows = {
		{ "x y z", string.format("%.2f  %.2f  %.2f", at.x, at.y, at.z) },
		{ "heading", string.format("%.0f°", p.heading or 0) },
		{ "speed", string.format("%.1f m/s  %.0f km/h", speed, speed * 3.6) },
	}
	local model = type(car) == "table" and type(car.model) == "function" and car.model()
	if model then
		local health = type(car.health) == "function" and car.health()
		table.insert(rows, { "vehicle", `{model}{health and string.format("  %d%%", math.floor((health.body or 0) * 100 + 0.5)) or ""}` })
	end
	for _, row in { { "hand", s.hand }, { "work", s.job }, { "place", s.place }, { "near", s.near }, { "zone", s.zone } } do
		if row[2] ~= nil then
			table.insert(rows, { row[1], tostring(row[2]) })
		end
	end
	local server = {
		{ "players", tostring(s.players or "?") }, { "ping", s.ping and `{s.ping} ms` or "?" }, { "late", s.lag and `{s.lag} ms` or "?", (s.lag or 0) > 150 },
		{ "fps", tostring(fps), fps > 0 and fps < 30 }, { "errors", tostring(s.errors or "?"), (s.errors or 0) > 0 },
	}
	send({ rows = rows, server = server })
end)

net.on("xel_dev:play", function(dict, clip, how)
	if not has_anim or type(dict) ~= "string" or type(clip) ~= "string" or type(how) ~= "table" then
		return net.emit("xel_dev:played", "no anim.play")
	end
	local ok, why = pcall(anim.play, dict, clip, {
		mode = if how.once then "once" else "loop",
		duration = tonumber(how.ms),
		prop = how.model and { model = how.model, bone = how.bone } or nil,
	})
	if not ok then
		return net.emit("xel_dev:played", tostring(why))
	end
	-- It is loaded first, and dropped after a few seconds when the game has no such clip.
	local tries = 0
	local function look()
		tries += 1
		local state = if type(anim.is) == "function" then anim.is(dict, clip) else "playing"
		if state == "playing" then
			net.emit("xel_dev:played")
		elseif state == "asked" and tries < 34 then
			set_timeout(100, look)
		elseif tries < 4 then
			set_timeout(100, look)
		else
			net.emit("xel_dev:played", if state == "asked" then "still loading" else "no such clip, or over already")
		end
	end
	set_timeout(60, look)
end)
net.on("xel_dev:stop", function()
	if has_anim then
		anim.stop()
	end
end)

if page and type(RegisterNUICallback) == "function" then
	RegisterNUICallback("ready", function(_, cb)
		cb({})
		send({ panel = shown() })
	end)
end
local function hello()
	net.emit("xel_dev:hello")
end
on("resource_started", hello)
net.on("xel:client:again:xel_dev", hello) -- the server half has started again, and this script hasn't (XEL.onStart, for those with the SDK)
