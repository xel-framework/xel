-- Weapons are items. Using one puts it in the player's hand through the platform's
-- own `weapons` resource (the only one players' games take a weapon from). One that
-- leaves their pockets is taken back, where the platform can (after build 192). The
-- game hands weapons out itself too, and a player's game can't be trusted: so the
-- server decides what a weapon can do, and a hit with one that isn't in the
-- attacker's pockets is cancelled.

local Weapons = {}
Core.weapons = Weapons

local by_number = {} -- weapon hash as a number -> its name
local BARE = tonumber("5595784f", 16) -- empty hands, as the game says them

-- With `weapons.wheel`, every weapon in the pockets is in the game's weapon wheel, and nothing else is.
local function wheel(): boolean
	return Config.weapons.wheel == true
end

local function is_melee(weapon: any): boolean
	local w = weapon and Config.weaponHashes[weapon]
	return w ~= nil and w.melee == true
end

-- FasterMP after p11.201 (traidy2222/FasterMP#1149) gives a weapon without putting it in the hand, and empties a
-- hand, when both the server (`select_weapon`) and the player's game (`weapon_ways`, said in its hello) have it.
function Weapons.ways(source: number): boolean
	local s = Core.sessions[source]
	return type(select_weapon) == "function" and s ~= nil and s.ways == true
end

function Weapons.load()
	for name, w in Config.weaponHashes do
		by_number[tonumber(w.hash, 16)] = name
	end
end

-- Runs on every hit, so it only walks the attacker's own pockets.
local function owns(c, weapon: string): boolean
	for _, item in c.inventory.items do
		local def = Core.shared.items[item.name]
		if def and def.weapon == weapon then
			return true
		end
	end
	return false
end

local function platform_ready(): boolean
	for _, c in commands() do
		if c.resource == "weapons" then
			return true
		end
	end
	return false
end

-- Puts a weapon in a player's hand. Their game says on screen how it went.
function Weapons.equip(source: number, weapon: string)
	local w = Config.weaponHashes[weapon]
	if not w then
		return nil, "unknown_weapon"
	end
	if not platform_ready() then
		print("weapons: the platform's `weapons` resource isn't running: start it, or weapons can't be used")
		return nil, "weapons_off"
	end
	local p = player(source)
	if p and type(p.car) == "table" then
		return nil, "not_in_car"
	end
	-- A thrown one leaves the pockets as it is used: it still counts for a while.
	if w.thrown then
		local s = Core.sessions[source]
		if s then
			s.thrown = s.thrown or {}
			s.thrown[weapon] = now() + 120
		end
	end
	local queue = Weapons.filling(source)
	if queue then
		queue.last = weapon -- their wheel is being filled, one weapon after the other: this one stays in the hand
	elseif wheel() and Weapons.letGoMelee(source, weapon) then
		-- A bat in the hand would fall to the ground as this one comes: it goes back to the pockets first.
		set_timeout(800, function()
			if Core.sessions[source] then
				net.emit(source, "weapons:apply", w.hash)
			end
		end)
	else
		net.emit(source, "weapons:apply", w.hash)
	end
	-- Remembered, so that it is taken back when its item leaves the pockets or the character leaves.
	local s = Core.sessions[source]
	if s and s.character and not w.thrown then
		local drawn = s.character.metadata.weapons
		drawn = type(drawn) == "table" and table.clone(drawn) or {}
		if not drawn[weapon] then
			drawn[weapon] = true
			Core.characters.setMeta(s.character, "weapons", drawn)
			Core.inventory.refresh(s.character.inventory)
		end
	end
	return true
end

-- Whether the game has been given this weapon for them.
function Weapons.drawn(c, weapon: any): boolean
	local drawn = c and c.metadata.weapons
	return type(drawn) == "table" and drawn[weapon] == true
end

-- Whether it is in their hand now, as their game says: used again, it is put away.
function Weapons.held(c, weapon: any): boolean
	local w = Config.weaponHashes[weapon]
	local p = c and c.source and player(c.source)
	return w ~= nil and Weapons.drawn(c, weapon) and p ~= nil and type(p.weapon) == "string" and tonumber(p.weapon, 16) == tonumber(w.hash, 16)
end

-- Whether the page marks it as drawn: what is in the hand, where the wheel has all of them.
function Weapons.out(c, weapon: any): boolean
	if wheel() then
		return Weapons.held(c, weapon)
	end
	return Weapons.drawn(c, weapon)
end

local function take_back(source: number, list)
	local hashes = {}
	local s = Core.sessions[source]
	for weapon in list do
		local w = Config.weaponHashes[weapon]
		if w then
			table.insert(hashes, w.hash)
			if s and not w.thrown then
				s.left = s.left or {}
				s.left[weapon] = now() -- it may still be in the wheel: see `strays`
			end
		end
	end
	if #hashes > 0 then
		net.emit(source, "xel:body:disarm", hashes)
	end
end

-- Their pockets changed: the weapons taken out that aren't in them any more.
function Weapons.check(c)
	local drawn = c.metadata.weapons
	if c.source and wheel() then
		Weapons.fill(c.source)
	end
	if type(drawn) ~= "table" or not c.source then
		return
	end
	local kept, gone = {}, {}
	for weapon in drawn do
		local list = owns(c, weapon) and kept or gone
		list[weapon] = true
	end
	if next(gone) then
		Core.characters.setMeta(c, "weapons", kept)
		take_back(c.source, gone)
	end
end

---------------------------------------------------------------------------
-- The weapon wheel
---------------------------------------------------------------------------

-- The platform puts a weapon in the wheel only by putting it in the hand, one at a time, and can't empty a hand. But taking
-- a weapon away does: a small one only leaves the hand and stays in the wheel, which is just what is needed. With no small
-- one of their own, a long one that they don't have comes, and goes again: that does leave the wheel.
-- A melee one never: the one in the hand, if it is one too, would fall to the ground (seen on build 196).
local SPARE = { "rifle" }

local filling = {} -- source -> {last = the weapon to end with}
function Weapons.filling(source: number)
	return filling[source]
end

local function mark(c, weapon: string, has: boolean)
	local drawn = c.metadata.weapons
	drawn = type(drawn) == "table" and table.clone(drawn) or {}
	drawn[weapon] = has or nil
	Core.characters.setMeta(c, "weapons", drawn)
end

local function in_hand(source: number): number?
	local p = player(source)
	return p and type(p.weapon) == "string" and tonumber(p.weapon, 16) or nil
end

local function number_of(weapon: string): number
	return tonumber(Config.weaponHashes[weapon].hash, 16)
end

-- Whether their game would take a weapon now.
local function able(source: number, c): boolean
	local s, p = Core.sessions[source], player(source)
	return s ~= nil and s.character == c and s.settled == true and not c.metadata.isDead and not c.metadata.cuffed
		and p ~= nil and type(p.car) ~= "table"
end

-- Waits. Into the hand, and whether their game says so.
local function hand_over(source: number, c, weapon: string): boolean
	if in_hand(source) == number_of(weapon) then
		return true
	end
	net.emit(source, "weapons:apply", Config.weaponHashes[weapon].hash)
	for _ = 1, 40 do
		XEL.wait(100)
		if not able(source, c) then
			return false
		elseif in_hand(source) == number_of(weapon) then
			return true
		end
	end
	return false
end

-- Waits. A small one out of the hand, and whether it went.
local function put_down(source: number, weapon: string): boolean
	net.emit(source, "xel:body:putaway", Config.weaponHashes[weapon].hash)
	for _ = 1, 20 do
		XEL.wait(100)
		if in_hand(source) ~= number_of(weapon) then
			return true
		end
	end
	return false
end

local function is_small(weapon: any): boolean
	local w = weapon and Config.weaponHashes[weapon]
	return w ~= nil and w.small == true
end

-- The melee weapon in their hand, if one is.
local function melee_held(source: number): string?
	local held = in_hand(source)
	local name = held and by_number[held]
	return is_melee(name) and name or nil
end

-- A melee weapon in the hand goes back to the pockets, the way it goes without the wheel: out of the hand, and not
-- dropped. Whether it did.
function Weapons.letGoMelee(source: number, unless: string?): boolean
	local s = Core.sessions[source]
	local c = s and s.character
	local name = melee_held(source)
	if not c or not name or name == unless then
		return false
	end
	if Weapons.drawn(c, name) then
		mark(c, name, false)
	end
	take_back(source, { [name] = true })
	return true
end

-- Waits. With FasterMP after p11.201: into the wheel without coming to the hand. Their game takes one request at a
-- time, and puts back what the hand held within 3 s.
local function give_only(source: number, weapon: string)
	net.emit(source, "weapons:apply", Config.weaponHashes[weapon].hash, nil, "give")
	XEL.wait(3200)
end

-- Waits. With FasterMP after p11.201: bare hands, and whether their game says so.
local function select_bare(source: number): boolean
	net.emit(source, "weapons:apply", "5595784f", nil, "select")
	for _ = 1, 30 do
		XEL.wait(100)
		if in_hand(source) == BARE then
			return true
		end
	end
	return false
end

-- Waits. Nothing in the hand, and the wheel as it was.
local function empty_hand(source: number, c)
	local held = in_hand(source)
	if held == BARE then
		return
	end
	local name = held and by_number[held]
	if is_melee(name) then
		-- Never a spare over it, nor bare hands: it would fall to the ground. Back to the pockets, as without the wheel.
		Weapons.letGoMelee(source)
		return
	end
	if Weapons.ways(source) and select_bare(source) then
		return
	end
	if name and is_small(name) and put_down(source, name) then
		return
	end
	for _, item in c.inventory.items do
		local def = Core.shared.items[item.name]
		local own = def and def.weapon
		if own and own ~= name and is_small(own) and Weapons.drawn(c, own) then
			if hand_over(source, c, own) then
				put_down(source, own)
			end
			return
		end
	end
	for _, weapon in SPARE do
		if not owns(c, weapon) and not is_melee(weapon) then
			hand_over(source, c, weapon)
			take_back(source, { [weapon] = true })
			return
		end
	end
end

-- Small ones last: the hand is easily emptied after one of those.
local function next_missing(c, refused): string?
	local later = nil
	for _, item in c.inventory.items do
		local def = Core.shared.items[item.name]
		local weapon = def and def.weapon
		local w = weapon and Config.weaponHashes[weapon]
		-- A melee one comes to the hand only when it is used: in the wheel it falls as soon as another is taken.
		if w and not w.thrown and not w.melee and not refused[weapon] and not Weapons.drawn(c, weapon) then
			if not w.small then
				return weapon
			end
			later = later or weapon
		end
	end
	return later
end

-- What is in their pockets and not in their wheel yet. One at a time, and what they held is in their hand again after.
function Weapons.fill(source: number)
	local s = Core.sessions[source]
	local c = s and s.character
	if filling[source] or not c or not s.settled or not next_missing(c, {}) then
		return
	elseif not platform_ready() then
		return
	end
	local queue = {}
	filling[source] = queue
	XEL.thread(function()
		local refused, before, gave, melee = {}, nil, false, nil
		local function still(): boolean
			local now_ = Core.sessions[source]
			return now_ ~= nil and now_.character == c
		end
		XEL.wait(300) -- several may come at once
		while still() do
			local weapon = next_missing(c, refused)
			if not weapon then
				break
			elseif not able(source, c) then
				XEL.wait(2000) -- in a car, down or cuffed: later
			elseif melee_held(source) then
				-- A bat in the hand would fall to the ground as the next one comes: back to the pockets, and in the
				-- hand again at the end.
				local m = melee_held(source)
				melee = melee or m
				Weapons.letGoMelee(source)
				for _ = 1, 20 do
					XEL.wait(100)
					if melee_held(source) ~= m then
						break
					end
				end
				if melee_held(source) == m then
					XEL.wait(2000)
				end
			elseif Weapons.ways(source) then
				mark(c, weapon, true) -- the hand stays as it is
				give_only(source, weapon)
			else
				if not gave then
					gave, before = true, in_hand(source)
				end
				mark(c, weapon, true)
				if not hand_over(source, c, weapon) and still() then
					if able(source, c) then
						refused[weapon] = true -- their game doesn't want it: not again until their pockets change
					end
					if not queue.last or queue.last ~= weapon then
						mark(c, weapon, false)
					end
				end
			end
		end
		if still() and able(source, c) then
			local last = queue.last or melee or (gave and before and by_number[before]) or nil
			if last and owns(c, last) and (Weapons.drawn(c, last) or is_melee(last)) then
				if is_melee(last) then
					mark(c, last, true)
				end
				hand_over(source, c, last)
			elseif gave then
				empty_hand(source, c)
			end
		end
		filling[source] = nil
		if still() then
			Core.inventory.refresh(c.inventory)
		end
	end)
end

-- A weapon that left their pockets may still be in their wheel (a small one always is). Picked there, it is out of the hand
-- again at once.
local function strays()
	if not Config.weapons.enforce then
		return
	end
	for source, s in Core.sessions do
		local c, left = s.character, s.left
		local held = c and left and not filling[source] and able(source, c) and in_hand(source)
		local name = held and by_number[held]
		local since = name and left[name]
		-- One just taken is still on its way out of the hand.
		if since and now() - since > 1.5 and not owns(c, name) then
			left[name] = now()
			net.emit(source, "xel:body:putaway", Config.weaponHashes[name].hash)
			if not s.leftTold or now() - s.leftTold > 5 then
				s.leftTold = now()
				Core.tell(source, "weapon.gone", nil, "warning")
			end
		end
	end
end
set_interval(200, strays)

-- Nothing in the hand, and every weapon still in the wheel.
function Weapons.emptyHand(source: number)
	local s = Core.sessions[source]
	local c = s and s.character
	if c and not filling[source] then
		filling[source] = {}
		XEL.thread(function()
			empty_hand(source, c)
			filling[source] = nil
			Core.inventory.refresh(c.inventory)
		end)
	end
end

-- Their body was made again: whatever the wheel held is gone with the old one.
function Weapons.again(source: number)
	local s = Core.sessions[source]
	if wheel() and s and s.character then
		Core.characters.setMeta(s.character, "weapons", {})
		Weapons.fill(source)
	end
end

-- Out of their hands, and still in their pockets.
function Weapons.putAway(source: number, weapon: string)
	local s = Core.sessions[source]
	local c = s and s.character
	if not c or not Weapons.drawn(c, weapon) then
		return
	elseif wheel() and not is_melee(weapon) then
		return Weapons.emptyHand(source) -- it stays in the wheel
	end
	local drawn = table.clone(c.metadata.weapons)
	drawn[weapon] = nil
	Core.characters.setMeta(c, "weapons", drawn)
	take_back(source, { [weapon] = true })
	Core.inventory.refresh(c.inventory)
end

-- The character leaves and the player stays: the next one starts with empty hands.
function Weapons.leave(source: number, c)
	if type(c.metadata.weapons) == "table" then
		take_back(source, c.metadata.weapons)
	end
end

-- A character just came into the game: empty hands. The platform can only give a weapon
-- by putting it in the hand, so none is given back; the items stay in the pockets, and
-- using one takes it out again.
function Weapons.restore(_source: number, s)
	local c = s.character
	if c and type(c.metadata.weapons) == "table" and next(c.metadata.weapons) then
		s.left = s.left or {}
		for weapon in c.metadata.weapons do
			s.left[weapon] = 0 -- after a restart of the core the wheel is as it was
		end
		Core.characters.setMeta(c, "weapons", {})
		Core.inventory.refresh(c.inventory)
	end
	if wheel() then
		Weapons.fill(_source)
	end
end

local told = {} -- attacker -> when they were last told

-- Called by the server for every hit on someone else. Keep it quick.
on("impact", function(from, hit)
	if not Config.weapons.enforce or type(hit.weapon) ~= "number" or hit.weapon == 0 then
		return
	end
	if hit.kind == "vehicle" or hit.kind == "push" then
		return
	end
	local s = Core.sessions[from]
	local name = by_number[hit.weapon]
	if not name then
		if Config.weapons.blockUnknown and hit.kind == "bullet" then
			return false
		end
		return
	end
	local w = Config.weaponHashes[name]
	if not w.lethal then
		return
	end
	if s and s.character then
		if owns(s.character, name) then
			return
		end
		if s.thrown and s.thrown[name] and now() < s.thrown[name] then
			return
		end
	end
	local t = now()
	if not told[from] or t - told[from] > 10 then
		told[from] = t
		Core.tell(from, "weapon.blocked", nil, "warning")
		emit("xel:weaponBlocked", from, hit.target and hit.target.player, string.format("%08x", hit.weapon))
	end
	return false
end)

on("player_left", function(p)
	told[p.id], filling[p.id] = nil, nil
end)
