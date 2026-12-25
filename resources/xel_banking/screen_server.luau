-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The page on the screen of the game's own cash machines (Config.screen): what it asks for. As with the cash machine
-- menu, the player's game says where the machine is, so nothing here does more than move their own money.

local say, why = Bank.say, Bank.why

-- The machine they say they are at, or nil when it is nowhere near them.
local function machine(player, at): boolean
	if not Config.screen or type(at) ~= "table" then
		return false
	end
	local x, y, z = tonumber(at.x), tonumber(at.y), tonumber(at.z)
	if not x or not y or not z or math.abs(x) > 1e5 or math.abs(y) > 1e5 or math.abs(z) > 1e4 then
		return false
	end
	return player:isNear({ x = x, y = y, z = z }, Config.gameAtmReach)
end

local function limit(): number?
	return Config.atmLimit > 0 and Config.atmLimit or nil
end

local function state(player, more)
	local out = more or {}
	out.bank, out.cash = player:getMoney("bank"), player:getMoney("cash")
	return out
end

-- What went wrong, in words, with the balances as they are.
local function no(player, text: string)
	return state(player, { error = text })
end

XEL.registerCallback("screen", function(player, at)
	if not machine(player, at) then
		return nil
	end
	local words = {}
	for key, english in Config.text.en.screen do
		words[key] = (Bank.words("screen") or {})[key] or english
	end
	return state(player, {
		words = words,
		name = player.fullname,
		id = player.citizenid,
		limit = limit(),
		transfer = Config.screenTransfer == true,
	})
end)

XEL.registerCallback("screenMove", function(player, at, way, amount)
	way = way == "deposit" and Bank.DEPOSIT or way == "withdraw" and Bank.WITHDRAW or nil
	amount = XEL.int(amount, 1)
	if not way or not amount or not machine(player, at) then
		return nil
	end
	local most = limit()
	if most and amount > most then
		return no(player, say("upTo", { amount = XEL.money(most) }))
	elseif not XEL.cooldown(player.source, "operation", Config.pause) then
		return no(player, say("slowDown"))
	end
	local ok, reason = player:moveMoney(way.from, way.to, amount, say(way.reason))
	if not ok then
		return no(player, why(reason))
	end
	return state(player, { done = say(way.done, { amount = XEL.money(amount) }) })
end)

-- Whose account it is. The pause keeps anyone from trying numbers to learn names.
local function other(player, id)
	if type(id) ~= "string" or #id > 20 then
		return nil, why("not_found")
	end
	local citizenid = XEL.trim(id):upper()
	if citizenid == player.citizenid then
		return nil, why("same_person")
	end
	local found, reason = XEL.getCharacter(citizenid)
	if not found then
		return nil, why(reason)
	end
	return found, citizenid
end

XEL.registerCallback("screenFind", function(player, at, id)
	if not Config.screenTransfer or not machine(player, at) then
		return nil
	elseif not XEL.cooldown(player.source, "operation", math.max(1, Config.pause)) then
		return no(player, say("slowDown"))
	end
	local found, text = other(player, id)
	if not found then
		return no(player, text)
	end
	return state(player, { to = text, name = found.fullname })
end)

XEL.registerCallback("screenSend", function(player, at, id, amount)
	amount = XEL.int(amount, 1)
	if not Config.screenTransfer or not amount or not machine(player, at) then
		return nil
	end
	if Config.transferMax > 0 and amount > Config.transferMax then
		return no(player, say("upTo", { amount = XEL.money(Config.transferMax) }))
	elseif not XEL.cooldown(player.source, "operation", Config.pause) then
		return no(player, say("slowDown"))
	end
	local found, text = other(player, id)
	if not found then
		return no(player, text)
	end
	local ok, answer = Bank.send(player, text, found.fullname, amount)
	if not ok then
		return no(player, answer)
	end
	return state(player, { done = answer })
end)

XEL.registerCallback("screenHistory", function(player, at)
	if not machine(player, at) or not XEL.cooldown(player.source, "screenHistory", 1) then
		return nil
	end
	local items, reason = Bank.movements(player, Config.history)
	if not items then
		return no(player, why(reason))
	end
	return state(player, { items = items })
end)
