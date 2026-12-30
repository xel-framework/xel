-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- At a gun shop of the game's (server/counter.luau): what this server doesn't sell them isn't shown, the rest has its
-- prices, and a gun bought is told to the server. The game puts it in a locker of its own, where it stays as "owned" for as long as it is in XEL's pockets.

local able = type(items) == "table" and type(items.list) == "function" and type(items.remove) == "function"
local hides = type(shop) == "table" and type(shop.hide) == "function"
local tags = type(shop) == "table" and type(shop.price) == "function"
local GUNS = "7a78c04d" -- the slot of every gun in the locker
local BARE = tonumber("5595784f", 16) -- the empty hands have a place there too

local near = false
local theirs = {} -- the guns in XEL's pockets, by number
local seen = {} -- the places in the locker that were there before, or were told

-- A place in the locker -> the gun in it.
local function locker()
	local list = {}
	for _, row in able and items.list(0) or {} do
		local gun = row.slot == GUNS and tonumber(row.item, 16)
		if gun and gun ~= BARE and row.id then
			list[row.id] = gun
		end
	end
	return list
end

-- What isn't in the pockets leaves the locker: it can be bought again.
local function tidy()
	for id, gun in locker() do
		if not theirs[gun] then
			items.remove(id)
		end
	end
end

-- This server's prices in the game's shop while one is near; elsewhere, and for the other guns, the game's own. A page of the
-- shop that is open already goes on showing and selling what is hidden from then on (seen in the game, 2026-12-30): nobody
-- has what that costs, so the game itself refuses it.
local BEYOND = 1000000000
local priced = {}
local function tag(prices)
	local was = priced
	priced = {}
	for hash, price in prices do
		if type(hash) == "string" and XEL.int(price, 0, 1000000000) then
			local called, set = pcall(shop.price, hash, price)
			priced[hash] = called and set or nil
		end
	end
	for hash in was do
		if not priced[hash] then
			pcall(shop.price, hash, nil)
		end
	end
end

net.on("xel:counter", function(here, off, guns, prices, once)
	local were = theirs
	theirs = {}
	for _, hash in type(guns) == "table" and guns or {} do
		theirs[tonumber(hash, 16) or 0] = true
	end
	off = here == true and type(off) == "table" and table.clone(off) or {}
	-- One they have and couldn't have twice: "owned" in the shop only if it is in the locker. XEL's own guns aren't, and it
	-- would be sold again (seen in the game, 2026-12-30).
	local owned = {}
	for _, gun in if here == true then locker() else {} do
		owned[gun] = true
	end
	for _, hash in here == true and type(once) == "table" and once or {} do
		if not owned[tonumber(hash, 16) or 0] then
			table.insert(off, hash)
		end
	end
	if hides then
		pcall(shop.hide, off)
	end
	if tags then
		local all = here == true and type(prices) == "table" and table.clone(prices) or {}
		for _, hash in off do
			all[hash] = BEYOND
		end
		tag(all)
	end
	if not able then
		return
	end
	if (here == true) == near then
		-- Dropped, given or put in the bag while they stand here: it can be bought again, where the platform's `items.remove`
		-- takes a gun out (on the build of 2026-12-30 it says so and doesn't: it stays "owned" there). One that was never in
		-- the pockets is a gun they just bought, which the server is looking at.
		for id, gun in if near then locker() else {} do
			if were[gun] and not theirs[gun] then
				items.remove(id)
			end
		end
		return
	end
	near = here == true
	if near then
		net.emit("xel:counter:reads")
		seen = {}
		for id in locker() do
			seen[id] = true
		end
	end
	tidy()
end)

-- Not bought after all: the money went back, or none was paid.
net.on("xel:counter:drop", function(gun)
	for id, there in locker() do
		if there == gun and not theirs[gun] then
			items.remove(id)
		end
	end
end)

set_interval(500, function()
	if not near or not able then
		return
	end
	for id, gun in locker() do
		if not seen[id] then
			seen[id] = true
			net.emit("xel:counter:new", gun)
		end
	end
end)
