-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own money is XEL's (`Config.money.game`, platform build 198 and later). The platform's `wallet` resource keeps
-- the cash and the bank of a player's game at the balances sent here, and tells what the game did with them by itself:
-- a shop, a pump, an ATM. That already happened in their game, and it is only their game's word: what goes down is
-- booked, what goes up is put back. Whatever comes, the answer is the balances as they are here.

local MOST = 1000000000 -- in one report
local reports = {} -- player number -> {since, count}
local waiting = {} -- player number -> true: balances about to go
-- A later platform knows whose money the game shows (`wallet.owner`, in the players' games) and tells no new body as a
-- spend. That can't be seen from here: a server with `net.ask` or `vehicle_ids`, by platform, is a later one; build 198 has neither.
local OWNERS = type(net.ask) == "function" or type(vehicle_ids) == "function"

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

local function whole(n: any): number?
	return type(n) == "number" and n % 1 == 0 and math.abs(n) <= MOST and n or nil
end

-- What it was, for the journal: never their game's own words.
local KINDS = { Fuel = "the game: petrol", ATM = "the game: ATM" }

local function book(source: number, c, cash: number, bank: number, what: any)
	local reason = type(what) == "string" and KINDS[what] or "the game: shop"
	-- All they had, to the dollar: a new body (another model) comes with an empty wallet, and build 198 tells that as
	-- spent, at every arrival. Put back, not booked. Never on a later one: whoever spends their last dollar at a shop
	-- would have it back, and what they bought.
	if not OWNERS and cash < 0 and -cash == c.money.cash and bank <= 0 then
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
		Core.counter.paid(source, c, paid.cash, paid.bank)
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
		reports[source], waiting[source] = nil, nil
	end)
end
