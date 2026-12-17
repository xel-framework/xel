-- Weapons are items. Using one puts it in the player's hand through the platform's
-- own `weapons` resource (the only one players' games take a weapon from). One that
-- leaves their pockets is taken back, where the platform can (after build 192). The
-- game hands weapons out itself too, and a player's game can't be trusted: so the
-- server decides what a weapon can do, and a hit with one that isn't in the
-- attacker's pockets is cancelled.

local Weapons = {}
Core.weapons = Weapons

local by_number = {} -- weapon hash as a number -> its name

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
	net.emit(source, "weapons:apply", w.hash)
	-- Remembered, so that it is there again after coming back.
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

local function take_back(source: number, list)
	local hashes = {}
	for weapon in list do
		local w = Config.weaponHashes[weapon]
		if w then
			table.insert(hashes, w.hash)
		end
	end
	if #hashes > 0 then
		net.emit(source, "xel:body:disarm", hashes)
	end
end

-- Their pockets changed: the weapons taken out that aren't in them any more.
function Weapons.check(c)
	local drawn = c.metadata.weapons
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

-- The character leaves and the player stays: the next one starts with empty hands.
-- What was out is remembered, and comes back with them.
function Weapons.leave(source: number, c)
	if type(c.metadata.weapons) == "table" then
		take_back(source, c.metadata.weapons)
	end
end

-- A character just came into the game: the weapons they had taken out, if they still
-- have them, one after the other (the platform hands out one at a time).
function Weapons.restore(source: number, s)
	local c = s.character
	local drawn = c and c.metadata.weapons
	if type(drawn) ~= "table" or not platform_ready() then
		return
	end
	local list, kept, lost = {}, {}, false
	for weapon in drawn do
		if Config.weaponHashes[weapon] and owns(c, weapon) then
			table.insert(list, weapon)
			kept[weapon] = true
		else
			lost = true
		end
	end
	if lost then
		Core.characters.setMeta(c, "weapons", kept)
	end
	table.sort(list)
	for i, weapon in list do
		set_timeout(2000 + i * 3000, function()
			local p = player(source)
			if Core.sessions[source] == s and s.character == c and owns(c, weapon) and p and type(p.car) ~= "table" then
				net.emit(source, "weapons:apply", Config.weaponHashes[weapon].hash)
			end
		end)
	end
end

local told = {} -- attacker -> when they were last told

-- Nobody is hurt in a safe zone, and nobody there hurts anyone: every hit on a
-- player who stands in one, or from a player who does, is cancelled (cars too).
on("impact", function(from, hit)
	local target = type(hit.target) == "table" and hit.target.player
	local victim = type(target) == "number" and player(target)
	local attacker = type(from) == "number" and player(from)
	if (victim and victim.pos and Core.places.safeAt(victim.pos))
		or (victim and attacker and attacker.pos and Core.places.safeAt(attacker.pos))
	then
		return false
	end
	return nil
end)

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
	told[p.id] = nil
end)
