-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The view of the showroom: a camera that goes slowly round the vehicle the server shows.

local FAR, UP, FOV = 6.4, 1.5, 48 -- metres from the middle of the vehicle, metres above it, degrees
local TURN = 14 -- degrees a second
local shown = nil -- {x, y, z, heading, since}

local able = type(camera) == "table" and type(camera.set) == "function" and type(camera.clear) == "function"

local function put()
	local s = shown
	-- From the front, a little to the side, then round.
	local a = math.rad(s.heading + 35 + (now() - s.since) * TURN)
	camera.set(
		{ x = s.x - math.sin(a) * FAR, y = s.y + math.cos(a) * FAR, z = s.z + UP },
		{ x = s.x, y = s.y, z = s.z + 0.5 }, FOV)
end

-- The models of the vehicles they may look at next, loaded before they are asked for. The platform lets go of all of them
-- or none: past MOST it starts again with those around.
local MOST = 24
local held, count = {}, 0
local can_load = type(props) == "table" and type(props.preload) == "function"

local function let_go()
	if count > 0 then
		pcall(props.preload)
		held, count = {}, 0
	end
end

net.on("xel_shops:soon", function(models)
	if not can_load or type(models) ~= "table" then
		return
	end
	if count + #models > MOST then
		let_go()
	end
	for _, model in models do
		if type(model) == "string" and not held[model] and pcall(props.preload, model) then
			held[model] = true
			count += 1
		end
	end
end)

net.on("xel_shops:showroom", function(at)
	if type(at) ~= "table" then
		let_go()
	end
	if not able then
		return
	elseif type(at) ~= "table" then
		if shown then
			shown = nil
			camera.clear(300)
		end
		return
	end
	-- From one vehicle to the next the camera goes on from where it is.
	shown = { x = at.x, y = at.y, z = at.z, heading = at.heading or 0, since = shown and shown.since or now() }
	put()
end)

on("tick", function()
	if shown then
		put()
	end
end)

-- The markers and the words of the screen give way while they look.
set_interval(500, function()
	if shown and type(call) == "function" then
		call("xel_core", "clearScreen", "xel_shops", true)
	end
end)
