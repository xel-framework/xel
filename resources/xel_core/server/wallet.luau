-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own money is XEL's (`Config.money.game`, platform build 198 and later). The platform's `wallet` resource keeps
-- the cash and the bank of a player's game at the balances sent here, and tells what the game did with them by itself:
-- a shop, a pump, an ATM. That already happened in their game, and it is only their game's word: what goes down is
-- booked, what goes up is put back. Whatever comes, the answer is the balances as they are here.
-- One thing that goes down is no purchase: what the game takes from whoever it brings back after a death or an arrest. Its
-- report looks like any other, so it is known by its moment (`taken`). Dying costs `Config.death.fee` and nothing else.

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

-- Seen in the game on build 215: killed by one of its people, or arrested, it takes all the cash and $15,000 of the
-- bank, one second after the arrest, or when it gives the life back (a second after the death at the soonest), even where they
-- fell. Nobody buys anything between the two. What is told before that is a purchase still. Their game says when it is over, with
-- what it showed as they fell, and again once they are back (client/bill.luau): a purchase told later yet is known by the first,
-- and from the second on only what went meanwhile is put back. So nothing is had for free by dying at the right moment. Both only
-- count for a death or an arrest the platform told of. A changed game gains nothing by lying here: it could as well keep
-- quiet about what it buys, and a gun nobody paid for never becomes an item (counter.luau).
local LATE = 1.2 -- seconds before `fell` in which one report makes the next one wait in their game
local QUIET = 0.9 -- a game that says nothing: what comes later than this after a death is the bill
local AFTER = 3 -- and at most this long after they are back
local taken = {} -- player number -> {at, given, before, fell?, left?, ends?}
local last = {} -- player number -> when their game last told of money

local function fall(source: number, ends: number?)
	if playing(source) then
		taken[source] = { at = now(), ends = ends, given = { cash = 0, bank = 0 }, before = { cash = 0, bank = 0 } }
	end
end

-- What of a report is to be booked: all of it, but for what the game took by itself.
local function kept(source: number, c, cash: number, bank: number): (number, number)
	local t = taken[source]
	if not t or t.ends and now() > t.ends or not t.fell and now() - t.at < QUIET then
		return cash, bank
	end
	local booked, back = { cash = cash, bank = bank }, 0
	for account, delta in booked do
		if delta < 0 then
			local before = math.min(-delta, t.before[account])
			local put = -delta - before
			if t.left then
				put = math.min(put, t.left[account])
				t.left[account] -= put
			end
			t.before[account] -= before
			t.given[account] += put
			booked[account] = delta + put
			back += put
		end
	end
	if back > 0 then
		print(`#{source} {c.fullname} ({c.citizenid}): the game took {XEL.money(back)} for a death or an arrest. Put back`)
	end
	return booked.cash, booked.bank
end

-- Up again: a game that says nothing gets a moment for a bill still on its way.
local function up(source: number)
	local t = taken[source]
	if t and not t.left then
		t.ends = math.min(t.ends or math.huge, now() + 1.5)
	end
end

if Config.money.game then
	net.on("wallet:game", function(source, cash, bank, what)
		local c = playing(source)
		if not c or often(source) then
			return
		end
		cash, bank = whole(cash), whole(bank)
		if cash and bank then
			cash, bank = kept(source, c, cash, bank)
			book(source, c, cash, bank, what)
			last[source] = now()
		end
		send(source)
	end)
	net.on("xel:bill:fell", function(source, cash, bank)
		local c, t = playing(source), taken[source]
		if c and c.metadata.isDead and (not t or t.fell) then
			fall(source) -- killed again on the ground
			t = taken[source]
		end
		cash, bank = whole(cash), whole(bank)
		if not c or not t or t.fell or not cash or not bank then
			return
		end
		t.fell = { cash = cash, bank = bank }
		if now() - (last[source] or -LATE) < LATE then
			for account in t.before do
				t.before[account] = math.max(c.money[account] - t.fell[account], 0)
			end
		end
	end)
	net.on("xel:bill:back", function(source, cash, bank)
		local t = taken[source]
		cash, bank = whole(cash), whole(bank)
		if not t or not t.fell or t.left or not cash or not bank then
			return
		end
		t.left = {
			cash = math.max(t.fell.cash - cash - t.given.cash, 0),
			bank = math.max(t.fell.bank - bank - t.given.bank, 0),
		}
		t.ends = now() + AFTER
	end)
	on("player_died", function(p)
		fall(p.id)
	end)
	on("player_busted", function(p)
		fall(p.id, now() + 10)
	end)
	on("player_respawned", function(p)
		up(p.id)
	end)
	on("xel:playerRevived", up)
	on("xel:playerUnloaded", function(source)
		taken[source] = nil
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
		reports[source], waiting[source], taken[source], last[source] = nil, nil, nil, nil
	end)
end
