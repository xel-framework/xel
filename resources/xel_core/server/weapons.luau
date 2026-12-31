-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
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

-- The platform after p11.201 gives a weapon without putting it in the hand, and empties a
-- hand, when both the server (`select_weapon`) and the player's game (said in its hello) have it.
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

-- The guns of config/guns.luau that the platform didn't try itself: their games take one only with this list. Every way a
-- weapon is handed over goes through here, so none of them forgets it. `way`: nil gives and selects; "give" only gives.
local more = nil
local function apply(source: number, weapon: string, way: string?)
	local w = Config.weaponHashes[weapon]
	local extras = nil
	if w.untested then
		if not more then
			more = {}
			for _, other in Config.weaponHashes do
				if other.untested then
					table.insert(more, other.hash)
				end
			end
		end
		extras = more
	end
	-- The last word: nothing said in their game when it went well. An older one doesn't know it, and says it as before.
	net.emit(source, "weapons:apply", w.hash, extras, way, true)
end

-- Whether players' games would take it at all.
local function possible(w): boolean
	return not w.untested or Core.moreGuns
end

-- Without the wheel, one weapon is out at a time: what was out before goes back to the pockets. Those one throws don't
-- count, neither way: the gun is wanted again after the throw. True: a melee one goes, and would fall to the ground if the
-- next came at once.
local take_back
local function only(source: number, weapon: string): boolean
	local s = Core.sessions[source]
	local c = s and s.character
	local others, melee = {}, false
	for other in c and type(c.metadata.weapons) == "table" and c.metadata.weapons or {} do
		-- One thrown a moment ago doesn't come back to the pockets: `slipped` takes it out of them.
		if other ~= weapon and not Weapons.slipped(source, other) then
			others[other] = true
			melee = melee or is_melee(other)
		end
	end
	if next(others) then
		Core.characters.setMeta(c, "weapons", if Weapons.drawn(c, weapon) then { [weapon] = true } else {})
		take_back(source, others)
		Core.inventory.refresh(c.inventory)
	end
	return melee
end

-- The game takes no throwable without a round in the hand, and one it still has from before may have none: a second one
-- never came. So their game puts the rounds in first, and says so; then it goes in the hand. A game that says nothing is
-- given it as any other.
local STOCK = 8 -- seconds a request holds
local function stocked(source: number, weapon: string)
	local s = Core.sessions[source]
	local mark = { weapon = weapon, at = now(), said = 0 }
	s.stocking = mark
	Core.rounds.stock(source, s, weapon)
	set_timeout(1000, function()
		if Core.sessions[source] == s and s.stocking == mark and mark.said == 0 and s.character and Core.rounds.has(s.character, weapon) then
			mark.said = 1
			apply(source, weapon)
		end
	end)
end

-- Said at once, then once more when their game was given a new one and has put its rounds in.
net.on("xel:rounds:stocked", function(source, hash)
	local s = Core.sessions[source]
	local mark = s and s.stocking
	local w = mark and Config.weaponHashes[mark.weapon]
	if not w or not s.character or hash ~= w.hash or mark.said >= 2 or now() - mark.at > STOCK or not Core.rounds.has(s.character, mark.weapon) then
		return
	end
	mark.said += 1
	if mark.said == 1 then
		apply(source, mark.weapon)
	elseif not Weapons.holding(source, w.hash) then
		apply(source, mark.weapon, "select")
	end
end)

-- Into the hand, the way its kind goes there.
local function bring(source: number, weapon: string)
	local s = Core.sessions[source]
	if not s or not s.character or not owns(s.character, weapon) then
		return
	elseif Config.weaponHashes[weapon].thrown and Weapons.ways(source) then
		stocked(source, weapon)
	else
		apply(source, weapon)
	end
end

function Weapons.holding(source: number, hash: string): boolean
	local p = player(source)
	return p ~= nil and type(p.weapon) == "string" and tonumber(p.weapon, 16) == tonumber(hash, 16)
end

-- Puts a weapon in a player's hand. Their game says on screen how it went.
-- What the hand was last asked to hold (`weapon`, nil: nothing), and when. Their game takes up to a second or two to do it, and the
-- server hears of it a moment later.
local TURN = 3 -- seconds it may take
local function asked_hand(source: number, weapon: string?)
	local s = Core.sessions[source]
	if s then
		s.turn = { weapon = weapon, at = now() }
	end
end

-- That, while their game hasn't said it is done; nil when there is nothing to wait for.
local function turning(source: number, s)
	local turn = s and s.turn
	if not turn then
		return nil
	end
	local p = player(source)
	local held = p and type(p.weapon) == "string" and tonumber(p.weapon, 16)
	local want = if turn.weapon then tonumber(Config.weaponHashes[turn.weapon].hash, 16) else BARE
	if held == want or now() - turn.at > TURN then
		s.turn = nil
		return nil
	end
	return turn
end

function Weapons.equip(source: number, weapon: string)
	local w = Config.weaponHashes[weapon]
	if not w then
		return nil, "unknown_weapon"
	elseif not possible(w) then
		return nil, "weapon_later"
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
	asked_hand(source, weapon)
	local falls = not wheel() and not w.thrown and only(source, weapon)
	local queue = Weapons.filling(source)
	local s0 = Core.sessions[source]
	if s0 then
		s0.stocking = nil -- a throwable still on its way doesn't come over this one
	end
	if wheel() and w.melee and s0 and s0.character and Weapons.drawn(s0.character, weapon) then
		-- Already out, as XEL knows it: never a second one, even if the first fell to the ground.
		return true
	elseif queue then
		queue.last, queue.bare = weapon, nil -- their wheel is being filled, one weapon after the other: this one stays in the hand
	elseif falls or (wheel() and Weapons.letGoMelee(source, weapon)) then
		-- A bat in the hand would fall to the ground as this one comes: it goes back to the pockets first.
		set_timeout(800, function()
			bring(source, weapon)
		end)
	else
		bring(source, weapon)
	end
	-- Remembered, so that it is taken back when its item leaves the pockets or the character leaves.
	local s = Core.sessions[source]
	if s and not w.thrown then
		s.lastWeapon = weapon
	end
	if s and s.seenMelee then
		s.seenMelee[weapon] = nil -- a new one: it has to be seen in the hand before it can be found gone from it
	end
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

-- Whether it is in their hand now, as their game says: used again, it is put away. Without the wheel, the one out is, even if
-- they holstered it with the game's own key: the page says it is out, so a click puts it away.
-- With the wheel, a melee one is never in the wheel: given, it is in the hand until XEL takes it back. So XEL's own mark
-- says it, not their game: a second use always puts it away, and never hands out another one (if the first fell to the
-- ground, or their game is slow to say what the hand holds).
function Weapons.held(c, weapon: any): boolean
	if not wheel() or is_melee(weapon) then
		return Weapons.drawn(c, weapon)
	end
	local w = Config.weaponHashes[weapon]
	-- A throwable is never marked as drawn: it is the hand alone that says it.
	return w ~= nil and c ~= nil and c.source ~= nil and (w.thrown == true or Weapons.drawn(c, weapon)) and Weapons.holding(c.source, w.hash)
end

-- The slot of the weapon in the hand, and true; or else of the one to take, and false: the last they had out, or the first of their
-- pockets. A press while the hand still does what the one before asked goes by what it will hold: each press changes it.
function Weapons.toggles(source: number, c): (number?, boolean?)
	local s = Core.sessions[source]
	local turn = turning(source, s)
	local function out(weapon: string): boolean
		if turn then
			return turn.weapon == weapon
		end
		return Weapons.held(c, weapon)
	end
	local last, first = nil, nil
	local slots = {} -- weapons have places of their own, past those of the pockets
	for slot in c.inventory.items do
		table.insert(slots, slot)
	end
	table.sort(slots)
	for _, slot in slots do
		local item = c.inventory.items[slot]
		local def = Core.shared.items[item.name]
		local weapon = def and def.weapon
		local w = weapon and Config.weaponHashes[weapon]
		if w and w.thrown then
			if out(weapon) then
				return slot, true -- the key takes the last gun again, never a grenade
			end
		elseif w then
			if out(weapon) then
				s.lastWeapon = weapon -- it may have come from the game's own wheel
				return slot, true
			end
			last = last or (weapon == s.lastWeapon and slot) or nil
			first = first or slot
		end
	end
	return last or first, false
end

-- Whether the page marks it as drawn: what is in the hand, where the wheel has all of them.
function Weapons.out(c, weapon: any): boolean
	return Weapons.held(c, weapon)
end

-- `spare`: XEL gave it itself, only to empty the hand (see `empty_hand`). It is no stray: if their game is slow to take
-- it away, `strays` puts it away again without a word.
function take_back(source: number, list, spare: boolean?)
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
			if s and s.seenMelee then
				s.seenMelee[weapon] = nil -- XEL took it: it didn't leave the hand by itself
			end
			if s and spare then
				s.spare = s.spare or {}
				s.spare[weapon] = true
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

-- The weapon in their hand, by its name here, or nil.
function Weapons.inHand(source: number): string?
	local held = in_hand(source)
	return held and by_number[held]
end

function Weapons.named(hash: string): string?
	local n = tonumber(hash, 16)
	return n and by_number[n]
end

-- Whether it is in their pockets.
function Weapons.theirs(c, weapon: any): boolean
	return type(weapon) == "string" and owns(c, weapon)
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
	apply(source, weapon)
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

-- The melee weapon in their hand, if one is: the one their game says, or else the one XEL gave and hasn't taken back
-- (with the wheel one is never anywhere else). Their game's word may come late, or never: XEL's own mark is enough to
-- take it back before anything else comes to the hand.
local function melee_held(source: number): string?
	local held = in_hand(source)
	local name = held and by_number[held]
	if is_melee(name) then
		return name
	end
	local s = Core.sessions[source]
	local drawn = s and s.character and s.character.metadata.weapons
	if wheel() and type(drawn) == "table" then
		for weapon, on in drawn do
			if on == true and is_melee(weapon) then
				return weapon
			end
		end
	end
	return nil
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

-- Waits. With the platform after p11.201: into the wheel without coming to the hand. Their game takes one request at a
-- time, and puts back what the hand held within 3 s.
local function give_only(source: number, weapon: string)
	apply(source, weapon, "give")
	XEL.wait(3200)
end

-- Waits. With the platform after p11.201: bare hands, and whether their game says so.
local function select_bare(source: number): boolean
	net.emit(source, "weapons:apply", "5595784f", nil, "select", true)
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
			take_back(source, { [weapon] = true }, true)
			-- Taken back, the spare left the wheel but stayed in the hand until `strays` put it away (build 196, run H: 5 s).
			-- So it is put away here too, at once and again each second, until their game says the hand holds it no more.
			local n = number_of(weapon)
			for i = 1, 40 do
				if in_hand(source) ~= n or not able(source, c) then
					break
				end
				if i % 10 == 1 then
					net.emit(source, "xel:body:putaway", Config.weaponHashes[weapon].hash)
				end
				XEL.wait(100)
			end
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
		if w and not w.thrown and not w.melee and possible(w) and not refused[weapon] and not Weapons.drawn(c, weapon) then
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
		local refused, before, gave, melee, tries = {}, nil, false, nil, 0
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
				-- A bat in the hand would fall to the ground as the next one comes: back to the pockets (where it vanishes
				-- from the game, measured on build 196), and in the hand again at the end.
				tries += 1
				if tries > 3 then
					break -- their game keeps saying it is in the hand: nothing goes over it
				end
				local m = melee_held(source)
				melee = melee or m
				Weapons.letGoMelee(source)
				XEL.wait(800) -- the same wait as `equip`: their game takes it away before the next one comes
				for _ = 1, 20 do
					if melee_held(source) ~= m then
						break
					end
					XEL.wait(100)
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
		local last = queue.last or melee or (gave and before and by_number[before]) or nil
		local empty = gave
		if queue.bare then
			last, empty = nil, true -- put away meanwhile
		end
		-- What they used while this went on comes last; it may itself come while a melee one is handed back.
		for _ = 1, 3 do
			if not still() or not able(source, c) then
				break
			end
			queue.last = nil
			if last and is_melee(last) then
				-- Back in the hand, but never over another weapon: that one would fall. The hand is emptied first, and
				-- the melee one comes only to hands that their game says are bare. Else it stays in the pockets.
				mark(c, last, false)
				local held = in_hand(source)
				if held ~= nil and held ~= BARE then
					empty_hand(source, c)
					-- Their game takes a while to empty the hand, the spare most of all (a second on build 196): wait
					-- for bare hands, so that the melee one does come back.
					for _ = 1, 40 do
						if in_hand(source) == BARE or not still() or not able(source, c) then
							break
						end
						XEL.wait(100)
					end
				end
				local back = owns(c, last) and still() and able(source, c) and in_hand(source) == BARE
					and melee_held(source) == nil
				mark(c, last, back)
				if back then
					hand_over(source, c, last)
				end
			elseif last and owns(c, last) and Weapons.drawn(c, last) then
				if Weapons.letGoMelee(source) then
					XEL.wait(800) -- a melee one in the hand goes to the pockets first, as in `equip`
				end
				hand_over(source, c, last)
			elseif last and Config.weaponHashes[last].thrown and owns(c, last) then
				if Weapons.letGoMelee(source) then
					XEL.wait(800)
				end
				bring(source, last) -- never marked as drawn, and its rounds go first
			elseif empty then
				empty_hand(source, c)
			end
			empty, last = false, queue.last
			if not last then
				break
			end
		end
		filling[source] = nil
		if still() then
			Core.inventory.refresh(c.inventory)
		end
	end)
end

-- Whether a weapon in the hand is to be taken off though no item backs it. `weapons.strip` (on unless false) is about
-- weapons that never were XEL's; `enforce`, about those that left the pockets.
local function strips(): boolean
	return Config.weapons.strip ~= false
end

local kept_hashes, kept_from = {}, nil -- `weapons.keep`, as numbers
local function kept(held: number): boolean
	local list = Config.weapons.keep
	if list ~= kept_from then
		kept_from, kept_hashes = list, {}
		for _, hash in (type(list) == "table" and list or {}) do
			local n = type(hash) == "string" and tonumber(hash, 16)
			if n then
				kept_hashes[n] = true
			end
		end
	end
	return kept_hashes[held] == true
end

-- Whether what XEL has no item for stays in the hand (`weapons.loose`).
local function loose(): boolean
	return Config.weapons.loose == true
end

-- Numbers already said in the console: how an owner learns which to give an item. They come from players' games, which
-- could make up new ones without end: after 50, no more are said.
local loose_said, loose_count = {}, 0

-- A weapon in the hand that XEL has no item for at all (a police officer's gun taken in a fight, one off the ground):
-- taken off, out of the wheel too where the game lets it, again each time it is picked.
local function foreign(source: number, s, held: number, name: string?)
	s.foreign = s.foreign or {}
	local last = s.foreign[held]
	if last and now() - last < 1.5 then
		return -- still on its way out
	end
	s.foreign[held] = now()
	net.emit(source, "xel:body:disarm", { string.format("%08x", held) })
	if not last or now() - last > 4 then -- just come to the hand, not one that stays there
		Core.counter.hand(source, held, name) -- paid at a counter of the game's: it comes back as the item, or the staff's log has it
	end
	if not s.leftTold or now() - s.leftTold > 5 then
		s.leftTold = now()
		Core.tell(source, "weapon.foreign", nil, "warning")
	end
end

---------------------------------------------------------------------------
-- A melee weapon that left the hand by itself
---------------------------------------------------------------------------

-- XEL's own mark says a melee weapon is out (`held`), whatever their game says. But the game lets a player throw one (aim,
-- then attack; blocking aim doesn't stop it, p11.202), and drops one when another weapon comes to the hand from its wheel, or
-- its holster key is tapped (seen in the game, 2026-12-27: it never goes anywhere else, with or without the wheel): it then lies on the ground as the game's own pickup, while the mark still says it is in the hand. Put
-- away and used again, a second one came: the same bat twice. So one seen in the hand, then not in it while XEL didn't take
-- it, leaves the pockets, and its item is kept aside where it went (a "thrown" mark). Whoever picks the game's one up
-- there gets the item with it (`claim`); if nobody does in time, the item lies there as an XEL pile (`expire`). The game's
-- one is only in the thrower's own game (seen with two, 2026-12-27): where that game can tell where it came to rest, it is
-- an XEL pile from then on, which everyone sees (`xel:body:lies`).
local AWAY = 1 -- seconds their game must say another thing is in the hand: one report could come between two
-- Metres from where it left the hand, for the game's one picked up by someone else to be that one: a thrown bat flies a
-- good way. The thrower's own comes back to them from anywhere, within the time.
local NEAR = 50

local thrown_marks = {} -- {id, weapon, item = {name, metadata}, x, y, z, zone, at, by}
local last_mark = 0
local ABOVE = 0.95 -- metres: a pile's place is that of whoever put it there, as high above the ground as their middle

-- Where it left the hand, the moment it did: kept until it is in the hand again or found gone (`lost`).
local function left_at(source: number, s, c, weapon: string)
	local p = player(source)
	s.leftAt = s.leftAt or {}
	s.leftAt[weapon] = p and p.pos and { x = p.pos.x, y = p.pos.y, z = p.pos.z, zone = p.zone } or nil
end

local function thrown_life(): number
	return math.max(1, (tonumber(Config.weapons.thrownMinutes) or 10) * 60)
end

-- Their game says something else is in the hand than this melee one, which it said was there.
local function left_hand(source: number, s, weapon: string): boolean
	local seen = s.seenMelee and s.seenMelee[weapon]
	local held = in_hand(source)
	return seen ~= nil and held ~= nil and held ~= 0 and held ~= number_of(weapon)
end

-- It left the hand without XEL: out of the pockets, and kept aside where it went.
local function lost(source: number, s, c, weapon: string)
	if s.seenMelee then
		s.seenMelee[weapon] = nil
	end
	local spot = s.leftAt and s.leftAt[weapon]
	if s.leftAt then
		s.leftAt[weapon] = nil
	end
	mark(c, weapon, false)
	-- Not in the hand: nothing to take off. Asking would be worse: their game may refuse while the throw goes on, and the
	-- body's script asks again for a minute, so it would take the bat off the hand that picked it up again.
	s.left = s.left or {}
	s.left[weapon] = now()
	local slot = nil
	for n, item in c.inventory.items do
		local def = Core.shared.items[item.name]
		if def and def.weapon == weapon then
			slot = n
			break
		end
	end
	local item = slot and c.inventory.items[slot]
	local p = player(source)
	if item and Core.inventory.remove(c.inventory, item.name, 1, slot) then
		spot = spot or (p and p.pos and { x = p.pos.x, y = p.pos.y, z = p.pos.z, zone = p.zone })
		if spot then
			last_mark += 1
			table.insert(thrown_marks, {
				id = last_mark, weapon = weapon, item = { name = item.name, metadata = item.metadata and table.clone(item.metadata) or nil },
				x = spot.x, y = spot.y, z = spot.z, zone = spot.zone, at = now(), by = c.citizenid,
			})
			if Core.drops.enabled() then
				net.emit(source, "xel:body:slipped", last_mark, Config.weaponHashes[weapon].hash)
			end
		end
	end
	Core.inventory.refresh(c.inventory)
	Core.tell(source, if item then "weapon.thrown" else "weapon.lost", nil, "warning")
	print(`weapons: {c.citizenid}'s {weapon} left the hand by itself (thrown or dropped in their game): its item waits where it went`)
end

-- Asked to put it away, or to take another out: whether it had just left the hand by itself, before `strays` saw it. It is
-- out of the pockets then, and doesn't come back.
function Weapons.slipped(source: number, weapon: string): boolean
	local s = Core.sessions[source]
	local c = s and s.character
	if not c or not is_melee(weapon) or filling[source] or not able(source, c) or not left_hand(source, s, weapon) then
		return false
	end
	lost(source, s, c, weapon)
	return true
end

-- Whether they may use the game's own way to pick a weapon up: `weapons.gameActions` keeps it from everyone, but for who is
-- near a thrown one, or threw one that still waits. Said to their game when it changes.
local function may_pick(source: number, s, c)
	local p = c and thrown_marks[1] and able(source, c) and player(source)
	local may = false
	for _, m in p and p.pos and thrown_marks or {} do
		may = may or m.by == c.citizenid or (m.zone == p.zone and XEL.distance(m, p.pos) <= NEAR)
	end
	if may ~= (s.mayPick == true) then
		s.mayPick = may
		net.emit(source, "xel:body:pickup", may)
	end
end

-- A melee weapon in their hand that XEL didn't give them: the game's own one, picked up. One thrown near here, not
-- claimed yet, comes back with its item to whoever picked it up (the thrower, or anyone else: the item moves, it is never
-- two). One claim each: the mark goes with it.
local function claim(source: number, s, c)
	local held = in_hand(source)
	local weapon = held and by_number[held]
	if not is_melee(weapon) or Weapons.drawn(c, weapon) then
		return
	end
	local p = player(source)
	if not p or not p.pos then
		return
	end
	-- Their own first, wherever it went; else the nearest of someone else's.
	local best, least, own, closest = nil, NEAR, false, nil
	for i, m in thrown_marks do
		if m.weapon == weapon and now() - m.at <= thrown_life() then
			local d = if m.zone == p.zone then XEL.distance(m, p.pos) else math.huge
			closest = math.min(closest or d, d)
			if m.by == c.citizenid then
				if not own then
					best, own = i, true
				end
			elseif not own and d <= least then
				best, least = i, d
			end
		end
	end
	if not best then
		if closest and (not s.claimSaid or now() - s.claimSaid > 5) then
			s.claimSaid = now()
			print(`weapons: {c.citizenid} holds a {weapon} with no item: the nearest thrown one is {math.floor(closest)} m away (at most {NEAR}), not theirs`)
		end
		return
	end
	local m = table.remove(thrown_marks, best)
	if not Core.inventory.add(c.inventory, m.item.name, 1, m.item.metadata) then
		-- No room: it lies at their feet, the XEL way, and the game's one leaves the hand as any other.
		Core.drops.place(p.pos, p.zone, c.citizenid, m.item.name, m.item.metadata)
		return Core.tell(source, "weapon.no_room", nil, "warning")
	end
	if s.left then
		s.left[weapon] = nil
	end
	if not wheel() then
		only(source, weapon) -- one weapon out at a time: the gun in the hand before goes back to the pockets
	end
	mark(c, weapon, true)
	s.seenMelee = s.seenMelee or {}
	s.seenMelee[weapon] = true
	Core.inventory.refresh(c.inventory)
	Core.tell(source, "weapon.picked", nil, "success")
	print(`weapons: {c.citizenid} picked up the {weapon} {m.by} threw: its item is theirs`)
end

-- The thrower's game: where the one they threw came to rest. An XEL pile there, for everyone, and their game puts its own
-- one out of sight. No further than a throw goes, once for each, and only while it waits. The pile lies some steps nearer to
-- them: the platform shows no object within two metres of another of the same model, and the game's own is still one,
-- out of sight (seen in the game, 2026-12-27: whoever threw it had nothing to see or to pick up, the others had). So it
-- keeps that far from all those they threw before too. A pile right there already is what their game took for it.
-- Without a place their game didn't find it: it lies where it left the hand.
local ASIDE = 2.2
local MOST_LAIN = 40 -- places kept for each player, as many as their game keeps out of sight
local function aside(at, feet, lain)
	local dx, dy = feet.x - at.x, feet.y - at.y
	local far = math.sqrt(dx * dx + dy * dy)
	local towards = if far < 0.01 then 0 else math.atan2(dy, dx)
	-- The ground goes up or down evenly between there and them.
	local z = at.z + (feet.z - at.z) * math.min(1, ASIDE / math.max(far, ASIDE))
	for _, turn in { 0, 45, -45, 90, -90, 135, -135, 180 } do
		local a = towards + math.rad(turn)
		local spot = { x = at.x + math.cos(a) * ASIDE, y = at.y + math.sin(a) * ASIDE, z = if turn == 0 then z else at.z }
		local free = true
		for _, o in lain do
			local ox, oy = o.x - spot.x, o.y - spot.y
			free = free and ox * ox + oy * oy > 2.1 * 2.1
		end
		if free then
			return spot
		end
	end
	return { x = at.x + math.cos(towards) * ASIDE, y = at.y + math.sin(towards) * ASIDE, z = z }
end
net.on("xel:body:lies", function(source, id, x, y, z)
	local s = Core.sessions[source]
	local c = s and s.character
	local at = c and x ~= nil and Core.point({ x = x, y = y, z = z })
	for i, m in (at or c and x == nil) and thrown_marks or {} do
		if m.id == id and m.by == c.citizenid then
			if not at then
				if Core.drops.place(aside(m, m, s.lain or {}), m.zone, m.by, m.item.name, m.item.metadata) then
					table.remove(thrown_marks, i)
				end
				return
			end
			local p = player(source)
			at.z += ABOVE
			if not p or p.zone ~= m.zone or XEL.distance(m, at) > NEAR or Core.drops.at(at, m.zone, 0.4, m.item.name) then
				return
			end
			s.lain = s.lain or {}
			table.insert(s.lain, at)
			if #s.lain > MOST_LAIN then
				table.remove(s.lain, 1)
			end
			if Core.drops.place(aside(at, p.pos, s.lain), m.zone, m.by, m.item.name, m.item.metadata) then
				table.remove(thrown_marks, i)
				net.emit(source, "xel:body:hidden", id)
			end
			return
		end
	end
end)

-- Once a second: a thrown one nobody picked up in time lies where it went, as an XEL pile.
local function expire()
	for i = #thrown_marks, 1, -1 do
		local m = thrown_marks[i]
		if now() - m.at > thrown_life() then
			table.remove(thrown_marks, i)
			if not Core.drops.place(m, m.zone, m.by, m.item.name, m.item.metadata) then
				print(`weapons: the {m.weapon} {m.by} threw could not be put on the ground: its item is gone`)
			end
		end
	end
end
set_interval(1000, expire)

-- Each turn of `strays`: what their game says of each melee weapon XEL has out.
local function watch_melee(source: number, s, c)
	local drawn = c.metadata.weapons
	if type(drawn) ~= "table" then
		s.seenMelee = nil
		return
	end
	local seen = s.seenMelee or {}
	s.seenMelee = seen
	for weapon in seen do
		if drawn[weapon] ~= true then
			seen[weapon] = nil
		end
	end
	local held = in_hand(source)
	for weapon, on in drawn do
		if on == true and is_melee(weapon) then
			if held == number_of(weapon) then
				seen[weapon] = true
				if s.leftAt then
					s.leftAt[weapon] = nil -- back in the hand: it never went (or was picked up at once, item and all)
				end
			elseif seen[weapon] == true and left_hand(source, s, weapon) then
				seen[weapon] = now() -- from now on
				left_at(source, s, c, weapon) -- where it went, now: a second later they may have walked after it
			elseif type(seen[weapon]) == "number" then
				if not left_hand(source, s, weapon) then
					seen[weapon] = true
				elseif now() - seen[weapon] >= AWAY then
					lost(source, s, c, weapon)
				end
			end
		end
	end
end

-- `weapons.worldPickup`: what a weapon of the game picked up in the world (lying in the map, dropped by someone the game
-- moves) becomes. "xel": nothing, it is taken off (`strays`), but for one a player threw (`claim`). "melee": a melee one
-- becomes an item of the pockets, with a serial of its own. "all": guns too. Throwables never: one item is one throw.
local function world_mode(): string
	local m = Config.weapons.worldPickup
	return if m == "melee" or m == "all" then m else "xel"
end

local picked_up = {} -- citizenid -> {times}: weapons of the world made items, for `weapons.worldPickupMax`

-- The item a weapon is, if one is.
local function item_for(weapon: string): string?
	for name, use in Core.registry.uses do
		if use.weapon == weapon and not use.ammo then
			return name
		end
	end
	return nil
end

local function found(source: number, s, c)
	local mode = world_mode()
	if mode == "xel" then
		return
	end
	local held = in_hand(source)
	local weapon = held and held ~= BARE and by_number[held]
	local w = weapon and Config.weaponHashes[weapon]
	if not w or w.thrown or (mode == "melee" and not w.melee) or kept(held) then
		return
	elseif owns(c, weapon) or Weapons.drawn(c, weapon) then
		return
	end
	-- XEL's own, on its way out: the spare that empties a hand, one that left the pockets and stays in the wheel (given
	-- away, put in a trunk: picked there, it would come back twice). A melee one leaves the game as it goes.
	local since = s.left and s.left[weapon]
	if (s.spare and s.spare[weapon]) or (since and since ~= 0 and not w.melee) then
		return
	end
	local item = item_for(weapon)
	if not item then
		return
	end
	s.foundTried = s.foundTried or {}
	if s.foundTried[weapon] and now() - s.foundTried[weapon] < 3 then
		return -- refused a moment ago: on its way out of the hand
	end
	s.foundTried[weapon] = now()
	local window = 600
	local most = math.max(0, math.floor(tonumber(Config.weapons.worldPickupMax) or 5))
	local times = picked_up[c.citizenid] or {}
	for i = #times, 1, -1 do
		if now() - times[i] > window then
			table.remove(times, i)
		end
	end
	picked_up[c.citizenid] = times
	local said = nil
	local serial = Core.randomCode(8)
	if #times >= most then
		said = "weapon.pickup_limit"
	elseif not Core.inventory.add(c.inventory, item, 1, { serial = serial }) then
		said = "weapon.pickup_full"
	end
	if said then
		-- Taken off by `strays` as any weapon without an item, with this word instead of its own.
		s.leftTold = now()
		Core.tell(source, said, nil, "warning")
		return
	end
	table.insert(times, now())
	s.foundTried[weapon] = nil
	if s.left then
		s.left[weapon] = nil
	end
	mark(c, weapon, true)
	if w.melee then
		s.seenMelee = s.seenMelee or {}
		s.seenMelee[weapon] = true
	end
	Core.inventory.refresh(c.inventory)
	Core.tell(source, "weapon.picked", nil, "success")
	Core.staffSaid("world", `#{source} {c.fullname} ({c.citizenid}) picked up a {weapon} in the world: now the item {item}, serial {serial}`)
end

-- A weapon that left their pockets may still be in their wheel (a small one always is). Picked there, it is out of the hand
-- again at once. So is one that was never in their pockets: picked up in the world, handed by the game.
local function strays()
	for source, s in Core.sessions do
		local c = s.character
		if c and not filling[source] and able(source, c) then
			if thrown_marks[1] then
				claim(source, s, c)
			end
			found(source, s, c)
			watch_melee(source, s, c)
		elseif s.seenMelee then
			s.seenMelee = nil -- in a car, down, cuffed, being handed weapons: to be seen in the hand again first
		end
		may_pick(source, s, c)
	end
	for source, s in Core.sessions do
		local c = s.character
		local name = c and not filling[source] and able(source, c) and Weapons.inHand(source)
		-- A throwable in the hand is counted with none left in the pockets too: their game is then told it has none.
		if name and (owns(c, name) or Config.weaponHashes[name].thrown) then
			Core.rounds.inHand(source, s, name)
		end
	end
	if not Config.weapons.enforce and not strips() then
		return
	end
	for source, s in Core.sessions do
		local c = s.character
		local held = c and not filling[source] and able(source, c) and in_hand(source)
		local name = held and by_number[held]
		if held and held ~= BARE and held ~= 0 and strips() and not kept(held) then
			if not name and loose() then
				if not loose_said[held] and loose_count < 50 then
					loose_said[held] = true
					loose_count += 1
					print(string.format("weapons: #%d holds a thing without an item, left there (weapons.loose): %08x", source, held))
				end
				continue
			elseif not name then
				foreign(source, s, held)
				continue
			elseif not owns(c, name) and not (s.thrown and s.thrown[name] and now() < s.thrown[name]) then
				-- Known, and never given by XEL to this character: as if it had left at once (see `weapon.foreign` below).
				s.left = s.left or {}
				if s.left[name] == nil then
					s.left[name] = 0
				end
			end
		end
		local left = s.left
		if not left then
			continue
		end
		local since = name and left[name]
		-- A spare XEL gave to empty the hand is no stray: put away again if still there, without a word. Once their game
		-- says the hand holds something else, it is forgotten.
		local spare = s.spare and name and s.spare[name] == true
		if s.spare and held then
			for weapon in s.spare do
				if weapon ~= name then
					s.spare[weapon] = nil
				end
			end
		end
		-- One just taken is still on its way out of the hand.
		if since == 0 and not spare and held and not owns(c, name) then
			-- Never given to this character (a sweep marks those 0): out of the wheel too, and told it isn't theirs. The
			-- mark stays 0, so picked again it is the same; `foreign` waits for it to be on its way out.
			foreign(source, s, held, name)
		elseif since and (since ~= 0 or spare) and now() - since > 1.5 and not owns(c, name) then
			-- One that left their pockets (thrown, dropped, given, taken): put away, it may stay in the wheel.
			left[name] = now()
			net.emit(source, "xel:body:putaway", Config.weaponHashes[name].hash)
			if not spare and (not s.leftTold or now() - s.leftTold > 5) then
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
	local turn = turning(source, s)
	asked_hand(source, nil)
	if c and filling[source] then
		filling[source].last, filling[source].bare = nil, true -- what was to come to the hand after that doesn't
	elseif c then
		local queue = {}
		filling[source] = queue
		s.stocking = nil
		XEL.thread(function()
			if turn and turn.weapon then
				-- Still on its way: their game takes one request at a time, and an empty hand now would be filled after.
				for _ = 1, 20 do
					if in_hand(source) == number_of(turn.weapon) or Core.sessions[source] ~= s then
						break
					end
					XEL.wait(100)
				end
			end
			empty_hand(source, c)
			filling[source] = nil
			local now_ = Core.sessions[source]
			if queue.last and now_ and now_.character == c then
				asked_hand(source, queue.last)
				bring(source, queue.last) -- used while the hand was being emptied
			end
			Core.inventory.refresh(c.inventory)
		end)
	end
end

-- Handcuffs went on: what is in the hand goes, the ways that hand nothing else over meanwhile (no spare, unlike
-- `empty_hand`: their game would get a rifle). Bare hands where the platform can (after p11.201), else a melee or a small
-- one back to the pockets, else, without the wheel, the drawn one put away. With the wheel on an older build a gun
-- stays in the hand; its hits don't count (`impact`), and attacking and aiming are kept from their game.
function Weapons.cuffed(source: number)
	XEL.thread(function()
		local s = Core.sessions[source]
		local c = s and s.character
		local held = in_hand(source)
		if not c or held == nil or held == BARE then
			return
		end
		local name = by_number[held]
		if melee_held(source) then
			Weapons.letGoMelee(source)
		elseif Weapons.ways(source) then
			select_bare(source)
		elseif name and is_small(name) then
			put_down(source, name)
		elseif name and not wheel() then
			Weapons.putAway(source, name)
		end
	end)
end

-- Their body was made again: whatever the wheel held is gone with the old one.
-- The game keeps its weapons with the player, not with the body: a new body, and another character, get what the one before
-- carried, a moment after it is made (seen on build 196). So whatever this character doesn't have in its pockets is taken off,
-- a few times while that can still happen. A small one the platform can't take stays in the wheel, and leaves the hand at
-- once when it is picked (`strays`).
local SWEEPS = { 2000, 4000, 9000 } -- milliseconds between
local function sweep(source: number, c)
	local s = Core.sessions[source]
	if not s or s.character ~= c then
		return
	end
	s.left = s.left or {}
	local others, marks = {}, {}
	for weapon, w in Config.weaponHashes do
		if not w.thrown and not owns(c, weapon) then
			others[weapon] = true
			marks[weapon] = s.left[weapon] or 0
		end
	end
	take_back(source, others)
	-- `take_back` marks each one as just taken: kept as it was instead. One XEL never gave stays "never given" (0), so
	-- picked up in the world it leaves the wheel too, with `weapon.foreign`; one that just left the pockets keeps its time.
	for weapon, mark in marks do
		s.left[weapon] = mark
	end
end
local function sweeps(source: number, c)
	XEL.thread(function()
		for _, ms in SWEEPS do
			XEL.wait(ms)
			local s = Core.sessions[source]
			if not s or s.character ~= c then
				return
			end
			sweep(source, c)
		end
	end)
end

function Weapons.again(source: number)
	local s = Core.sessions[source]
	Core.rounds.again(source)
	if s and s.character then
		sweeps(source, s.character)
	end
	if wheel() and s and s.character then
		Core.characters.setMeta(s.character, "weapons", {})
		Weapons.fill(source)
	end
end

-- Out of their hands, and still in their pockets.
function Weapons.putAway(source: number, weapon: string)
	local s = Core.sessions[source]
	local c = s and s.character
	local w = Config.weaponHashes[weapon]
	if not c or not (Weapons.drawn(c, weapon) or wheel() and w and w.thrown) then
		return
	elseif Weapons.slipped(source, weapon) then
		return -- thrown a moment ago: there is nothing to put away
	elseif wheel() and not is_melee(weapon) then
		return Weapons.emptyHand(source) -- it stays in the wheel
	end
	asked_hand(source, nil)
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
	Core.rounds.again(_source)
	if c and type(c.metadata.weapons) == "table" and next(c.metadata.weapons) then
		s.left = s.left or {}
		for weapon in c.metadata.weapons do
			s.left[weapon] = 0 -- after a restart of the core the wheel is as it was
		end
		Core.characters.setMeta(c, "weapons", {})
		Core.inventory.refresh(c.inventory)
	end
	if c then
		sweeps(_source, c)
	end
	if wheel() then
		Weapons.fill(_source)
	end
end

local told = {} -- attacker -> when they were last told

-- Called by the server for every hit on someone else. Keep it quick.
on("impact", function(from, hit)
	local s = Core.sessions[from]
	-- In handcuffs or tied up, nobody is hurt by their hands, a weapon or a shove, whatever their game let through
	-- (a punch and a grab were seen on build 196). Someone cuffed at the wheel still drives: a car's hit stays.
	if s and s.character and s.character.metadata.cuffed and type(hit) == "table" and hit.kind ~= "vehicle" then
		return false
	end
	if not Config.weapons.enforce or type(hit.weapon) ~= "number" or hit.weapon == 0 then
		return
	end
	if hit.kind == "vehicle" or hit.kind == "push" then
		return
	end
	local name = by_number[hit.weapon]
	if not name then
		if (Config.weapons.blockUnknown or loose()) and hit.kind == "bullet" or loose() and hit.kind == "explosion" then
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
