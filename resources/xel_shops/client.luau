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

net.on("xel_shops:showroom", function(at)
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

-- Reaching for the package is only a gesture. A missing clip can't undo a purchase.
net.on("xel_shops:take", function()
	if not shown and type(anim) == "table" and type(anim.play) == "function" then
		pcall(anim.play, "scripted@businesses@bar@bartender@keep_busy@generic_actions_f@mini_fridge",
			"mini_fridge_shelf_inspect_ped_00", { mode = "once", duration = 2400, cancel_on_move = true })
	end
end)
