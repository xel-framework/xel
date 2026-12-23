-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Stands somebody before the wall, holds the camera, and says when they are there. The player is out of sight meanwhile.
local QUIET = 240 -- seconds without an order after which the player gets their game back

local busy, heard, held = 0, 0, false

local function screen(on)
	pcall(call, "xel_core", "clearScreen", "xel_photos", on)
end
local function let_go()
	if held then
		held = false
		peds.clear()
		camera.clear(300)
		ped.hide(false)
		screen(false)
	end
end
local function tell(id, state, note)
	net.emit("xel_photos:state", id, state, note)
end

net.on("xel_photos:do", function(o)
	busy, heard = o.id, now()
	if o.finish then
		let_go()
		return tell(o.id, "finished")
	end
	XEL.thread(function()
		held = true
		ped.hide(true)
		screen(true)
		local at = { x = o.base.x, y = o.base.y, z = o.base.z + 1 } -- somebody's middle is a metre over the floor
		local there = function(p)
			return { x = at.x + p[1], y = at.y + p[2], z = at.z + p[3] }
		end
		camera.set(there(o.camera.from), there(o.camera.to), o.camera.fov, 0)
		if not o.pieces then
			peds.clear()
			XEL.wait(o.settle or 1500)
			return busy == o.id and tell(o.id, "ready")
		end
		local list = { { x = at.x, y = at.y, z = at.z, heading = o.heading, model = o.model, pieces = o.pieces } }
		-- Some pieces the game only has while somebody who wears them is there: under the floor, and a moment before.
		local beside, whole = {}, nil
		for i, model in type(o.near) == "table" and o.near or {} do
			beside[i] = { x = at.x + i, y = at.y, z = at.z - 15, model = model }
			table.insert(list, beside[i])
		end
		local began = now()
		while #beside > 0 and busy == o.id and now() - began < 20 and not (whole and now() - whole > 4) do
			peds.place(beside)
			XEL.wait(100)
			local all = true
			for _, state in peds.states() do
				all = all and state == "here"
			end
			whole = all and (whole or now()) or nil
		end
		local since = now()
		while busy == o.id and not peds.place(list) do
			if now() - since > 10 then
				return tell(o.id, "failed", "not placed")
			end
			XEL.wait(50)
		end
		-- What they do meanwhile, as soon as the platform lets them: {dictionary, clip}, or the name of an act.
		if type(o.does) == "table" then
			peds.play(1, o.does[1], o.does[2], { mode = "loop" })
		elseif o.does then
			peds.act(1, o.does)
		end
		while busy == o.id do
			XEL.wait(50)
			local states, missing = peds.states()
			if states[1] == "here" then
				return tell(o.id, "ready")
			elseif states[1] == "failed" and missing[1] or now() - since > 20 then
				return tell(o.id, "failed", missing[1] and "no piece " .. table.concat(missing[1], " ") or tostring(states[1]))
			end
		end
	end)
end)
set_interval(1000, function()
	if held and now() - heard > QUIET then
		let_go()
	elseif held then
		screen(true)
	end
end)
on("resource_stopping", let_go)

XEL.thread(function()
	while not XEL.isLoaded() do
		XEL.wait(500)
	end
	XEL.wait(1500)
	net.emit("xel_photos:hello")
end)
