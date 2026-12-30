-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The rounds of the gun in the hand: put in as the server says, and counted for it as they go.

local can = type(ammo) == "table" and type(ammo.count) == "function" and type(ammo.fill) == "function"
local exact = can and type(ammo.set) == "function" -- The platform after p11.201: fewer, too
local counting = {} -- the guns the server asked about: number -> how many were last told
local thrown = {} -- those of them one throws: number -> hash, as the server wrote it
local told_at = -10 -- when the server last heard a count: it takes one each half second, and the next would be lost
-- Where the server keeps rounds of the game's own out (`weapons.groundRounds`), it numbers what it asks: the last number done
-- here goes with each count, so that one read before it isn't taken for one read after.
local heard: number? = nil
local settling = 0 -- requests the game is still busy with: a count read now may be from before
local before = nil -- the last look at the gun in the hand: {gun, n}
local owed = nil -- the same for one put away right after a shot: still to be told
local latest = {} -- gun -> the number of its last request: an older one still waiting has nothing to say any more

local function held(): number?
	local hash = type(weapon) == "table" and type(weapon.current) == "function" and weapon.current()
	return hash and tonumber(hash, 16) or nil
end

local function count(hash: string?): (number?, number?)
	if not can then
		return nil
	end
	local called, have, most = nil, nil, nil
	if hash then
		called, have, most = pcall(ammo.count, hash)
	else
		called, have, most = pcall(ammo.count)
	end
	if called then
		return have, most
	end
	return nil
end

-- The numbered way. One that is carried and not in the hand is set as well.
local function numbered(gun: number, hash: string, n, seq: number, least: boolean, turn: number)
	for _ = 1, 20 do
		if held() == gun or count(hash) then
			break
		end
		XEL.wait(100)
	end
	local have, most = count(hash)
	heard = math.max(heard or 0, seq)
	if latest[gun] ~= turn or not have or not most then
		counting[gun] = -1
		return
	end
	local last = -1
	if type(n) == "number" then
		n = math.clamp(math.floor(n), 0, most)
		before, owed = nil, nil
		if n ~= have and not (least and have > n) then
			settling += 1
			local called, took = pcall(ammo.set, n, hash)
			XEL.wait(500) -- the game takes a moment
			settling -= 1
			if not called or not took then
				last = count(hash) or -1 -- it won't: said when it changes, not over and over
			end
		end
	end
	counting[gun] = last
end

-- `n`: so many in all from now on; false: as it is. Then what is left is told as it changes. `throws`: a throwable. `seq`: its
-- number, see `heard`. `least`: more than `n` may stay, the server hears of it.
net.on("xel:rounds:count", function(hash, n, throws, seq, least)
	local gun = type(hash) == "string" and tonumber(hash, 16)
	if not gun or not can then
		return
	end
	local turn = (latest[gun] or 0) + 1
	latest[gun] = turn
	thrown[gun] = throws == true and hash or nil
	if exact and type(seq) == "number" and not throws then
		XEL.thread(numbered, gun, hash, n, seq, least == true, turn)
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
		if latest[gun] ~= turn or held() ~= gun or not have or not most then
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
			if exact and latest[gun] == turn and held() == gun and after and after > n then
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

-- The last throwable leaves the hand as it is thrown, and there is nothing left to count: seen here instead. One that is
-- only put away is still carried.
local missing = {} -- gun -> how many looks in a row it was nowhere
local function gone(gun: number): boolean
	if type(weapon) ~= "table" or type(weapon.carried) ~= "function" or Body.down or held() == gun then
		return false
	end
	local called, list = pcall(weapon.carried)
	local read, have = pcall(ammo.count, thrown[gun])
	if not called or type(list) ~= "table" or not read or have ~= nil then
		return false
	end
	for _, hash in list do
		if tonumber(hash, 16) == gun then
			return false
		end
	end
	return true
end

net.on("xel:rounds:forget", function()
	counting, missing, before, owed = {}, {}, nil, nil
end)

-- The server wants to hear all of it once more: a payment came, or didn't.
net.on("xel:rounds:again", function()
	for gun in counting do
		if not thrown[gun] then
			counting[gun] = -1
		end
	end
end)

net.on("xel:rounds:ask", function(id)
	local have, most = count()
	net.emit("xel:rounds:have", id, have or false, most or false)
end)

local function tell(hash: string, n: number, most: number?)
	told_at = now()
	if heard and not thrown[tonumber(hash, 16)] then
		local low = before and before.n < n and before.n or nil
		before = nil
		net.emit("xel:rounds:left", hash, n, most or false, heard, low)
	else
		net.emit("xel:rounds:left", hash, n, most)
	end
end

-- More of them all at once: told without waiting for the look below, with how many there were just before.
set_interval(250, function()
	local gun = heard and settling == 0 and held()
	local n, most = nil, nil
	if gun and counting[gun] and not thrown[gun] then
		n, most = count()
	end
	if before and before.gun ~= gun and before.n < (counting[before.gun] or 0) then
		owed = before
	end
	if owed and owed.gun == gun then
		owed = nil -- in the hand again: counted there
	elseif owed and settling == 0 and now() - told_at >= 0.6 then
		local last = owed
		before, owed = nil, nil
		counting[last.gun] = last.n
		tell(string.format("%08x", last.gun), last.n)
	end
	if not n then
		before = nil
	elseif not before or before.gun ~= gun or n < before.n then
		before = { gun = gun, n = n }
	elseif n > before.n and now() - told_at >= 0.6 then
		counting[gun] = n
		tell(string.format("%08x", gun), n, most)
	end
end)

-- Before things change places: what was thrown a moment ago is told first, or it would still be there to be put away.
Rounds = {}
function Rounds.tell()
	if now() - told_at < 0.6 then
		return
	end
	for gun, hash in thrown do
		local last = counting[gun]
		if last and last > 0 then
			local n, most = nil, nil
			if held() == gun then
				n, most = count()
			elseif gone(gun) then
				n = 0
			end
			if n and n < last then
				missing[gun], counting[gun] = nil, if n > 0 then n else nil
				return tell(hash, n, most)
			end
		end
	end
end

set_interval(1500, function()
	if now() - told_at < 0.6 then
		return -- at the next look
	end
	for gun, last in counting do
		if thrown[gun] and last > 0 then
			missing[gun] = if gone(gun) then (missing[gun] or 0) + 1 else nil
			if missing[gun] == 2 then
				missing[gun], counting[gun] = nil, nil
				return tell(thrown[gun], 0)
			end
		end
	end
	local gun = held()
	local last = gun and counting[gun]
	if not last or (settling > 0 and not thrown[gun]) then
		return
	end
	local n, most = count()
	if n and n ~= last then
		counting[gun] = n
		tell(string.format("%08x", gun), n, most)
	end
end)
