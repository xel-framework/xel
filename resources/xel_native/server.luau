-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own money is XEL's, through FasterMP's `wallet` resource (FasterMP after p11.202). Each player's game is
-- set to their XEL cash and bank (wallet:accounts). What the game then does with it by itself, a shop, a cash machine,
-- BuckMe, a pump, a till, comes back as one report (wallet:game), booked here or refused. A report is their game's
-- claim: it can only take their own money, or pay within the limits of Config.money.

local english = Config.text.en
local money = type(Config.money) == "table" and Config.money or {}
local enabled = money.enabled ~= false

local function texts()
	return Config.text[XEL.language(Config.locale)] or english
end

local function say(key: string, values): string
	return ((texts()[key] or english[key]):gsub("{(%w+)}", values or {}))
end

local function log(text: string)
	if Config.log then
		print("xel_native: " .. text)
	end
end

local MOST = 999999999
local function whole(n): boolean
	return type(n) == "number" and n == n and n % 1 == 0 and n >= -MOST and n <= MOST
end

local ACCOUNTS = { dirty = true, cash = true, bank = true }

---------------------------------------------------------------------------
-- Their game, set to XEL
---------------------------------------------------------------------------

local heard = {} -- player number -> true once their wallet said hello
local due = {} -- player number -> true: their balances go out shortly
local queue = {} -- player number -> reports waiting, {cash, bank, what}
local busy = {} -- player number -> true while their reports are booked
local earned = {} -- citizen id -> {start, total}: what the game paid them this hour

local function cap(): number
	local most = tonumber(money.cashCap)
	return if most and most >= 0 then math.floor(most) else 20000
end

-- Their two balances, to their game, which is set to them. Cash in hand stops at the game's own limit: the rest stays
-- in XEL. A report counts from what the game showed, so it is booked right all the same.
local function send(source: number)
	local p = XEL.getPlayer(source)
	if p then
		net.emit(source, "wallet:accounts", {
			cash = math.min(math.floor(p:getMoney("cash")), cap()),
			bank = math.floor(p:getMoney("bank")),
		})
	end
end

-- A moment later, once for any number of changes: their copy of the money has the last of them by then.
local function soon(source: number)
	if due[source] then
		return
	end
	due[source] = true
	set_timeout(150, function()
		XEL.thread(function()
			due[source] = nil
			if not busy[source] then
				send(source)
			end
		end)
	end)
end

---------------------------------------------------------------------------
-- What their game did
---------------------------------------------------------------------------

-- A report in its parts: what only moved from cash to the bank (below 0: the other way), then what is left on each
-- side, both taken or both paid. An ATM is all move; a buy beside one is a spend.
local function split(cash: number, bank: number): (number, number, number)
	local moved = 0
	if cash < 0 and bank > 0 then
		moved = math.min(-cash, bank)
	elseif cash > 0 and bank < 0 then
		moved = -math.min(cash, -bank)
	end
	return moved, cash + moved, bank - moved
end

-- Takes `amount` from `side`, and what isn't there from `other`, as the game itself does. What couldn't be taken at all.
local function take(p, side: string, other: string, amount: number, reason: string): number
	if amount <= 0 or p:removeMoney(side, amount, reason) then
		return 0
	end
	for _, account in { side, other } do
		local has = math.min(amount, math.floor(p:getMoney(account)))
		if has > 0 and p:removeMoney(account, has, reason) then
			amount -= has
		end
		if amount <= 0 then
			return 0
		end
	end
	return amount
end

-- Why an earning of `sum` can't be kept, or nil. Counted only once it is booked.
local function over(p, sum: number): string?
	if not ACCOUNTS[money.earnings] then
		return "earnings off"
	elseif sum > (tonumber(money.earnOnce) or 0) then
		return "more than earnOnce"
	end
	local mine = earned[p.citizenid]
	local before = if mine and now() - mine.start < 3600 then mine.total else 0
	if before + sum > (tonumber(money.earnHour) or 0) then
		return "more than earnHour"
	end
	return nil
end

-- Whether the resource that pays the game's robberies says this player robs now: then what the game pays them is its.
local function robbing(source: number): boolean
	local by = money.robberies
	if type(by) ~= "string" then
		return false
	end
	local ok, yes = pcall(call, by, "robbing", source)
	return ok and yes == true
end

local function book(source: number, cash: number, bank: number, what: string)
	local p = XEL.getPlayer(source)
	if not p then
		return -- no character (yet): nothing of XEL's to book; their game is set again once one plays
	end
	local sum = cash + bank
	if sum > 0 and robbing(source) then
		-- A robbery's money: paid by its resource, checked against the robbery. Here only what moved is booked, and their
		-- game's cash is set back to XEL's, which takes the game's own out.
		sum = 0
	elseif sum > 0 then
		local no = over(p, sum)
		if no then
			log(`refused {XEL.money(sum)} for #{source} {p.fullname}: {no} ({what})`)
			return p:notify(say("refused", { amount = XEL.money(sum) }), "warning")
		end
	end
	local moved, c, b = split(cash, bank)
	if moved ~= 0 then
		local from, to = "cash", "bank"
		if moved < 0 then
			from, to = "bank", "cash"
		end
		local ok, why = p:moveMoney(from, to, math.abs(moved), say("moved"))
		if not ok then
			-- Not there any more (spent meanwhile): their game is set back, the move undone.
			return log(`#{source} {p.fullname}: a move of {XEL.money(math.abs(moved))} not booked: {why}`)
		end
	end
	if cash + bank < 0 then
		local reason = say(if what == "Fuel" then "fuel" else "spent")
		local short = take(p, "cash", "bank", -c, reason) + take(p, "bank", "cash", -b, reason)
		if short > 0 then
			log(`#{source} {p.fullname} spent {XEL.money(short)} more in the game than they had in XEL ({what})`)
		end
	elseif sum > 0 then
		local to = money.earnings
		local ok, why = p:addMoney(to, sum, say("earned"))
		if not ok then
			return log(`#{source} {p.fullname}: {XEL.money(sum)} from the game not booked: {why}`)
		end
		local t, mine = now(), earned[p.citizenid]
		if not mine or t - mine.start >= 3600 then
			mine = { start = t, total = 0 }
			earned[p.citizenid] = mine
		end
		mine.total += sum
		if to == "dirty" then
			p:notify(say("dirty", { amount = XEL.money(sum) }), "info")
		end
	end
end

-- One report after the other for each player: each waits for the core.
local function drain(source: number)
	while queue[source] and #queue[source] > 0 do
		local r = table.remove(queue[source], 1)
		local ok, problem = pcall(book, source, r[1], r[2], r[3])
		if not ok then
			print("error: " .. tostring(problem))
		end
	end
	busy[source], queue[source] = nil, nil
	soon(source) -- booked or refused, their game is set to what XEL holds
end

if enabled then
	net.limit("wallet:game", 30, 10000)
	net.on("wallet:game", function(source, cash, bank, what)
		if not whole(cash) or not whole(bank) or (cash == 0 and bank == 0) then
			return soon(source)
		end
		local list = queue[source] or {}
		if #list >= 30 then
			return
		end
		queue[source] = list
		local word = if type(what) == "string" then (what:sub(1, 32):gsub("%c", " ")) else "Game"
		table.insert(list, { cash, bank, word })
		if not busy[source] then
			busy[source] = true
			XEL.thread(function()
				drain(source)
			end)
		end
	end)
end

---------------------------------------------------------------------------
-- Hello, prices, and games that don't follow
---------------------------------------------------------------------------

-- What the game's shops charge, each valid line once.
local prices = {}
for item, price in (if type(money.prices) == "table" then money.prices else {}) do
	if type(item) == "string" and item:match("^%x%x%x%x%x%x%x%x$") and whole(price) and price >= 0 then
		prices[item:lower()] = price
	else
		log(`money.prices: {tostring(item)} = {tostring(price)} left out (8 hex digits = whole dollars)`)
	end
end

local warned = false

if enabled then
	-- For xel_robbery: whether this player's game wallet is kept here. Then it doesn't take the game's robbery cash back
	-- itself: their next balances do. call("xel_native", "money", source)
	provide("money", function(source)
		return heard[source] == true
	end)

	-- Their wallet started (they joined, or it restarted): their balances, and the prices.
	net.limit("wallet:hello", 2, 10000)
	net.on("wallet:hello", function(source)
		heard[source] = true
		soon(source)
		if next(prices) then
			net.emit(source, "wallet:prices", prices)
		end
	end)

	XEL.on("playerLoaded", function(p)
		local source = p.source
		soon(source)
		-- No word from their game's wallet: the game's money isn't linked. Said once.
		set_timeout(30000, function()
			if not warned and not heard[source] then
				XEL.thread(function()
					if not warned and not heard[source] and XEL.getPlayer(source) then
						warned = true
						print("xel_native: the game's money isn't linked: no word from FasterMP's `wallet` resource in the game of #"
							.. source .. ". It needs FasterMP after p11.202, with resources/wallet: see docs/addons/xel_native.md")
					end
				end)
			end
		end)
	end)

	XEL.on("moneyChanged", function(p, account)
		if account ~= "dirty" then
			soon(p.source)
		end
	end)

	net.limit("wallet:stuck", 2, 60000)
	net.on("wallet:stuck", function(source, which)
		log(`the game of #{source} didn't take a write to its {tostring(which)}: out of step until they join again`)
	end)

	net.limit("wallet:prices_changed", 2, 10000)
	net.on("wallet:prices_changed", function(source, items)
		log(`the game of #{source} found {type(items) == "table" and #items or 0} shop prices changed under it (a memory editor?)`)
	end)
end

on("player_left", function(p)
	heard[p.id], due[p.id], queue[p.id] = nil, nil, nil
end)
