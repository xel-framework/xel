-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Whose line a number is, and which card carries it. Each card has an id of its own, and the database says for each number
-- the one that works: a second card never has the number too, whatever happens to the first.
--
-- The holder is the character the number was first given to. Holding a line is not carrying its card: whoever carries the card
-- reads what is on it; only the holder writes, calls, changes anything, has it replaced or hands the line over.

local Store, say = Phone.store, Phone.say
local RULES = Config.sim

-- pending: the id of a card being bought. It is written before the money moves, and changes nothing until the card is seen.
table.insert(Phone.tables, [[CREATE TABLE IF NOT EXISTS xel_phone_lines(number TEXT PRIMARY KEY, holder TEXT NOT NULL, card TEXT NOT NULL,
	pending TEXT)]])
table.insert(Phone.tables, "CREATE INDEX IF NOT EXISTS xel_phone_lines_holder ON xel_phone_lines(holder)")

local rows = {} -- number -> its row, as the database has it: nothing else writes there

-- Waits the first time. nil: no such line; and why, when it can't be known.
local function row_of(number: string)
	if rows[number] then
		return rows[number]
	end
	local row, why = Store.one("SELECT * FROM xel_phone_lines WHERE number = ?", { number })
	if row and not rows[number] then
		rows[number] = row
	end
	return rows[number], why
end

local function insert(number: string, holder: string, card: string): boolean
	if Store.run("INSERT INTO xel_phone_lines(number, holder, card) VALUES(?, ?, ?)", { number, holder, card }) then
		rows[number] = { number = number, holder = holder, card = card }
		return true
	end
	return false
end

local function data_of(number: string, card: string)
	return { number = number, card = card, label = say("simLabel", { number = number }) }
end

-- Waits. A new number's line: what its card carries, or nil.
function Phone.newLine(number: string, citizenid: string)
	local card = Phone.id()
	return if insert(number, citizenid, card) then data_of(number, card) else nil
end

-- Waits. Its card was never given: nobody holds a line without having had it.
function Phone.dropLine(number: string)
	if Store.run("DELETE FROM xel_phone_lines WHERE number = ?", { number }) then
		rows[number] = nil
	end
end

function Phone.holds(citizenid: string, number: string): boolean
	local row = row_of(number)
	return row ~= nil and row.holder == citizenid
end

-- Waits. The card that was being bought is there: from now on it is the one, and no other.
local function promote(number: string, card: string): boolean
	local done = false
	Phone.inTurn("card:" .. number, function()
		local row = row_of(number)
		if row and row.pending == card then
			if not Store.run("UPDATE xel_phone_lines SET card = ?, pending = NULL WHERE number = ?", { card, number }) then
				return
			end
			row.card, row.pending = card, nil
		end
		done = row ~= nil and row.card == card
	end)
	if done then
		Phone.recheck(number)
	end
	return done
end

-- Waits. Whether a card with a number still carries it; nil and why when it can't be known. One that doesn't loses the
-- number for good, and whoever has it is told, once.
function Phone.cardWorks(player, item): (boolean?, string?)
	local number, card = item.metadata.number, if type(item.metadata.card) == "string" then item.metadata.card else ""
	local row, why = row_of(number)
	if why then
		return nil, why
	elseif not row then
		-- A card from before lines had a holder, or from before the database was lost: the first one seen is the one.
		Phone.inTurn("card:" .. number, function()
			row, why = row_of(number)
			if row or why then
				return
			end
			local _, unknown = Phone.number(number)
			if unknown and (unknown ~= "unknown_number" or not Phone.keepNumber(number)) or not insert(number, player.citizenid, card) then
				why = "database"
			end
			row = rows[number]
		end)
		if not row then
			return nil, why or "database"
		end
	end
	if row.card == card then
		return true
	elseif card ~= "" and row.pending == card then
		if promote(number, card) then
			return true
		end
		return nil, "database"
	end
	local dead = { blocked = true, label = say("simBlockedLabel") }
	if XEL.call("inventory.setMetadata", "player:" .. player.citizenid, item.slot, dead, item.metadata) then
		player:notify(say("simBlocked"), "error")
	end
	return false
end

-- Waits the first time. Whether a card is, or is about to be, the one of its number: nothing is written, nobody is told.
function Phone.isCard(data): boolean
	local card = if type(data.card) == "string" then data.card else ""
	local row = row_of(data.number)
	return row == nil or row.card == card or (card ~= "" and row.pending == card)
end

-- Waits. Whether the card of a number is in the bag they wear, where the phone doesn't see it; nil and why when it can't be known.
local function bagged(player, number: string): (boolean?, string?)
	local bag, why = player:getBag()
	if type(bag) ~= "table" then
		return if why == "not_found" then false else nil, why
	end
	for _, item in bag.items or {} do
		local data = item.metadata
		if item.name == RULES.item and type(data) == "table" and data.number == number and not data.blocked and Phone.isCard(data) then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------
-- A new card for the same line
---------------------------------------------------------------------------

-- Waits. true, or nil and why. `still`: whether they are still where it is sold. Everything is asked again after each wait.
local function replace(player, number: string, account: string, still): (boolean?, string?)
	if type(RULES.replace) ~= "table" or not RULES.replace.enabled then
		return nil, "disabled"
	elseif not table.find(RULES.replace.accounts, account) then
		return nil, "invalid"
	elseif not Phone.able(player) then
		return nil, "unable"
	elseif not Phone.allow(player.citizenid, "sim.replace", RULES.replace.rate) then
		return nil, "slow_down"
	end
	local done, why
	local alone = XEL.once("line:" .. number, function()
		if not Phone.holds(player.citizenid, number) then
			why = "not_holder"
			return
		end
		local line, no = Phone.look(player)
		if not line or table.find(line.sims, number) then
			why = no or "have_card"
			return
		end
		-- They may not know where it went: with full pockets, a card they buy goes to the bag.
		local there
		there, no = bagged(player, number)
		if there == nil then
			why = no or "failed"
			return
		elseif there then
			if not player:confirm(say("bagTitle"), say("bagAsk", { number = number, price = XEL.money(RULES.replace.price) })) then
				why = "stopped"
				return
			end
			line, no = Phone.look(player)
			if not line or table.find(line.sims, number) or not Phone.holds(player.citizenid, number) then
				why = no or "have_card"
				return
			end
		end
		local row, card = row_of(number), Phone.id()
		if not row or not Store.run("UPDATE xel_phone_lines SET pending = ? WHERE number = ?", { card, number }) then
			why = "database"
			return
		end
		row.pending = card
		local paid
		if not still() or not Phone.able(player) then
			no = "walked_away"
		else
			paid, no = player:buy({ { name = RULES.item, count = 1, price = RULES.replace.price, metadata = data_of(number, card) } },
				account, say("replaceReason", { number = number }))
		end
		if paid then
			-- If this can't be written now, the card does it the next time it is looked at.
			promote(number, card)
			done = true
			return
		end
		why = no or "failed"
		-- Without an answer the card may be there all the same: it is still expected then.
		if no ~= "timeout" and row.pending == card and Store.run("UPDATE xel_phone_lines SET pending = NULL WHERE number = ? AND pending = ?", { number, card }) then
			row.pending = nil
		end
	end)
	if not alone then
		return nil, "busy"
	end
	return done, why
end

---------------------------------------------------------------------------
-- The line to somebody else, for good
---------------------------------------------------------------------------

local function card_in(player, number: string)
	for _, item in (player:getInventory() or { items = {} }).items do
		local data = item.metadata
		if item.name == RULES.item and type(data) == "table" and data.number == number and not data.blocked then
			return item
		end
	end
	return nil
end

-- Waits, for both answers. true, or nil and why.
local refusals = {} -- "from>to" -> until when they aren't asked again
local function transfer(player, to, number: string, still): (boolean?, string?)
	local giver_has, no
	-- Asked before the questions, and again after them.
	local function fine(): string?
		if not still() then
			return "walked_away"
		elseif not to or to == player or not to:isStillHere() or not player:isNear(to, RULES.transferReach * 2) then
			return "too_far"
		elseif (refusals[`{player.citizenid}>{to.citizenid}`] or 0) > now() then
			return "refused"
		elseif not Phone.able(player) then
			return "unable"
		elseif not Phone.able(to) then
			return "they_cannot"
		elseif not Phone.holds(player.citizenid, number) then
			return "not_holder"
		end
		local mine, theirs = Phone.look(player), Phone.look(to)
		if not mine or not theirs then
			return "database"
		end
		giver_has = table.find(mine.sims, number) ~= nil
		if giver_has or table.find(theirs.sims, number) then
			return nil
		end
		return if bagged(player, number) then "sim_in_bag" else "no_card"
	end
	local done = nil
	local alone = XEL.once("line:" .. number, function()
		no = fine()
		if no then
			return
		end
		if not player:confirm(say("transferTitle"), say("transferAsk", { number = number, name = to.fullname })) then
			no = "stopped"
			return
		end
		no = fine()
		if no then
			return
		end
		local free = XEL.once("asked:" .. to.citizenid, function()
			player:notify(say("shareAsked", { name = to.fullname }))
			if not to:confirm(say("transferTitle"), say("transferText", { name = player.fullname, number = number })) then
				refusals[`{player.citizenid}>{to.citizenid}`] = now() + Config.contacts.pause
				no = "refused"
			end
		end)
		no = if free then no or fine() else "busy"
		if no then
			return
		end
		local row = row_of(number)
		local function give_line(citizenid: string): boolean
			if Store.run("UPDATE xel_phone_lines SET holder = ? WHERE number = ?", { citizenid, number }) then
				row.holder = citizenid
				return true
			end
			return false
		end
		if not give_line(to.citizenid) then
			no = "database"
			return
		end
		if giver_has then
			local item = card_in(player, number)
			local ok, why
			if item then
				ok, why = XEL.call("item.transfer", player.citizenid, to.citizenid, RULES.item, 1, { slot = item.slot, metadata = item.metadata })
			end
			if not ok then
				give_line(player.citizenid)
				no = why or "no_card"
				return
			end
		end
		done = true
	end)
	if not alone then
		return nil, "busy"
	elseif done then
		Phone.sendState(player)
		Phone.sendState(to)
	end
	return done, no
end

set_interval(60000, function()
	for pair, till in refusals do
		if till <= now() then
			refusals[pair] = nil
		end
	end
end)

---------------------------------------------------------------------------
-- At the counter of a shop
---------------------------------------------------------------------------

local function price(): string
	return XEL.money(RULES.replace.price)
end

local function pick_line(player): string?
	local list = Store.all("SELECT number FROM xel_phone_lines WHERE holder = ? ORDER BY number", { player.citizenid })
	if not list then
		player:notify(Phone.why("database"), "error")
		return nil
	elseif #list == 0 then
		player:notify(say("noLine"), "warning")
		return nil
	end
	local line = Phone.look(player)
	local items = {}
	for i, row in list do
		local here = if line and table.find(line.sims, row.number) then "carried" elseif bagged(player, row.number) then "inBag" else nil
		items[i] = { label = row.number, right = here and say(here), value = row.number }
	end
	return player:menu({ title = say("deskTitle"), items = items, game = true })
end

local function desk(player, place)
	local function still(): boolean
		return player:isStillAt(place, RULES.replace.reach)
	end
	local number = pick_line(player)
	if not number or not still() then
		return
	end
	local ways = {}
	for _, account in RULES.replace.accounts do
		table.insert(ways, {
			label = say(if account == "bank" then "replaceBank" else "replaceCash"),
			description = say("replaceAbout"),
			right = price(),
			disabled = player:getMoney(account) < RULES.replace.price,
			value = account,
		})
	end
	if RULES.transfer then
		table.insert(ways, { label = say("transferLine"), description = say("transferAbout"), value = "transfer" })
	end
	local way = player:menu({ title = number, items = ways, game = true })
	if not way then
		return
	end
	local done, why
	if way == "transfer" then
		local near = {}
		for _, other in XEL.nearbyPlayers(player.source, RULES.transferReach) do
			table.insert(near, { label = other.fullname, value = other.source })
		end
		if #near == 0 then
			return player:notify(Phone.why("too_far"), "warning")
		end
		local source = player:menu({ title = say("transferLine"), items = near, game = true })
		local to = source and XEL.getPlayer(source)
		if not to then
			return
		end
		done, why = transfer(player, to, number, still)
		if done then
			to:notify(say("transferGot", { number = number }), "success")
		end
	else
		done, why = replace(player, number, way, still)
	end
	if done then
		player:notify(say(if way == "transfer" then "transferDone" else "replaceDone", { number = number }), "success")
	elseif why ~= "stopped" and player:isStillHere() then
		player:notify(Phone.why(why), "error")
	end
end

-- What a shop shows and starts for a line of its stock with `service = "xel_phone"`: without a player, the row; with one,
-- the counter. Nil: not offered.
provide("shopService", function(source, place)
	if type(RULES.replace) ~= "table" or not RULES.replace.enabled or not Phone.ready then
		return nil
	elseif source == nil then
		return { label = say("deskTitle"), description = say("deskAbout"), right = price() }
	end
	local player = type(source) == "number" and XEL.getPlayer(source)
	if not player or type(place) ~= "table" then
		return nil
	end
	XEL.thread(function()
		XEL.once("desk:" .. player.citizenid, function()
			desk(player, place)
		end)
	end)
	return true
end)
