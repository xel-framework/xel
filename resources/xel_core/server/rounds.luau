-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Rounds. One item is one round: used, they go from the pockets into the gun in the hand. The game counts them on the body by
-- kind, and a new body starts with what the game gives it: so what is left is written down with the character
-- (`metadata.rounds`, by kind), and put back. Platform p11.201 can only fill up; the one after it sets the count exactly.

local Rounds = {}
Core.rounds = Rounds

-- `weapons.groundRounds` off: rounds of a gun come from XEL, or from a counter of the game's that was paid (counter.luau). What
-- else the game adds (off a dead person, off the ground, with a gun it gives) is taken out again. Only where the count can go down.
local PAYING = 20 -- seconds: at a gun shop the rounds may be there before the payment is known
local function strict(): boolean
	return Config.weapons.groundRounds ~= true and Core.moreGuns
end

local asked = {} -- source -> {id, resolve}: how many are in the gun, waiting for their game

local function kind_of(weapon: any): string?
	local w = weapon and Config.weaponHashes[weapon]
	return w and w.ammo or nil
end

local function known(c, kind: string): number?
	local all = c.metadata.rounds
	return type(all) == "table" and tonumber(all[kind]) or nil
end

-- `n` rounds in that gun from now on, or false: as it is. When strict each request has a number, which their game says back
-- with each count: one read before the last request was done says nothing any more.
local function tell(source: number, s, weapon: string, kind: string, n: number | false, least: boolean?)
	local hash = Config.weaponHashes[weapon].hash
	if not strict() then
		return net.emit(source, "xel:rounds:count", hash, n)
	end
	s.roundsSeq = s.roundsSeq or 0
	if n then
		s.roundsSeq += 1
		s.roundsAsked = s.roundsAsked or {}
		s.roundsAsked[kind] = s.roundsSeq
	end
	net.emit(source, "xel:rounds:count", hash, n, false, s.roundsSeq, least == true)
end

-- Throwables: one item is one throw. The game holds as many as the pockets do, and each one thrown takes an item away.
local function thrown(weapon: any): boolean
	local w = weapon and Config.weaponHashes[weapon]
	return w ~= nil and w.thrown == true
end

-- The item that is this throwable.
local function item_of(weapon: string): string?
	for name, use in Core.registry.uses do
		if use.weapon == weapon then
			return name
		end
	end
	return nil
end

-- In the hand: their game is told how many there are each time the pockets hold another number (more picked up, some
-- given away, none left). Platform p11.201 can only raise it; the one after it sets it exactly.
local function throwable(source: number, s, weapon: string)
	local item = item_of(weapon)
	if not item then
		return
	end
	local have = Core.inventory.count(s.character.inventory, item)
	s.throws = s.throws or {}
	if s.throws[weapon] == have then
		return
	end
	s.throws[weapon] = have
	net.emit(source, "xel:rounds:count", Config.weaponHashes[weapon].hash, have, true)
end

-- Before it goes in the hand: see `stocked` in weapons.luau.
function Rounds.stock(source: number, s, weapon: string)
	local item = item_of(weapon)
	local have = item and Core.inventory.count(s.character.inventory, item) or 1
	net.emit(source, "xel:rounds:stock", Config.weaponHashes[weapon].hash, have)
end

function Rounds.has(c, weapon: string): boolean
	local item = item_of(weapon)
	return item ~= nil and Core.inventory.count(c.inventory, item) > 0
end

local function note(c, kind: string, n: number)
	local all = c.metadata.rounds
	all = type(all) == "table" and table.clone(all) or {}
	all[kind] = n
	Core.characters.setMeta(c, "rounds", all)
end

-- Their body is new: nothing in it is counted yet.
function Rounds.again(source: number)
	local s = Core.sessions[source]
	if s then
		s.rounds, s.throws, s.roundsClaims = nil, nil, nil
		net.emit(source, "xel:rounds:forget")
	end
end

-- A gun of theirs is in the hand. The first time, its rounds are put back; from then on their game says how many are left.
function Rounds.inHand(source: number, s, weapon: string)
	if thrown(weapon) then
		return throwable(source, s, weapon)
	end
	local kind = kind_of(weapon)
	local seen = s.rounds
	if kind then
		Core.counter.held(source, kind)
	end
	if not kind or (seen and seen[weapon]) then
		return
	end
	if not seen then
		seen = {}
		s.rounds = seen
	end
	local mark = "kind " .. kind
	local first = not seen[mark]
	seen[weapon], seen[mark] = true, true
	local c = s.character
	if first and strict() then
		-- Bought a moment ago, for a gun that wasn't in the hand: those stay in, and are counted when their game says so.
		return tell(source, s, weapon, kind, known(c, kind) or 0, Core.counter.near(source) or Core.counter.rounds(source, c, kind))
	end
	tell(source, s, weapon, kind, first and known(c, kind) or false)
end

-- counter.luau: they come to a gun shop of the game's, which sells rounds for every gun they have. Those that weren't in the
-- hand yet have what the game gave them: ours first, so that what is bought adds up.
function Rounds.visit(source: number, c)
	local s = Core.sessions[source]
	if not s or not strict() then
		return
	end
	local done = {}
	for weapon, w in Config.weaponHashes do
		local kind = kind_of(weapon)
		if kind and not w.thrown and not done[kind] and not (s.rounds and s.rounds["kind " .. kind]) and Core.weapons.theirs(c, weapon) then
			done[kind] = true
			tell(source, s, weapon, kind, known(c, kind) or 0)
		end
	end
end

-- More rounds seen at a gun shop, and no payment yet: what waits is heard again once it is there, or once it is late.
function Rounds.paid(source: number)
	local s = Core.sessions[source]
	if s and s.roundsClaims and next(s.roundsClaims) then
		net.emit(source, "xel:rounds:again")
	end
end

-- When strict: what their game says is in a gun of theirs.
local function hear(source: number, s, c, weapon: string, kind: string, n: number, seq: number?, low: number?)
	if seq and seq < (s.roundsAsked and s.roundsAsked[kind] or 0) then
		return -- read before our last word was done
	end
	local have = known(c, kind)
	local old = have or 0
	s.roundsClaims = s.roundsClaims or {}
	local claims = s.roundsClaims
	if n <= old or (n <= 500 and Core.counter.rounds(source, c, kind)) then
		claims[kind] = nil
		if n ~= have then
			note(c, kind, n)
		end
		return
	end
	local claim = claims[kind]
	if claim and now() - claim.at > PAYING + 10 then
		claim = nil -- of another time: the gun wasn't in the hand to answer
	end
	if not claim and Core.counter.near(source) then
		claim = { at = now() }
		claims[kind] = claim
		set_timeout((PAYING + 1) * 1000, function()
			if Core.sessions[source] == s and s.roundsClaims and s.roundsClaims[kind] == claim then
				net.emit(source, "xel:rounds:again")
			end
		end)
	end
	if claim and now() - claim.at < PAYING then
		return
	end
	claims[kind] = nil
	if claim then
		Core.tell(source, "weapon.unpaidRounds", nil, "warning")
	end
	-- As many as we know of, less what was shot since: `low` is their game's word, and can only make it fewer.
	local real = math.min(old, low or old)
	if real ~= have then
		note(c, kind, real)
	end
	if seq then
		tell(source, s, weapon, kind, real)
	end
end

-- Fewer than before, as they shoot. Only we make it more, or a payment at a gun shop of the game's (counter.luau): a game that
-- says otherwise changes nothing.
net.on("xel:rounds:left", function(source, hash, n, most, seq, low)
	local s = Core.sessions[source]
	local c = s and s.character
	n = XEL.int(n, 0, 9999)
	if not c or not s.settled or not n or type(hash) ~= "string" or #hash > 8 or not XEL.cooldown(source, "rounds_left", 0.3) then
		return
	end
	local weapon = Core.weapons.named(hash)
	if thrown(weapon) then
		-- Fewer than their game was told: so many were thrown, and as many items leave the pockets.
		local told = s.throws and s.throws[weapon]
		-- The game holds so many at most, however many the pockets do: the rest is still there, not thrown.
		most = XEL.int(most, 1, 9999)
		told = told and most and math.min(told, most) or told
		local item = item_of(weapon)
		if told and n > told and item then
			-- More than it was told: the game's own, not a throw, or put in before it came to the hand (`Rounds.stock`) as
			-- more had come to the pockets. As many as the pockets hold, either way.
			s.throws[weapon] = Core.inventory.count(c.inventory, item)
			net.emit(source, "xel:rounds:count", Config.weaponHashes[weapon].hash, s.throws[weapon], true)
		end
		if not told or n >= told then
			return
		end
		local gone = if item then math.min(told - n, Core.inventory.count(c.inventory, item)) else 0
		-- What was thrown still counts as theirs a while: it may hit after it left the pockets.
		s.thrown = s.thrown or {}
		s.thrown[weapon] = now() + 120
		s.throws[weapon] = n
		if gone > 0 then
			Core.inventory.remove(c.inventory, item, gone)
		end
		return
	end
	local kind = kind_of(weapon)
	if not kind or not s.rounds or not s.rounds["kind " .. kind] then
		return
	end
	if strict() then
		return hear(source, s, c, weapon, kind, n, XEL.int(seq, 0), XEL.int(low, 0, 9999))
	end
	local old = known(c, kind)
	if old == nil or n < old or n <= 500 and Core.counter.rounds(source, c) then
		note(c, kind, n)
	end
end)

net.on("xel:rounds:have", function(source, id, have, most)
	local a = asked[source]
	if a and a.id == id then
		asked[source] = nil
		a.resolve(XEL.int(have, 0, 9999), XEL.int(most, 0, 9999))
	end
end)

-- Waits. How many rounds are in the gun in their hand, and how many it takes. Nothing when their game can't say.
local function ask(source: number): (number?, number?)
	return XEL.await(function(resolve)
		local id = tostring(now()) .. "-" .. source
		asked[source] = { id = id, resolve = resolve }
		net.emit(source, "xel:rounds:ask", id)
		set_timeout(3000, function()
			local a = asked[source]
			if a and a.id == id then
				asked[source] = nil
				resolve(nil, nil)
			end
		end)
	end)
end

-- Waits. Rounds of this slot into the gun in the hand, as many as it takes. How many went in, or nil and why.
function Rounds.load(source: number, c, slot: number): (number?, string?)
	local item = c.inventory.items[slot]
	local use = item and Core.registry.uses[item.name]
	local kind = use and use.ammo
	local weapon = Core.weapons.inHand(source)
	if not kind or kind_of(weapon) ~= kind or not Core.weapons.theirs(c, weapon) then
		return nil, "other_gun"
	end
	local name = item.name
	local have, most = ask(source)
	if not have or not most then
		return nil, "timeout"
	end
	-- After a wait: still them, with that gun in the hand and the rounds in that slot?
	local s = Core.sessions[source]
	item = c.inventory.items[slot]
	if not s or s.character ~= c or not item or item.name ~= name or Core.weapons.inHand(source) ~= weapon then
		return nil, "other_gun"
	end
	local n = math.min(most - have, item.count, 500)
	if n < 1 then
		return nil, "gun_full"
	end
	local ok, why = Core.inventory.remove(c.inventory, name, n, slot)
	if not ok then
		return nil, why
	end
	-- Counted from what we know, not from what their game says it has.
	local total = math.min(have, known(c, kind) or (if strict() then 0 else have)) + n
	-- Rounds of the game's own among them stay out, unless they may have been bought just now: `hear` finds out.
	local claimed = s.roundsClaims and s.roundsClaims[kind]
	local bought = not strict() or claimed or Core.counter.near(source) or Core.counter.rounds(source, c, kind)
	note(c, kind, total)
	s.rounds = s.rounds or {}
	s.rounds[weapon], s.rounds["kind " .. kind] = true, true
	tell(source, s, weapon, kind, if bought then have + n else total)
	return n
end

on("player_left", function(p)
	asked[p.id] = nil
end)
