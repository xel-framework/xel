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

-- Pickup only. Remove the actual model before crediting a supported item.
local pickupAliases = {
	[0xa856495a] = "bat",
	[0x304358ed] = "bat",
	[0x72e7b75c] = "sledgehammer",
	[0x25dcbacc] = "golf-club",
	[0xec26da4a] = "hunting-knife",
	[0x98e79c22] = "hunting-knife",
	[0xd5b28de0] = "machete",
}
local meleeItems = {
	bat = "bat", ["golf-club"] = "golfclub", sledgehammer = "sledgehammer",
	machete = "machete", ["hunting-knife"] = "knife", crowbar = "crowbar",
}

function Weapons.isMelee(name)
	return meleeItems[name] ~= nil
end

-- Puts a weapon in a player's hand. Their game says on screen how it went.
function Weapons.equip(source: number, weapon: string, uid: string?)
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
	if Config.worldLoot.melee and meleeItems[weapon] and type(take_weapon) == "function" then
		local session = Core.sessions[source]
		if not session or not session.character or not uid or session.meleeDraw or session.worldTake then
			return nil, "busy"
		end
		session.meleeDraw = {
			c = session.character, uid = uid, name = weapon, item = meleeItems[weapon],
			hash = w.hash, deadline = now() + 8,
		}
	end
	net.emit(source, "weapons:apply", w.hash)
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
		local session = Core.sessions[c.source]
		if session and session.meleeDraw and gone[session.meleeDraw.name] then
			session.worldSkip = tonumber(session.meleeDraw.hash, 16)
			session.meleeDraw = nil
		end
		Core.characters.setMeta(c, "weapons", kept)
		take_back(c.source, gone)
	end
end

-- Out of their hands, and still in their pockets.
function Weapons.putAway(source: number, weapon: string)
	local s = Core.sessions[source]
	local c = s and s.character
	if not c or not Weapons.drawn(c, weapon) then
		return
	end
	if s.meleeDraw and s.meleeDraw.name == weapon then
		s.meleeDraw = nil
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
	s.meleeDraw, s.worldTake, s.worldSkip = nil, nil, nil
	local c = s.character
	if c and type(c.metadata.weapons) == "table" and next(c.metadata.weapons) then
		Core.characters.setMeta(c, "weapons", {})
		Core.inventory.refresh(c.inventory)
	end
end

local function checkMelee(id, s, c, p, held)
	local k = s.meleeDraw
	if not k then return false end
	if c.metadata.cuffed or c.metadata.isDead then return true end
	local name = k.name
	if k.c ~= c or not Weapons.drawn(c, name) then
		s.meleeDraw = nil
		return false
	end
	local slot
	for i, item in c.inventory.items do
		if item.uid == k.uid and item.name == k.item then slot = i break end
	end
	if not slot then
		s.worldSkip = tonumber(k.hash, 16)
		Weapons.putAway(id, name)
		return true
	end
	if k.missing then
		if not c.inventory.frozen and Core.db.healthy and Core.inventory.remove(c.inventory, k.item, 1, slot) then
			s.meleeDraw = nil
			Weapons.putAway(id, name)
		end
		return true
	end
	local t = now()
	if k.wait and t < k.wait then return true end
	k.wait = nil
	if held == tonumber(k.hash, 16) then
		k.seen = true
		if not k.stow then return true end
	end
	if not k.seen then
		if t >= k.deadline then Weapons.putAway(id, name) end
		return true
	end
	if not held or held == 0 or p.car or s.worldTake or t < (k.retry or 0) then return true end
	-- A stowed melee weapon can still be removed. Only "not carried" confirms loss.
	k.wait = t+6
	if not pcall(take_weapon, id, k.hash) then k.wait = nil k.retry = t+2 end
	return true
end
on("weapons:taken", function(id, hash, ok, why)
	local session = Core.sessions[id]
	local k = session and session.meleeDraw
	if k and k.wait and now() <= k.wait and k.c == session.character and hash == k.hash then
		k.wait = nil
		if ok == true then
			session.worldSkip = tonumber(hash, 16)
			Weapons.putAway(id, k.name)
		elseif why == "not carried" then
			k.missing = true
			checkMelee(id, session, k.c, nil, nil)
		else
			k.retry = now()+2
		end
		return
	end

	local s = Core.sessions[id]
	local req = s and s.worldTake
	if not req or req.done or req.c ~= s.character or type(hash) ~= "string"
		or tonumber(hash, 16) ~= req.hash or now() > req.untilAt then return end
	if ok ~= true then
		s.worldTake = nil
		s.worldRetry = now()+2
		return
	end
	req.done = true

end)
local function collect(id, s, c, p, held)
	local t = now()
	local req = s.worldTake
	if req then
		if req.c ~= c or (not req.done and t > req.untilAt) then
			s.worldTake = nil
			s.worldRetry = t+2
		elseif req.done and p and held and held ~= req.hash then
			if c.metadata.cuffed or c.metadata.isDead or not Core.db.healthy or c.inventory.frozen then return end
			if t < (req.retry or 0) then return end
			req.retry = t+2
			s.worldTake = nil
			if Core.inventory.add(c.inventory, req.item, 1) then
				s.worldRetry = t+0.6
				Core.tell(id, "loot.weapon", { item = Core.shared.items[req.item].label }, "info")
			else
				s.worldTake = req
				if not req.warned then
					req.warned = true
					Core.tell(id, "loot.full", nil, "warning")
				end
			end

		end
		return
	end
	if not held or held == 0 or not p then return end
	if s.worldSkip == held then return end
	s.worldSkip = nil
	local name = pickupAliases[held] or by_number[held]
	local item = name and meleeItems[name]
	if not item or not Config.weaponHashes[name] then return end
	if (not pickupAliases[held] and Weapons.drawn(c, name)) or c.metadata.cuffed or c.metadata.isDead then
		s.worldSkip = held
		return
	end
	if p.car or c.inventory.frozen or not Core.db.healthy or not Core.ready
		or type(take_weapon) ~= "function" or t < (s.worldRetry or 0) then return end
	local def = Core.shared.items[item]
	if not def or def.weapon ~= name or def.stack then return end
	if not Core.inventory.canCarry(c.inventory, item, 1) then
		if t >= (s.worldFull or 0) then
			s.worldFull = t+6
			Core.tell(id, "loot.full", nil, "warning")
		end
		s.worldRetry = t+1
		return
	end

	s.worldTake = {c = c, item = item, hash = held, untilAt = t+7}
	if not pcall(take_weapon, id, string.format("%08x", held)) then
		s.worldTake = nil
		s.worldRetry = t+5
	end
end

if Config.worldLoot.melee and type(take_weapon) == "function" then
	set_interval(300, function()
		for id, s in Core.sessions do
			local c = s.character
			if not c or not s.settled or not c.inventory then continue end
			local p = player(id)
			if not p then continue end
			local held = type(p.weapon) == "string" and tonumber(p.weapon, 16) or nil
			if not checkMelee(id, s, c, p, held) then collect(id, s, c, p, held) end
		end
	end)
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
	told[p.id] = nil
end)
