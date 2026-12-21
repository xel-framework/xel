-- What lies on the ground: things somebody has dropped, for whoever comes by. A pile is an inventory like a stash, with
-- a spot instead of a name, so what goes in and out of it follows the same rules. It is kept in memory only: after a
-- while, or a restart, it is gone.

local Drops = {}
Core.drops = Drops

local REACH = 2.5 -- metres from a pile to take from it; the position is a moment old
local JOIN = 1.5 -- dropped this close to a pile: onto it
local SEEN = 10 -- metres: further piles are nobody's business, and no game is told of them
local MOST_SEEN, MOST = 8, 300 -- piles one game is told of, and on the whole server
local BAG_DAYS = 3 -- a bag nobody has taken lies there that long

local piles = {} -- number -> {id, x, y, z, zone, inv, by, at}
local last = 0

local function settings()
	return Config.inventory.drop or {}
end

function Drops.enabled(): boolean
	return settings().enabled ~= false
end

-- The bag a pile is, or nil: one lies on its own, and nothing else is put onto it.
local function bag_of(pile)
	return Core.inventory.bag(pile.inv)
end

local function nearest(pos, zone, reach: number)
	local best, least = nil, reach
	for _, pile in piles do
		local d = pile.zone == zone and not bag_of(pile) and XEL.distance(pile, pos)
		if d and d <= least then
			best, least = pile, d
		end
	end
	return best
end

-- What the key does there: "Pick up: Water ×2".
local function prompt_of(pile): string
	local kinds, one = 0, nil
	for _, item in pile.inv.items do
		kinds += 1
		one = item
	end
	if kinds ~= 1 then
		return L("drop.look", { count = kinds })
	end
	local def = Core.shared.items[one.name]
	local text = (def and def.label or one.name) .. (one.count > 1 and ` ×{one.count}` or "")
	return L("drop.take", { what = text })
end

-- The resource xel_ground puts an object there for each pile. Without it there is the prompt alone.
local shown = ""
local function show(again: boolean?)
	local list, key = {}, {}
	for _, pile in piles do
		if not pile.zone or pile.zone == 0 then -- an object is there for everyone, whatever world they are in
			local kinds, one = 0, nil
			for _, item in pile.inv.items do
				kinds += 1
				one = item.name
			end
			local item = kinds == 1 and one or nil
			table.insert(list, { id = pile.id, x = pile.x, y = pile.y, z = pile.z, item = item })
			table.insert(key, `{pile.id}{item or ""}`)
		end
	end
	table.sort(key)
	local now_ = table.concat(key, "|")
	if (now_ ~= shown or again) and call("xel_ground", "show", list) then
		shown = now_
	end
end
provide("dropsAgain", function()
	show(true)
	return true
end)
set_timeout(1000, function()
	show(true) -- this resource was started again: what lay there before is gone
end)

local soon = false
local function tell_soon()
	if not soon then
		soon = true
		set_timeout(100, function()
			soon = false
			show()
			Drops.tell()
		end)
	end
end

-- A bag may hold all somebody has, so unlike other things it is still there after a restart. Written down together with
-- the pockets it left.
local unknown = {} -- bags whose item this server doesn't have now: written down again, for when it does
local function keep_bags()
	local list = table.clone(unknown)
	for _, pile in piles do
		local item = bag_of(pile)
		if item then
			table.insert(list, { x = pile.x, y = pile.y, z = pile.z, zone = pile.zone, by = pile.by, since = pile.since,
				name = item.name, uid = item.uid, metadata = item.metadata })
		end
	end
	Core.setSetting("bags", if #list > 0 then list else nil)
end

local function remove(pile)
	piles[pile.id] = nil
	Core.inventory.gone(pile.inv)
	if pile.since then
		keep_bags()
	end
	tell_soon()
end

-- A new pile, not yet among the others.
local function pile_at(pos, zone, by: string)
	last += 1
	local id = last
	local inv = Core.inventory.fresh("ground:" .. id, { label = L("drop.label"), slots = 20, maxWeight = 100000 })
	local pile = { id = id, x = pos.x, y = pos.y, z = pos.z, zone = zone, inv = inv, by = by, at = now() }
	inv.onGround = function()
		if piles[id] and next(inv.items) == nil then
			remove(pile)
		else
			tell_soon()
		end
	end
	return pile
end

-- Waits. The bags that lay there before the server was started again.
function Drops.load()
	for _, b in Core.getSetting("bags") or {} do
		local def = type(b) == "table" and b.x and Core.shared.items[b.name]
		if def == nil then
			table.insert(unknown, b)
		elseif def and def.holds then
			local pile = pile_at(b, b.zone, b.by)
			pile.since = b.since or os.time()
			if Core.inventory.back(pile.inv, b) then
				piles[pile.id] = pile
			else
				Core.inventory.gone(pile.inv)
			end
		end
	end
	keep_bags()
	tell_soon()
end

-- Each player's game gets the piles around them, and only when those change.
function Drops.tell()
	for source, s in Core.sessions do
		local p = s.character and player(source)
		if p and p.pos then
			local near = {}
			for _, pile in piles do
				local d = pile.zone == p.zone and XEL.distance(pile, p.pos)
				if d and d <= SEEN then
					table.insert(near, { pile = pile, d = d })
				end
			end
			table.sort(near, function(a, b)
				return a.d < b.d
			end)
			local list, key = {}, {}
			for i = 1, math.min(#near, MOST_SEEN) do
				local pile = near[i].pile
				local prompt = prompt_of(pile)
				list[i] = { id = pile.id, x = pile.x, y = pile.y, z = pile.z, prompt = prompt }
				key[i] = pile.id .. prompt
			end
			table.sort(key)
			local now_ = table.concat(key, "|")
			local before = s.piles
			-- A character that has just come has seen nothing yet.
			if not before or before.character ~= s.character or before.key ~= now_ then
				if before or now_ ~= "" then
					net.emit(source, "xel:client:drops", list)
				end
				s.piles = { character = s.character, key = now_ }
			end
		end
	end
end

-- Once a second.
function Drops.look()
	local life = math.max(1, tonumber(settings().minutes) or 15) * 60
	for _, pile in table.clone(piles) do
		local over = if pile.since then os.time() - pile.since > BAG_DAYS * 86400 else now() - pile.at > life
		if over and next(pile.inv.viewers) == nil then
			remove(pile)
		end
	end
	Drops.tell()
end

-- Part or all of a slot of their pockets, to the ground where they stand.
function Drops.put(source: number, c, slot: any, count: any)
	local p = player(source)
	if not Drops.enabled() then
		return nil -- their screen doesn't offer it
	elseif not p or not p.pos then
		return nil, "offline"
	elseif type(p.car) == "table" then
		return nil, "not_in_car"
	elseif Core.places.at(p.pos) then
		return nil, "place_here"
	end
	local item = type(slot) == "number" and c.inventory.items[slot]
	local def = item and Core.shared.items[item.name]
	local bag = def ~= nil and def.holds ~= nil
	local pile = not bag and nearest(p.pos, p.zone, JOIN)
	if pile then
		local ok, why = Core.inventory.give(c.inventory, slot, pile.inv, count)
		if ok then
			pile.at = now()
		end
		return ok, why
	end
	local all, mine = 0, 0
	for _, other in piles do
		all += 1
		mine += other.by == c.citizenid and 1 or 0
	end
	if all >= MOST or mine >= math.max(1, tonumber(settings().perPlayer) or 8) then
		return nil, "too_many_drops"
	end
	pile = pile_at(p.pos, p.zone, c.citizenid)
	local ok, why = Core.inventory.give(c.inventory, slot, pile.inv, count)
	if not ok then
		Core.inventory.gone(pile.inv)
		return nil, why
	end
	piles[pile.id] = pile
	if bag then
		pile.since = os.time()
		keep_bags()
		Core.anims.play(source, "bag_down")
	end
	tell_soon()
	return true
end

-- A bag on the ground: look into it where it lies, or take it as it is.
local function at_bag(source: number, c, pile, bag)
	local spot = { x = pile.x, y = pile.y, z = pile.z }
	local function still(): boolean
		local item = piles[pile.id] == pile and bag_of(pile)
		return item ~= nil and item ~= false and item.uid == bag.uid
	end
	local function here(): boolean
		local s2, c2 = Core.inventory.hands(source)
		local p = player(source)
		return s2 ~= nil and c2 == c and still() and p ~= nil and p.pos ~= nil and p.zone == pile.zone
			and type(p.car) ~= "table" and XEL.distance(p.pos, spot) <= REACH + 1
	end
	XEL.thread(function()
		local me = XEL.getPlayer(source)
		local def = Core.shared.items[bag.name]
		local picked = me and me:menu({ title = def and def.label or bag.name, items = {
			{ label = L("drop.bag_open"), icon = "search", value = "open" },
			{ label = L("drop.bag_take"), icon = "plus", value = "take" },
		} })
		if not picked then
			return
		elseif not here() then
			return Core.tell(source, "error.too_far", nil, "error")
		end
		if picked == "take" then
			local _, slot = bag_of(pile)
			local ok, why = Core.inventory.give(pile.inv, slot, c.inventory)
			if ok then
				Core.anims.play(source, "bag_up")
			else
				Core.tell(source, "error." .. why, nil, "error")
			end
			return
		end
		local inside, why = Core.inventory.contents(bag)
		if not inside then
			return Core.tell(source, "error." .. why, nil, "error")
		elseif here() then
			Core.inventory.open(source, inside, false, { at = spot, zone = pile.zone, reach = REACH + 1, still = still })
		end
	end)
end

-- The key was pressed at a pile: the only thing on it goes straight into their pockets, else they look through it.
net.on("xel:drop:take", function(source, id)
	local s, c = Core.inventory.hands(source)
	local pile = type(id) == "number" and piles[id]
	if not s or not pile or not XEL.cooldown(source, "pickup", 0.4) then
		return
	end
	local p = player(source)
	if not p or not p.pos or p.zone ~= pile.zone or XEL.distance(p.pos, pile) > REACH then
		return Core.tell(source, "error.too_far", nil, "error")
	elseif type(p.car) == "table" then
		return Core.tell(source, "error.not_in_car", nil, "error")
	end
	local slot = next(pile.inv.items)
	local bag = bag_of(pile)
	if bag then
		return at_bag(source, c, pile, bag)
	end
	if slot and next(pile.inv.items, slot) == nil then
		local ok, why = Core.inventory.give(pile.inv, slot, c.inventory)
		if ok then
			return
		end
		Core.tell(source, "error." .. why, nil, "error")
	end
	Core.inventory.open(source, pile.inv, false, { at = { x = pile.x, y = pile.y, z = pile.z }, zone = pile.zone, reach = REACH + 1 })
end)
