-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own money is XEL's (`Config.money.game`, platform build 198 and later). The platform's `wallet` resource keeps
-- the cash and the bank of a player's game at the balances sent here, and tells what the game did with them by itself:
-- a shop, a pump, an ATM. That already happened in their game, and it is only their game's word: what goes down is
-- booked, what goes up is put back. Whatever comes, the answer is the balances as they are here.

local MOST = 1000000000 -- in one report
local reports = {} -- player number -> {since, count}
local waiting = {} -- player number -> true: balances about to go

local function playing(source: number)
	local s = Core.sessions[source]
	return s and s.stage == "playing" and s.character or nil
end

local function send(source: number)
	if waiting[source] then
		return
	end
	waiting[source] = true
	set_timeout(50, function() -- both halves of a transfer in one go
		waiting[source] = nil
		local c = playing(source)
		if c then
			net.emit(source, "wallet:accounts", { cash = c.money.cash, bank = c.money.bank })
		end
	end)
end

-- A gun bought at a counter of the game's: no item backs it, so weapons.luau takes it off the hand. What was paid is known
-- here, by what left the accounts. At one of the city's gun shops (config/cityshops.luau), and for a price that is one
-- (`weapons.counter`), the gun comes back as the item. Else the money does, where it came from. Only the last purchase,
-- within BACK seconds, for a gun that has just come to the hand (one that stays there would make every purchase free);
-- money back up to MOST_BACK, and away from those shops once in AGAIN seconds for the same gun.
local BACK, MOST_BACK, AGAIN, THERE = 180, 25000, 600, 40
local bought = {} -- player number -> {citizenid, cash, bank, at}
local given_back = {} -- citizenid -> {gun = when}

local function at_counter(source: number): boolean
	local p = player(source)
	for _, kind in p and p.pos and Config.cityShops or {} do
		if kind.id == "guns" then
			for _, at in kind.at do
				if XEL.distance(p.pos, { x = at[1], y = at[2], z = at[3] }) <= THERE then
					return true
				end
			end
		end
	end
	return false
end

-- Whether what was paid buys this gun here (`there`: at a gun shop), and what they lack for it.
local function sells(c, name: string?, paid: number, there: boolean): (boolean, string?)
	local least = Config.weapons.counter
	if type(least) ~= "number" or not name or not there then
		return false
	end
	-- What the server's own gun shops ask for it, and the licence they want.
	local line = call("xel_shops", "sells", name)
	if type(line) == "table" then
		if paid < (tonumber(line.price) or 0) * least then
			return false
		elseif line.licence and not (type(c.metadata.licences) == "table" and c.metadata.licences[line.licence]) then
			return false, "licence"
		end
		return true
	end
	return paid >= 100 -- no price to compare with: at least not that of a drink
end

local function settle(source: number, gun: number, name: string?)
	local b, c = bought[source], playing(source)
	if not b or not c or b.citizenid ~= c.citizenid or now() - b.at > BACK then
		return
	end
	local paid, there = b.cash + b.bank, at_counter(source)
	local yes, lacks = sells(c, name, paid, there)
	if yes then
		local ok, why = Core.inventory.add(c.inventory, name, 1)
		if ok then
			bought[source] = nil
			local def = Core.shared.items[name]
			print(`#{source} bought {name} at a counter of the game's for {XEL.money(paid)}`)
			return Core.tell(source, "weapon.bought", { what = def and def.label or name, amount = XEL.money(paid) }, "success")
		end
		lacks = why
	end
	local mine = given_back[c.citizenid] or {}
	if paid > MOST_BACK or not there and mine[gun] and now() - mine[gun] < AGAIN then
		return
	end
	given_back[c.citizenid], mine[gun] = mine, now()
	bought[source] = nil
	for _, account in { "cash", "bank" } do
		if b[account] > 0 then
			Core.money.add(c, account, b[account], "the game: gun given back", "game")
		end
	end
	Core.tell(source, if lacks == "licence" then "weapon.unlicensed" elseif lacks then "weapon.noRoom" else "weapon.refunded",
		{ amount = XEL.money(paid) }, "warning")
end

function Core.counterGun(source: number, gun: number, name: string?)
	set_timeout(1200, function() -- their game may tell the price a moment after the gun is in the hand
		settle(source, gun, name)
	end)
end

local function whole(n: any): number?
	return type(n) == "number" and n % 1 == 0 and math.abs(n) <= MOST and n or nil
end

-- What it was, for the journal: never their game's own words.
local KINDS = { Fuel = "the game: petrol", ATM = "the game: ATM" }

local function book(source: number, c, cash: number, bank: number, what: any)
	local reason = type(what) == "string" and KINDS[what] or "the game: shop"
	-- All they had, to the dollar: a new body (another model) comes with an empty wallet, and the platform tells that as
	-- spent (seen on build 198, at every arrival). Put back, not booked.
	if cash < 0 and -cash == c.money.cash and bank <= 0 then
		return
	end
	-- From one account to the other: an ATM, or a deposit in the same half second as a purchase.
	local from, to = "bank", "cash"
	if cash < 0 then
		from, to = "cash", "bank"
	end
	local down, up = -math.min(cash, bank, 0), math.max(cash, bank, 0)
	local moved = math.min(down, up, c.money[from])
	if moved > 0 and not Core.money.move(c, from, to, moved, reason, "game") then
		return
	end
	if up > 0 then
		cash, bank = from == "cash" and math.min(cash + up, 0) or 0, from == "bank" and math.min(bank + up, 0) or 0
	end
	-- What is left was spent. They have the thing already: with less here than it cost, all there is.
	local paid = { cash = 0, bank = 0 }
	for account, delta in { cash = cash, bank = bank } do
		local amount = math.min(-delta, c.money[account])
		if amount > 0 and Core.money.remove(c, account, amount, reason, "game") then
			paid[account] = amount
		end
	end
	if what ~= "Fuel" and what ~= "ATM" and paid.cash + paid.bank > 0 then
		bought[source] = { citizenid = c.citizenid, cash = paid.cash, bank = paid.bank, at = now() }
	end
end

local function often(source: number): boolean
	local r = reports[source]
	if not r or now() - r.since > 10 then
		r = { since = now(), count = 0 }
		reports[source] = r
	end
	r.count += 1
	return r.count > 30
end

if Config.money.game then
	net.on("wallet:game", function(source, cash, bank, what)
		local c = playing(source)
		if not c or often(source) then
			return
		end
		cash, bank = whole(cash), whole(bank)
		if cash and bank then
			book(source, c, cash, bank, what)
		end
		send(source)
	end)
	-- Their half started, or started again.
	net.on("wallet:hello", function(source)
		if playing(source) and XEL.cooldown(source, "wallet:hello", 2) then
			send(source)
		end
	end)
	net.on("wallet:stuck", function(source)
		if Config.debug and playing(source) and XEL.cooldown(source, "wallet:stuck", 600) then
			print(`#{source}: their game doesn't take the bank's balance. XEL's own is right.`)
		end
	end)
	on("xel:playerLoaded", send)
	on("xel:moneyChanged", function(source, account)
		if account ~= "dirty" then
			send(source)
		end
	end)
	on("player_left", function(p)
		local source = type(p) == "table" and p.id or p
		reports[source], waiting[source], bought[source] = nil, nil, nil
	end)
end
