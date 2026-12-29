-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own food and drink as items (config/meals.luau), where the platform can put one in the hand
-- (`ped.hold_item`, client/meals.luau).
--
-- Out of the pockets: their game takes it in hand, then the item goes. What the item gives comes a part with
-- each bite, and the rest once it is finished.
-- From a shelf of the game's: their game says what is in the hand. That is only its word, so it is worth nothing without a
-- payment, which is known here (wallet.luau, counter.luau): one payment, one item.

local Meals = {}
Core.meals = Meals

local PAID = 20 -- seconds: a payment that long ago can still be for what has just come to the hand
local BITES = 5 -- parts of what an item gives: one a bite or a sip
local LONGEST = 900 -- seconds one thing can be eaten for

local WAYS = { fruit = true, bar = true, bag = true, sandwich = true, taco = true, can = true, water = true,
	large_bottle = true, bottle = true, glass = true, cup = true, generic = true }
local things = {} -- the game's thing -> {item, way, price?, unpaid?}
local first = {} -- item -> the thing it comes out as

for i, line in Config.meals or {} do
	local item, way = line[1], line[2]
	if type(item) ~= "string" or not WAYS[way] or #line < 3 then
		print(`config/meals.luau: line {i} is \{ item, way it is held, things of the game's... }`)
		continue
	end
	local price = line.price
	if price ~= nil and (type(price) ~= "number" or not (price > 0 and price < 1e6)) then
		print(`config/meals.luau: line {i}: price is a number of dollars above 0`)
		price = nil
	end
	for n = 3, #line do
		local thing = line[n]
		if type(thing) == "string" and #thing == 8 and not thing:find("%X") then
			things[thing] = things[thing] or { item = item, way = way, price = price, unpaid = price and line.unpaid == true }
			first[item] = first[item] or thing
		else
			print(`config/meals.luau: "{tostring(thing)}" isn't a thing of the game's (8 hex digits)`)
		end
	end
end

local able = {} -- player number -> true: their game can hold them
local asked = {} -- player number -> what their game was asked to take in hand: {id, slot, name, use, done}
local meals = {} -- citizenid -> what they eat: {use, bites, at}
local taken = {} -- player number -> what came to the hand from elsewhere: {thing, at}
local ids = 0

local function playing(source: number)
	local s = Core.sessions[source]
	return s and s.stage == "playing" and s.character or nil
end

net.on("xel:meal:able", function(source)
	able[source] = true
end)

on("xel:playerUnloaded", function(source)
	local c = Core.sessions[source] and Core.sessions[source].character
	if c then
		meals[c.citizenid] = nil
	end
	asked[source], taken[source] = nil, nil
end)
on("player_left", function(p)
	local source = p.id
	able[source], asked[source], taken[source] = nil, nil, nil
end)

-- inventory.luau: an item is used. True: their game is asked to take it in hand, and `done(held)` is called with whether it
-- did. False: not something of the game's, or their game can't.
function Meals.start(source: number, item, use, done: (boolean) -> ()): boolean
	local meta = item.metadata
	local thing = type(meta) == "table" and type(meta.game) == "string" and things[meta.game] and meta.game or first[item.name]
	local t = thing and things[thing]
	if not t or not able[source] then
		return false
	end
	ids += 1
	local ask = { id = ids, use = use, done = done }
	asked[source] = ask
	net.emit(source, "xel:meal:hold", ask.id, thing, t.way)
	set_timeout(6000, function() -- no answer: nothing was used
		if asked[source] == ask then
			asked[source] = nil
		end
	end)
	return true
end

net.on("xel:meal:held", function(source, id, held)
	local ask = asked[source]
	local c = playing(source)
	if not c or not ask or ask.id ~= id then
		return
	end
	asked[source] = nil
	if held == "busy" then
		return Core.tell(source, "meal.busy", nil, "error")
	end
	ask.done(held == true)
end)

-- The item is gone from the pockets and in the hand: what it gives comes with the bites.
function Meals.begin(c, use)
	meals[c.citizenid] = { use = use, bites = 0, at = now() }
end

-- It couldn't be taken from the pockets after all.
function Meals.away(source: number)
	net.emit(source, "xel:meal:put")
end

-- `upto`: how many of its parts they have had by now.
local function feed(c, meal, upto: number)
	for _, need in { "hunger", "thirst" } do
		local whole = tonumber(meal.use[need])
		if whole then
			local more = math.round(whole * upto / BITES) - math.round(whole * meal.bites / BITES)
			if more ~= 0 then
				Core.characters.addMeta(c, need, more, 0, 100)
			end
		end
	end
	meal.bites = upto
end

-- life.luau: they ate or drank some. True: it is an item's, and was counted here.
function Meals.bite(source: number, c): boolean
	taken[source] = nil -- eaten at once: it doesn't go to the pockets any more
	local meal = meals[c.citizenid]
	if not meal or now() - meal.at > LONGEST then
		return false
	end
	if meal.bites < BITES then
		feed(c, meal, meal.bites + 1)
	end
	return true
end

-- The hand is empty again. The last bite can be told just after.
net.on("xel:meal:done", function(source)
	taken[source] = nil
	local c = playing(source)
	local meal = c and meals[c.citizenid]
	if meal then
		set_timeout(3000, function()
			if meals[c.citizenid] == meal then
				if meal.bites > 0 and playing(source) == c then
					feed(c, meal, BITES) -- the item is gone, so all it gives is theirs
				end
				meals[c.citizenid] = nil
			end
		end)
	end
end)

-- What tells it from the plain item of its kind, or nil.
local function mark_of(thing: string)
	return if first[things[thing].item] ~= thing then { game = thing } else nil
end

-- Something of the game's is in the hand, and no item of ours: paid, it goes to the pockets. Their game puts it away first.
local function pocket(source: number, mine, tries: number)
	local c = playing(source)
	if taken[source] ~= mine or not c then
		return
	end
	local t = things[mine.thing]
	if t.unpaid then
		-- At once: who drinks it on the spot pays too.
		if not Core.money.remove(c, "cash", t.price, "the game: shop", "game") then
			return
		end
	elseif not Core.counter.spent(source, c, PAID, t.price) then
		if tries > 0 then
			set_timeout(1500, function() -- the price may be told later than the thing
				pocket(source, mine, tries - 1)
			end)
		end
		return
	end
	if not Core.inventory.fits(c.inventory, t.item, 1, mark_of(mine.thing)) then
		return Core.tell(source, "meal.noRoom", nil, "warning") -- it stays in the hand, to eat now
	end
	mine.paid = true
	net.emit(source, "xel:meal:put", mine.thing)
end

net.on("xel:meal:taken", function(source, thing)
	local c = playing(source)
	if not c or not Config.money.game or type(thing) ~= "string" or not things[thing] then
		return
	end
	local mine = { thing = thing, at = now() }
	taken[source] = mine
	pocket(source, mine, 2)
end)

net.on("xel:meal:away", function(source)
	local mine, c = taken[source], playing(source)
	if not c or not mine or not mine.paid then
		return
	end
	taken[source] = nil
	local item = things[mine.thing].item
	if Core.inventory.giveBack(c.inventory, item, 1, mark_of(mine.thing)) then -- paid: it is theirs, whatever came in meanwhile
		local def = Core.shared.items[item]
		Core.tell(source, "meal.pocketed", { what = def and def.label or item }, "success")
	end
end)
