-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Passes the orders of xel_photos_files on to one player's game, and what that answers back. Only a file on this
-- computer gives orders: no command and no player can. The weather and the time are as they were again at the end.
local QUIET = 240 -- seconds without an order after which everything is given back

local who, last, base, fixed, before, heard = nil, 0, nil, nil, nil, 0
local object = nil -- the bag behind somebody

local function say(t)
	emit("xel_photos:say", json.encode(t))
end

local function restore()
	fixed, base, object = nil, nil, nil
	prop.clear()
	local b = before or store.get("before")
	if not b then
		return
	end
	before = nil
	store.set("before", nil)
	world.set_weather(b.cycle and "cycle" or b.weather or "cycle", true)
	world.set_time(string.format("%02d:%02d", b.hour, b.minute))
	print("photos: the weather and the time are back")
end
restore() -- the server stopped halfway the last time
say({ id = 0, state = "up" })

net.on("xel_photos:hello", function(source)
	if not who then
		who = source
		print("photos: ready. Leave the game alone while pictures are taken.")
		say({ id = 0, state = "hello" })
	end
end)
net.on("xel_photos:state", function(source, id, state, note)
	if source == who and type(id) == "number" and type(state) == "string" then
		say({ id = id, state = state:sub(1, 20), note = type(note) == "string" and note:sub(1, 600) or nil })
	end
end)

on("xel_photos:order", function(text)
	local ok, o = pcall(json.decode, text or "")
	if not ok or type(o) ~= "table" or type(o.id) ~= "number" or o.id == last then
		return
	end
	last, heard = o.id, now()
	local p = who and player(who)
	if not p or not p.pos then
		return say({ id = o.id, state = "nobody" })
	end
	if o.finish then
		restore()
	elseif #players() > 1 then
		-- Everybody would get the weather and the time of the pictures, and see the wall in the sky.
		return say({ id = o.id, state = "company" })
	else
		if not before then
			local w = world.get()
			before = { hour = w.hour, minute = w.minute, weather = w.weather, cycle = w.cycle }
			store.set("before", before)
			world.set_weather(o.weather, true)
		end
		if not base then
			-- High above where the player is: nothing of the city in the picture, and nobody to walk into it.
			base, fixed = { x = p.pos.x, y = p.pos.y, z = p.pos.z + 80 }, o.time
			world.set_time(fixed)
			local done, why = pcall(prop.place, { model = "xel_photos_wall", x = base.x, y = base.y, z = base.z, heading = 0, distance = 400 })
			if not done then
				return say({ id = o.id, state = "failed", note = tostring(why) })
			end
		end
		if object then
			prop.remove(object)
			object = nil
		end
		if type(o.object) == "table" then
			local b = o.object
			local done, id = pcall(prop.place, { model = "0x" .. tostring(b.model), x = base.x + b.x, y = base.y + b.y, z = base.z + 1 + b.z, rx = b.rx, ry = b.ry, rz = b.rz, solid = false, distance = 400 })
			if not done then
				return say({ id = o.id, state = "failed", note = tostring(id) })
			end
			object = id
		end
		o.base = base
	end
	net.emit(who, "xel_photos:do", o)
end)
-- The light stays the same from the first picture to the last.
set_interval(20000, function()
	if fixed and now() - heard > QUIET then
		restore()
	elseif fixed then
		world.set_time(fixed)
	end
end)
on("player_left", function(p)
	if p.id == who then
		who = nil
		restore()
		say({ id = last, state = "left" })
	end
end)
on("resource_stopping", restore)
