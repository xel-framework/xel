-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Shows the next check point, sits them in the test vehicle, and says when it takes a knock. The rest is
-- decided by the server, from where it sees them.

local can_map = type(map) == "table" and type(map.marks) == "function"
local can_mark = type(marker) == "table" and type(marker.set) == "function" and type(marker.clear) == "function"
local dent, body = nil, nil -- how much lost at once is a knock; the body a moment ago

local function show(spot)
	if can_mark then
		marker.clear("check")
		if spot then
			-- Where someone stood: the ground is a metre lower.
			pcall(marker.set, "check", { x = spot.x, y = spot.y, z = spot.z - 0.95, scale = 5 })
		end
	end
	if can_map then
		local cut = spot and utf8.offset(spot.label, 33) -- 32 characters at most
		pcall(map.marks, spot and { { x = spot.x, y = spot.y, z = spot.z, kind = "next", label = spot.label:sub(1, cut and cut - 1 or -1) } } or {})
	end
end

net.on("xel_school:spot", function(spot)
	show(type(spot) == "table" and spot or nil)
end)

-- A test begins (the vehicle, what counts as a knock) or ends (nothing).
net.on("xel_school:test", function(object, limit)
	dent, body = tonumber(limit), nil
	if not object then
		dent = nil
		return show(nil)
	end
	if type(seat) == "table" and type(seat.put) == "function" then
		pcall(seat.put, object, -1, 20)
	end
end)

-- The test is over and the vehicle goes: out of it first, the game's own way.
net.on("xel_school:out", function()
	if type(seat) == "table" and type(seat.leave) == "function" then
		pcall(seat.leave)
	end
end)

set_interval(1000, function()
	if not dent or type(car) ~= "table" or type(car.health) ~= "function" then
		return
	end
	local state = car.health()
	if state and body and body - state.body >= dent then
		net.emit("xel_school:knock")
	end
	body = state and state.body or nil
end)

-- The tablet of the theory test. It shows what comes and says which answer was pressed: what is right is not
-- known here before that.
local can_page = type(SendNUIMessage) == "function" and type(SetNuiFocus) == "function"
local open = false
local function put_down()
	if open then
		open = false
		SetNuiFocus(false, false)
	end
	if can_page then
		SendNUIMessage({ close = true })
	end
end

net.on("xel_school:tablet", function(message)
	if not can_page then
		return
	elseif type(message) ~= "table" then
		return put_down()
	end
	SendNUIMessage(message)
	if not open then
		open = true
		SetNuiFocus(true, true)
	end
end)

if can_page then
	RegisterNUICallback("answer", function(d, cb)
		cb({ ok = true })
		net.emit("xel_school:answer", type(d) == "table" and d.id, type(d) == "table" and d.at)
	end)
	RegisterNUICallback("leave", function(_, cb)
		cb({ ok = true })
		put_down()
		net.emit("xel_school:leave")
	end)
	-- Only with a page that really runs: without one the questions come as menus.
	RegisterNUICallback("ready", function(_, cb)
		cb({ ok = true })
		net.emit("xel_school:page")
	end)
	on("resource_stopping", function()
		if open then
			SetNuiFocus(false, false)
		end
	end)
	-- A controller, on a build that says its buttons: the game doesn't get them meanwhile.
	local PAD = { "a", "b", "up", "down", "left", "right" }
	on("tick", function()
		if open and type(input) == "table" and type(input.pad_pressed) == "function" then
			for _, name in PAD do
				if input.pad_pressed(name) then
					SendNUIMessage({ pad = name })
				end
			end
		end
	end)
	local kept = false
	set_interval(100, function()
		if kept ~= open and type(input) == "table" and type(input.hide_pad) == "function" then
			kept = open
			for _, name in PAD do
				pcall(input.hide_pad, name, kept)
			end
		end
	end)
	-- Lost to the console or to another window while they answer.
	set_interval(700, function()
		if open and type(IsNuiFocused) == "function" and not IsNuiFocused() and not (type(input.overlay_busy) == "function" and input.overlay_busy()) then
			SetNuiFocus(true, true)
		end
	end)
end

XEL.on("playerUnloaded", function()
	put_down()
	dent = nil
	show(nil)
end)

XEL.onStart(function()
	net.emit("xel_school:hello", can_map or can_mark)
	if can_page then
		SendNUIMessage({ close = true }) -- makes the page
	end
end)
