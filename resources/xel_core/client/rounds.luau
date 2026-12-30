-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The rounds of the gun in the hand: put in as the server says, and counted for it as they go.

local can = type(ammo) == "table" and type(ammo.count) == "function" and type(ammo.fill) == "function"
local exact = can and type(ammo.set) == "function" -- The platform after p11.201: fewer, too
local counting = {} -- the guns the server asked about: number -> how many were last told

local function held(): number?
	local hash = type(weapon) == "table" and type(weapon.current) == "function" and weapon.current()
	return hash and tonumber(hash, 16) or nil
end

local function count(): (number?, number?)
	if not can then
		return nil
	end
	local called, have, most = pcall(ammo.count)
	if called then
		return have, most
	end
	return nil
end

-- `n`: so many in all from now on; false: as it is. Then what is left is told as it changes.
net.on("xel:rounds:count", function(hash, n)
	local gun = type(hash) == "string" and tonumber(hash, 16)
	if not gun or not can then
		return
	end
	XEL.thread(function()
		for _ = 1, 20 do
			if held() == gun then
				break
			end
			XEL.wait(100)
		end
		local have, most = count()
		if held() ~= gun or not have or not most then
			return
		end
		if type(n) == "number" then
			n = math.clamp(math.floor(n), 0, most)
			if exact then
				pcall(ammo.set, n)
			elseif n > have then
				pcall(ammo.fill, n)
			end
			XEL.wait(500) -- the game takes a moment
			-- And may add some of its own to a weapon it has just given (seen once: 4 grenades for 2).
			local after = count()
			if exact and held() == gun and after and after > n then
				pcall(ammo.set, n)
			end
		end
		counting[gun] = counting[gun] or -1
	end)
end)

-- A throwable, before it goes in the hand: its rounds first. One their game doesn't have yet is given now: its rounds go in
-- as it comes, and the server hears it once the platform is done with the first request (3 s at most).
local asked = 0
net.on("xel:rounds:stock", function(hash, n)
	if type(hash) ~= "string" or type(n) ~= "number" or not can then
		return
	end
	asked += 1
	local mine, began = asked, now()
	local function put(): boolean
		local called, have = pcall(ammo.count, hash)
		if not called or type(have) ~= "number" then
			return false
		end
		if have < n then
			pcall(if exact then ammo.set else ammo.fill, n, hash)
		end
		return true
	end
	local carried = put()
	net.emit("xel:rounds:stocked", hash)
	if carried then
		return
	end
	XEL.thread(function()
		local gun, done = tonumber(hash, 16), false
		while mine == asked and now() - began < 3.3 do
			XEL.wait(100)
			done = done or put()
			if held() == gun then
				return
			end
		end
		if mine == asked and done then
			net.emit("xel:rounds:stocked", hash)
		end
	end)
end)

net.on("xel:rounds:forget", function()
	counting = {}
end)

net.on("xel:rounds:ask", function(id)
	local have, most = count()
	net.emit("xel:rounds:have", id, have or false, most or false)
end)

set_interval(1500, function()
	local gun = held()
	local last = gun and counting[gun]
	if not last then
		return
	end
	local n, most = count()
	if n and n ~= last then
		counting[gun] = n
		net.emit("xel:rounds:left", string.format("%08x", gun), n, most)
	end
end)
