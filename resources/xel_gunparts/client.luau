-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What the server says is on a gun goes on it as the game's own workbench would do it: the part is put in the gun's kit, in
-- its place, and worn. Only where the platform can (`items.add_to`, `items.wear`).

if type(items) ~= "table" or type(items.add_to) ~= "function" or type(items.wear) ~= "function" or type(weapon) ~= "table" then
	return
end

local LOCKER = 0x7a2bba25 -- where the game keeps the guns one owns
local LOOK = 0.5 -- seconds between two looks at the hand

local function number(hex): number?
	return type(hex) == "string" and tonumber(hex, 16) or nil
end

local guns = {} -- the game's number for a gun -> { the number of a part that XEL may put on it = true }
for _, gun in Config.guns do
	local ours = {}
	for key, part in gun do
		if type(part) == "table" then
			ours[number(part[1])] = true
		end
	end
	guns[number(gun.hash)] = ours
end

-- The gun's kit, with what is in it, or nil: the game books a new gun a moment after it is in the hand.
local function kit_of(hash: number)
	local rows = items.list(0) or {}
	local locker, gun, kit = nil, nil, nil
	for _, r in rows do
		if number(r.item) == LOCKER then
			locker = r.id
		end
	end
	for _, r in rows do
		if locker and r.parent == locker and number(r.item) == hash then
			gun = r.id
		end
	end
	for _, r in rows do
		if gun and r.parent == gun and r.worn then
			kit = r.id
		end
	end
	if not kit then
		return nil
	end
	local inside = {}
	for _, r in rows do
		if r.parent == kit then
			table.insert(inside, r)
		end
	end
	return kit, inside
end

local function find(inside, part: number)
	for _, r in inside or {} do
		if number(r.item) == part then
			return r
		end
	end
	return nil
end

-- Waits. Whether the gun is as `want` says: { { part, place }, ... }.
local function dress(hash: number, want): boolean
	local ours = guns[hash]
	local kit, inside = kit_of(hash)
	if not kit then
		return false
	end
	local wanted, right = {}, true
	for _, w in want do
		wanted[number(w[1])] = w
	end
	-- Off first: a place holds one part. What the game had there comes back.
	for _, r in inside do
		local part = number(r.item)
		if ours[part] and not wanted[part] then
			items.wear(r.id, false, r.slot)
			items.remove(r.id)
			for _, other in inside do
				if other.slot == r.slot and not ours[number(other.item)] and not other.worn then
					items.wear(other.id, true, other.slot)
					break
				end
			end
			XEL.wait(300)
		end
	end
	for part, w in wanted do
		local r = find(inside, part)
		if not r then
			items.add_to(w[1], kit, w[2])
			for _ = 1, 10 do
				XEL.wait(150)
				local _, there = kit_of(hash)
				r = find(there, part)
				if r then
					break
				end
			end
		end
		if r and not r.worn then
			items.wear(r.id, true, r.slot)
			XEL.wait(400)
			local _, there = kit_of(hash)
			r = find(there, part)
		end
		right = right and r ~= nil and r.worn == true
	end
	return right
end

local held = nil -- the gun in the hand
local working = false

local function see()
	local hash = held
	if working or not hash then
		return
	end
	working = true
	XEL.thread(function()
		-- The game may still be putting the gun together: asked again a few times.
		for _ = 1, 4 do
			local ok, list = pcall(XEL.callback, "parts", string.format("%08x", hash))
			if held ~= hash then
				break
			end
			local called, right = false, false
			if ok and type(list) == "table" then
				called, right = pcall(dress, hash, list)
			end
			if called and right then
				break
			end
			XEL.wait(1500)
		end
		working = false
	end)
end

XEL.on("playerLoaded", function()
	held = nil
	net.emit("xel_gunparts:able", true)
end)

-- The server wrote on the gun in this hand.
net.on("xel_gunparts:again", function()
	XEL.thread(function()
		for _ = 1, 40 do
			if not working then
				break
			end
			XEL.wait(200)
		end
		see()
	end)
end)

XEL.thread(function()
	while true do
		XEL.wait(LOOK * 1000)
		local hash = XEL.player and number(weapon.current()) or nil
		if hash and not guns[hash] then
			hash = nil
		end
		if hash ~= held and not working then
			held = hash
			see()
		end
	end
end)
