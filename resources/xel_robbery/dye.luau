-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Dye packs, and the jammer that keeps them quiet. The money of a step with `dye` comes in a sealed bag. What is in it,
-- the money and perhaps a pack, is in the item's own data, which the core shows to no player's game. It leaves the pockets
-- by that very data, in one step with its money: one bag never pays twice, nor for another.

local BAG, DYED, JAMMER = "robbery_moneybag", "robbery_dyedmoney", "dyejammer"

Dye = {}

local say = Robbery.say

local function here(p): boolean
	return p.source ~= nil and XEL.getPlayer(p.source) == p
end

local run, count = string.format("%x%05x", os.time(), math.random(0, 0xFFFFF)), 0

-- What `player:exchange` gives for `money` taken at `place`. `chance`: that a pack is inside.
function Dye.bag(money: number, chance: number, place)
	count += 1
	return {
		name = BAG,
		count = 1,
		metadata = {
			bag = `{run}-{count}`,
			money = money,
			dye = math.random() < chance,
			x = math.floor(place.x), y = math.floor(place.y), z = math.floor(place.z),
		},
	}
end

-- Waits. The bags in their pockets: number -> {slot, metadata}. Nil when the core doesn't answer.
local function carried(p)
	local pockets = p:getInventory()
	if not pockets then
		return nil
	end
	local list = {}
	for _, item in pockets.items do
		if item.name == BAG and item.metadata and item.metadata.bag then
			list[item.metadata.bag] = { slot = item.slot, metadata = item.metadata }
		end
	end
	return list
end

local function taking(bag)
	return { { name = BAG, count = 1, slot = bag.slot, metadata = bag.metadata } }
end

---------------------------------------------------------------------------
-- The jammer
---------------------------------------------------------------------------

local running = {} -- citizen id -> when the battery is empty

local function runs(p): boolean
	return (running[p.citizenid] or 0) > now()
end

-- Their own jammer, or that of someone close.
local function jammed(p): boolean
	if runs(p) then
		return true
	end
	for _, other in XEL.nearbyPlayers(p.source, Config.jammer.range) do
		if runs(other) then
			return true
		end
	end
	return false
end

if Config.holdups then
	XEL.registerUsableItem(JAMMER, function(p, item)
		if p.metadata.isDead or p.metadata.cuffed then
			return p:notify(say("unable"), "error")
		elseif runs(p) then
			return p:notify(say("jammerAlready"), "warning")
		end
		local id, seconds = p.citizenid, Config.jammer.seconds
		local ends = now() + seconds
		running[id] = ends -- before the wait: a second one isn't used up beside it
		if not p:removeItem(JAMMER, 1, item.slot) then
			running[id] = nil
			return p:notify(say("bagFailed"), "error")
		end
		p:notify(say("jammerOn", { seconds = seconds }), "success", 8000)
		set_timeout(seconds * 1000, function()
			if running[id] == ends then
				running[id] = nil
				local owner = XEL.getPlayerByCitizenId(id)
				if owner then
					owner:notify(say("jammerOff"), "warning")
				end
			end
		end)
	end)
end

---------------------------------------------------------------------------
-- The packs
---------------------------------------------------------------------------

local fuses = {} -- number of the bag -> when it goes off

-- Waits. Nothing is told before the bag is really dyed.
local function burst(p, bag)
	local at = p:position()
	local near = XEL.nearbyPlayers(p.source, Config.dye.hearing)
	local ok = p:exchange({ take = taking(bag), give = { { name = DYED, count = 1 } } }, "Dye pack")
	if not ok then
		return -- it left their pockets meanwhile, or the core is slow: looked at again in a second
	end
	fuses[bag.metadata.bag] = nil
	p:notify(say("dyeBurst"), "error", 8000)
	for _, other in near do
		other:notify(say("dyeSeen", { name = p.fullname }), "warning", 8000)
	end
	if Config.dye.tellPolice and at then
		Robbery.ring({ x = at.x, y = at.y, z = at.z, label = say("dyeMap") }, say("dyeAlarm"), say("dyeMap"))
	end
end

-- Packs that left the robbery tick, unless a jammer is close. Putting the bag away doesn't gain time: a fuse that ran
-- out meanwhile goes off in the next pockets.
local function listen(p)
	local list = carried(p)
	if not list or not here(p) then
		return
	end
	for id, bag in list do
		if not bag.metadata.dye then
			continue
		end
		local at = p:position()
		if jammed(p) then
			fuses[id] = nil
		elseif fuses[id] then
			if now() >= fuses[id] then
				burst(p, bag)
				if not here(p) then
					return
				end
			end
		elseif at and XEL.distance(at, bag.metadata) > Config.dye.range then
			fuses[id] = now() + Config.dye.fuse
			p:notify(say("dyeTicks", { seconds = Config.dye.fuse }), "warning", 8000)
		end
	end
end

local listening = {}
set_interval(1000, function()
	for _, p in XEL.getPlayers() do
		local id = p.citizenid
		if p:itemCount(BAG) > 0 and not listening[id] then
			listening[id] = true
			XEL.thread(function()
				local ok, reason = pcall(listen, p)
				listening[id] = nil
				if not ok then
					error(reason, 0)
				end
			end)
		end
	end
end)

---------------------------------------------------------------------------
-- Opening a bag
---------------------------------------------------------------------------

local function can_open(p): boolean
	if not here(p) then
		return false
	elseif not Robbery.able(p) then
		p:notify(say("notAble"), "error")
		return false
	end
	return true
end

-- Waits.
local function open(p, id: string)
	-- Asked for every bag, so that the question doesn't tell which have a pack.
	if not jammed(p) and (not p:confirm(say("openTitle"), say("openText")) or not can_open(p)) then
		return
	end
	local done = p:progress({
		label = say("opening"),
		ms = Config.dye.openMs,
		stop = function()
			return not here(p) or not Robbery.able(p)
		end,
	})
	if not done or not can_open(p) then
		return
	end
	local list = carried(p)
	if not here(p) then
		return
	end
	local bag = list and list[id]
	if not bag then
		return p:notify(say("bagGone"), "error")
	elseif bag.metadata.dye and not jammed(p) then
		return burst(p, bag)
	end
	local money = bag.metadata.money
	local ok, reason = p:exchange({ take = taking(bag), money = money, account = "dirty" }, "Robbery: bag")
	if not ok then
		return p:notify(say("failed", { reason = Robbery.reason(reason) }), "error")
	end
	fuses[id] = nil
	p:notify(say("bagOpened", { money = XEL.money(money) }), "success")
end

local opening = {}
XEL.registerUsableItem(BAG, function(p, item)
	local id = item.metadata and item.metadata.bag
	if not id then
		return p:notify(say("bagEmpty"), "warning") -- one from staff
	elseif opening[p.citizenid] or not can_open(p) then
		return
	end
	local citizen = p.citizenid
	opening[citizen] = true
	local ok, reason = pcall(open, p, id)
	opening[citizen] = nil
	if not ok then
		error(reason, 0)
	end
end)
