-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The counter of the game's own gun shops, with `Config.money.game`: a gun paid there comes to the pockets as XEL's item.
-- The game puts it in a locker of its own, which only the player's game can read: that one says what is new there
-- (client/counter.luau). It is only their game's word, so it is worth nothing without a payment, and that is known here, by
-- what left the accounts (wallet.luau). At one of the city's gun shops (config/cityshops.luau), and for a price that is one
-- (`weapons.counter`), the gun comes as the item. Else the money goes back where it came from.
-- What this server doesn't sell them isn't shown there at all, and the rest has this server's price, where the platform can
-- do it (`shop.hide`, `shop.price`).

local Counter = {}
Core.counter = Counter

local THERE, GONE = 40, 50 -- metres from a gun shop: at it, and away again
local TOGETHER = 20 -- seconds: what was paid that long ago can still be for a gun that is new in the locker
-- A gun that comes to the hand, where their game can't read the locker or away from those shops. Only the last purchase,
-- within BACK seconds, for a gun that has just come to the hand (one that stays there would make every purchase free).
local BACK = 180
local MOST_BACK, AGAIN = 25000, 600 -- money back up to so much, and away from those shops once in so many seconds a gun

-- A gun is two things in the game's shop: the gun, whose price is taken, and its plain look, whose price is shown. Both are
-- set, or a player pays another price than the one they read. Seen in the game on build 1.0.2.1; the stun gun has none.
local LOOK = {
	["362c337e"] = "c4eef685", ["b46f4efe"] = "da862409", ["5875b5dc"] = "8926a49b", ["58a6daa2"] = "c8a93ddc",
	["63701876"] = "3ca840bd", ["9fcad864"] = "b20f551e", ["a0f6d6a7"] = "b4728725", ["29eb8ae0"] = "f953c2db",
	["b0942fb7"] = "7ddb40fe", ["40c2bfb8"] = "a286d3ba", ["63900e61"] = "bcd9891e", ["796a1f2a"] = "0c7ed785",
	["a96d4140"] = "d964b0e1", ["241c85a2"] = "d01bfe8c", ["817f229b"] = "37997652", ["9b877501"] = "7cbc35a1",
	["edda1bf8"] = "7d2c4648", ["42a2194a"] = "22b49bd0", ["3b209582"] = "75c8891d", ["5ea6e528"] = "e3124708",
	["78f78bad"] = "bd4cc99d", ["5dd5e66d"] = "74890579", ["01b42dd9"] = "7b0b69c1", ["298d4e30"] = "ca5732be",
	["1cdd313e"] = "f1ed4101", ["d20c3144"] = "6b9f99fb", ["b371b958"] = "5c7b1989", ["5694b416"] = "ce281f65",
	["77080f3e"] = "7334ba7d", ["e685e32f"] = "b5704d02", ["acbf3e81"] = "388f0b4f", ["cf339c0d"] = "14212680",
	["f238661c"] = "5e3316e5", ["73c0e6bd"] = "33a00291", ["6ee185ac"] = "20e33e89", ["dd26fa33"] = "6264c1df",
	["3a7f4de1"] = "e05085ec", ["f6a49c8c"] = "d9140c1b", ["2e40179c"] = "afc4ab95", ["218cbd7d"] = "14d0f57d",
	["a4c51aae"] = "4bca61cf", ["8a47693c"] = "d4ca8a71", ["62315124"] = "e0a915ad", ["13a8dc79"] = "d7979509",
	["3db03763"] = "cf5303f3", ["c4e9d4ed"] = "11e019aa", ["2f824957"] = "a10ab209", ["f6f083a9"] = "8b6e8985",
	["d1882243"] = "25a22ed2", ["f2fb85f4"] = "a1bf5c2b", ["9a605b86"] = "28dbdbe2", ["7115d13a"] = "8a61ac9b",
	["1fef3cbd"] = "ba673de7", ["9c7767fe"] = "96642ad7",
}

local bought = {} -- player number -> what they paid the game's shops lately: a list of {citizenid, cash, bank, at}
local visits = {} -- player number -> who is at a gun shop: {stock, sent?, reads?, fresh, told?}
local given_back = {} -- citizenid -> {gun = when}
local shopped = {} -- player number -> {citizenid, at}: their last payment at a gun shop
local ROUNDS = 900 -- seconds after it in which more rounds in a gun can be the ones they bought there

local function playing(source: number)
	local s = Core.sessions[source]
	return s and s.stage == "playing" and s.character or nil
end

local function on(): boolean
	return Config.money.game and Config.weapons.strip ~= false
end

-- The gun shop of the city within `reach` of them: what its shelf is called in xel_shops, or false.
local function shop_near(source: number, reach: number): any
	local p = player(source)
	for _, kind in p and p.pos and Config.cityShops or {} do
		if kind.id == "guns" then
			for _, at in kind.at do
				if XEL.distance(p.pos, { x = at[1], y = at[2], z = at[3] }) <= reach then
					return kind.data and kind.data.stock or "guns"
				end
			end
		end
	end
	return false
end

local shelves = {} -- a shelf's name -> {list, at}
-- The weapons xel_shops sells there: a weapon -> {price, licence?, item}. Nil without xel_shops, or with no such shelf.
-- Throwables aren't: they are counted, not owned (rounds.luau).
local function shelf(stock: string)
	local known = shelves[stock]
	if not known or now() - known.at > 10 then
		known = { at = now() }
		shelves[stock] = known
		local list = call("xel_shops", "shelf", stock)
		if type(list) == "table" then
			known.list = {}
			for item, line in list do
				local def = Core.shared.items[item]
				local w = def and def.weapon and Config.weaponHashes[def.weapon]
				if w and not w.thrown then
					known.list[def.weapon] = { price = line.price, licence = line.licence, item = item }
				end
			end
		end
	end
	return known.list
end

local function licensed(c, line): boolean
	return not line.licence or type(c.metadata.licences) == "table" and c.metadata.licences[line.licence] and true or false
end

-- Whether what was paid buys this gun here (`stock`: at a gun shop), and what they lack for it.
local function sells(c, name: string?, paid: number, stock: any): (boolean, string?)
	local least = Config.weapons.counter
	if type(least) ~= "number" or not name or not stock then
		return false
	end
	local list = shelf(stock)
	if not list then
		return paid >= 100 -- no price to compare with: at least not that of a drink
	end
	local line = list[name]
	if not line or paid < line.price * least then
		return false
	elseif not licensed(c, line) then
		return false, "licence"
	end
	return true
end

-- The item, or the money. Whether it is the item.
local function settle(source: number, c, gun: number, name: string?, paid, stock: any): boolean
	local sum = paid.cash + paid.bank
	local yes, lacks = sells(c, name, sum, stock)
	if yes then
		local line = (shelf(stock) or {})[name]
		local item = line and line.item or name
		local ok, why = Core.inventory.add(c.inventory, item, 1)
		if ok then
			local def = Core.shared.items[item]
			print(`#{source} bought {item} at a counter of the game's for {XEL.money(sum)}`)
			Core.tell(source, "weapon.bought", { what = def and def.label or item, amount = XEL.money(sum) }, "success")
			return true
		end
		lacks = why
	end
	local mine = given_back[c.citizenid] or {}
	if sum > MOST_BACK or not stock and mine[gun] and now() - mine[gun] < AGAIN then
		return false
	end
	given_back[c.citizenid], mine[gun] = mine, now()
	for _, account in { "cash", "bank" } do
		if paid[account] > 0 then
			Core.money.add(c, account, paid[account], "the game: gun given back", "game")
		end
	end
	Core.tell(source, if lacks == "licence" then "weapon.unlicensed" elseif lacks then "weapon.noRoom" else "weapon.refunded",
		{ amount = XEL.money(sum) }, "warning")
	return false
end

-- What they paid within so many seconds, taken off the list: all of it, or the last purchase only. Nil when there is none.
local function purse(source: number, c, seconds: number, last: boolean?)
	local paid, some, kept = { cash = 0, bank = 0 }, false, {}
	local list = bought[source] or {}
	for i = #list, 1, -1 do
		local b = list[i]
		if b.citizenid == c.citizenid and now() - b.at <= seconds and not (last and some) then
			paid.cash += b.cash
			paid.bank += b.bank
			some = true
		elseif now() - b.at <= BACK then
			table.insert(kept, 1, b)
		end
	end
	if not some then
		return nil
	end
	bought[source] = if last then {} else kept
	return paid
end

-- wallet.luau: that much left their accounts in the game's own shops.
function Counter.paid(source: number, c, cash: number, bank: number)
	local list = bought[source] or {}
	table.insert(list, { citizenid = c.citizenid, cash = cash, bank = bank, at = now() })
	if #list > 20 then
		table.remove(list, 1)
	end
	bought[source] = list
	if visits[source] then
		shopped[source] = { citizenid = c.citizenid, at = now() }
	end
end

-- meals.luau: whether they paid something in the game's own shops within so many seconds. The last payment, which is for
-- nothing else from then on. `least`: a smaller one isn't for this, and stays. The payment ({cash, bank}), or nil.
function Counter.spent(source: number, c, seconds: number, least: number?)
	local list = bought[source] or {}
	for i = #list, 1, -1 do
		local b = list[i]
		if b.citizenid == c.citizenid and now() - b.at <= seconds and b.cash + b.bank >= (least or 0) then
			table.remove(list, i)
			return b
		end
	end
	return nil
end

-- For other resources (rpc.luau): what they have just paid in the game's own shops becomes this item, or goes back where it
-- came from when there is no room for it. True, or nil and "not_paid" (nothing was, or not so much), or why it can't be added.
function Counter.item(c, name: string, metadata, least: number?)
	if not Core.shared.items[name] then
		return nil, "unknown_item"
	end
	local paid = c.source and Counter.spent(c.source, c, TOGETHER, XEL.int(least, 0) or 0)
	if not paid then
		return nil, "not_paid"
	end
	local ok, why = Core.inventory.add(c.inventory, name, 1, metadata)
	if ok then
		return true
	end
	for _, account in { "cash", "bank" } do
		if paid[account] > 0 then
			Core.money.add(c, account, paid[account], "the game: no room", "game")
		end
	end
	return nil, why
end

-- rounds.luau: there are more rounds in a gun than before. Whether they can come from the shelf of a gun shop: the game sells
-- them for every gun they have at once, and those in a gun that isn't in the hand are only counted once it is.
function Counter.rounds(source: number, c): boolean
	local s = shopped[source]
	return s ~= nil and s.citizenid == c.citizenid and now() - s.at <= ROUNDS
end

-- weapons.luau: a gun that no item backs has just come to the hand, and is taken off it.
function Counter.hand(source: number, gun: number, name: string?)
	local visit = visits[source]
	if visit and visit.reads then
		return -- it is in the locker too, and told from there
	end
	set_timeout(1200, function() -- their game may tell the price a moment after the gun is in the hand
		local c = playing(source)
		local paid = c and purse(source, c, BACK, true)
		if paid then
			settle(source, c, gun, name, paid, shop_near(source, THERE))
		end
	end)
end

-- The guns that are new in the locker, bought together: what was paid is shared between them, as this server prices them.
local function settle_new(source: number, visit, again: boolean?)
	local c = playing(source)
	if visits[source] ~= visit or not c then
		return
	end
	local paid = purse(source, c, TOGETHER)
	if not paid and not again then
		set_timeout(3000, function() -- the price may be told later than the gun
			settle_new(source, visit, true)
		end)
		return
	end
	local fresh, list = visit.fresh, shelf(visit.stock) or {}
	visit.fresh = {}
	local all, left = 0, #fresh
	for _, gun in fresh do
		all += list[gun.name] and list[gun.name].price or 1000
	end
	local rest = paid and table.clone(paid)
	for _, gun in fresh do
		local part = { cash = 0, bank = 0 }
		left -= 1
		for account, amount in paid or {} do
			local share = if left == 0 then rest[account] else math.floor(amount * (list[gun.name] and list[gun.name].price or 1000) / all)
			part[account] = share
			rest[account] -= share
		end
		if not paid or not settle(source, c, gun.number, gun.name, part, visit.stock) then
			net.emit(source, "xel:counter:drop", gun.number)
		end
	end
end

-- Their game: this gun is new in the locker.
net.on("xel:counter:new", function(source, gun)
	local visit, c = visits[source], playing(source)
	gun = XEL.int(gun, 1, 4294967295)
	if not visit or not c or not gun or #visit.fresh >= 10 then
		return
	end
	local name = Core.weapons.named(string.format("%08x", gun))
	if name and Core.weapons.theirs(c, name) and not (bought[source] and bought[source][1]) then
		return -- one XEL gave them
	end
	table.insert(visit.fresh, { number = gun, name = name })
	if #visit.fresh == 1 then
		set_timeout(1500, function()
			settle_new(source, visit)
		end)
	end
end)

-- Their game can read the locker.
net.on("xel:counter:reads", function(source)
	if visits[source] then
		visits[source].reads = true
	end
end)

-- What a gun shop of the game's doesn't show them: what this server doesn't sell there, and what they have no licence for.
-- And the price of the rest, by its number.
local function hidden(c, stock: string): ({ string }, boolean, { [string]: number })
	local list, off, unlicensed, prices = shelf(stock), {}, false, {}
	local none = type(Config.weapons.counter) ~= "number" -- no gun of the counter counts
	if not list and not none then
		return off, false, prices
	end
	for name, w in Config.weaponHashes do
		local line = not none and list[name]
		if not line then
			table.insert(off, w.hash)
		elseif not licensed(c, line) then
			unlicensed = true
			table.insert(off, w.hash)
		else
			prices[w.hash] = line.price
			if LOOK[w.hash] then
				prices[LOOK[w.hash]] = line.price
			end
		end
	end
	table.sort(off)
	return off, unlicensed, prices
end

local function pockets(c): { string }
	local list = {}
	for name, w in Config.weaponHashes do
		if Core.weapons.theirs(c, name) then
			table.insert(list, w.hash)
		end
	end
	table.sort(list)
	return list
end

-- Tells their game that a gun shop is near, what it hides and which guns are theirs, and the prices; again when any of it changes.
local function look(source: number, c)
	local visit = visits[source]
	local stock = shop_near(source, if visit then GONE else THERE)
	if not stock then
		if visit then
			visits[source] = nil
			net.emit(source, "xel:counter", false, {}, pockets(c), {})
		end
		return
	end
	if not visit then
		visit = { stock = stock, fresh = {} }
		visits[source] = visit
	end
	local off, unlicensed, prices = hidden(c, stock)
	local theirs = pockets(c)
	local tags = {}
	for hash, price in prices do
		table.insert(tags, hash .. "=" .. price)
	end
	table.sort(tags)
	local state = table.concat(off, " ") .. "/" .. table.concat(theirs, " ") .. "/" .. table.concat(tags, " ")
	if visit.sent ~= state then
		visit.sent = state
		net.emit(source, "xel:counter", true, off, theirs, prices)
	end
	if unlicensed and not visit.told then
		visit.told = true
		Core.tell(source, "weapon.counterLicence", nil, "info")
	end
end

set_interval(1000, function()
	if not on() then
		return
	end
	for source, s in Core.sessions do
		local c = playing(source)
		if c and s.settled then
			look(source, c)
		else
			visits[source] = nil
		end
	end
end)

on("player_left", function(p)
	local source = type(p) == "table" and p.id or p
	bought[source], visits[source], shopped[source] = nil, nil, nil
end)
