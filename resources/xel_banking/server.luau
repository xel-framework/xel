-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Banks and cash machines. The amounts and the account number come from a player's
-- game, so the core decides: every movement is one call that happens whole or not at all.

local english = Config.text.en
-- The server's language, unless this config names another. Known once the core has
-- answered, so it is looked up each time.
local mine = setmetatable({}, {
	__index = function(_, key)
		return (Config.text[XEL.language(Config.locale)] or english)[key]
	end,
})

-- A line of Config.text, English where the translation lacks it.
local function say(key: string, values): string
	local text = mine[key] or english[key] or key
	if values then
		text = text:gsub("{(%w+)}", values)
	end
	return text
end

-- The core's short reason, in words.
local function why(reason): string
	local code = tostring(reason)
	local list = mine.reasons or english.reasons
	local text = list[code] or english.reasons[code]
	if not text then
		print("refused: " .. code) -- one config.luau has no words for: the owner should see it
		text = list.other or english.reasons.other
	end
	return text
end

-- How far one may be: further when the place itself was made bigger.
local function reach(place): number
	return math.max(Config.reach, (tonumber(place.data.radius) or 0) + 3)
end

-- Still connected, still this character, still at the counter.
local function near(player, place): boolean
	return player.source ~= nil and XEL.getPlayer(player.source) == player and player:isNear(place, reach(place))
end

-- The same, and tells them. Asked again after every wait: a form can stay open for
-- minutes while they walk away or leave.
local function here(player, place): boolean
	if near(player, place) then
		return true
	end
	player:notify(say("walkedAway"), "warning")
	return false
end

local function ready(player): boolean
	if XEL.cooldown(player.source, "operation", Config.pause) then
		return true
	end
	player:notify(say("slowDown"), "warning")
	return false
end

-- Between their own pocket and their own account.
local function move(player, place, atm: boolean, way)
	local have = player:getMoney(way.from)
	if have < 1 then
		return player:notify(say(way.empty), "error")
	end
	local most = have
	if atm and Config.atmLimit > 0 then
		most = math.min(have, Config.atmLimit)
	end
	local form = player:input({
		title = say(way.title),
		fields = {
			{ name = "amount", label = say("amount"), type = "number", min = 1, max = most, required = true },
		},
	})
	if not form or not here(player, place) or not ready(player) then
		return
	end
	local ok, reason = player:moveMoney(way.from, way.to, form.amount, say(way.reason))
	if not ok then
		return player:notify(why(reason), "error")
	end
	player:notify(say(way.done, { amount = XEL.money(form.amount) }), "success")
end

local DEPOSIT = { from = "cash", to = "bank", title = "deposit", empty = "noCash", done = "deposited", reason = "depositReason" }
local WITHDRAW = { from = "bank", to = "cash", title = "withdraw", empty = "noBank", done = "withdrawn", reason = "withdrawReason" }

local function transfer(player, place)
	local most = Config.transferMax > 0 and Config.transferMax or nil
	local form = player:input({
		title = say("transfer"),
		fields = {
			{ name = "to", label = say("to"), type = "text", min = 1, max = 20, required = true },
			{ name = "amount", label = say("amount"), type = "number", min = 1, max = most, required = true },
		},
	})
	-- The pause also keeps anyone from trying numbers to learn names.
	if not form or not here(player, place) or not ready(player) then
		return
	end
	local citizenid = XEL.trim(form.to):upper()
	if citizenid == player.citizenid then
		return player:notify(why("same_person"), "error")
	end
	-- Works for someone who is away too.
	local other, reason = XEL.getCharacter(citizenid)
	if not other then
		return player:notify(why(reason), "error")
	end
	local amount = XEL.money(form.amount)
	local name = other.fullname
	if not player:confirm(say("transfer"), say("confirmTransfer", { amount = amount, name = name })) then
		return
	end
	if not here(player, place) then
		return
	end
	local ok
	ok, reason = player:transferMoney(
		citizenid,
		"bank",
		form.amount,
		say("transferReason", { from = player.fullname, to = name })
	)
	if not ok then
		return player:notify(why(reason), "error")
	end
	player:notify(say("sent", { amount = amount, name = name }), "success")
	-- Asked anew: they may have come or gone while the question was open.
	local live = XEL.getPlayerByCitizenId(citizenid)
	if live then
		live:notify(say("received", { amount = amount, name = player.fullname }), "info")
	end
end

-- Their last movements as they read them, newest first: {label, description, right}. Or nil and why.
local function movements(player, most: number)
	local list, reason = player:getTransactions("bank", most)
	if not list then
		return nil, reason
	end
	local words = mine.movements or {}
	local items = {}
	for _, m in list do
		table.insert(items, {
			label = words[m.reason] or m.reason,
			description = os.date(Config.dateFormat, m.at),
			right = (m.delta > 0 and "+" or "") .. XEL.money(m.delta),
			amount = m.delta,
		})
	end
	return items
end

-- For the app in the game's phone (phone.luau): as many as its list has rows. Their own only, and nothing they send is read.
local ROWS = 11
XEL.registerCallback("movements", function(player)
	if not Config.phoneApp or not XEL.cooldown(player.source, "phone", 1) then
		return nil
	end
	return (movements(player, math.min(ROWS, Config.history)))
end)

-- For the game's own cash machine (machine.luau): as many as its page takes. Their own only, as above.
local MACHINE_ROWS = 32
XEL.registerCallback("statement", function(player)
	if not XEL.cooldown(player.source, "statement", 1) then
		return nil
	end
	local list = movements(player, math.min(MACHINE_ROWS, Config.history))
	if not list then
		return nil
	end
	local rows = {}
	for _, m in list do
		table.insert(rows, { label = m.label, date = m.description, amount = m.amount })
	end
	return rows
end)

local function history(player)
	local items, reason = movements(player, Config.history)
	if not items then
		return player:notify(why(reason), "error")
	end
	if #items == 0 then
		items[1] = { label = say("noMovements"), disabled = true }
	end
	player:menu({ title = say("history"), subtitle = XEL.money(player:getMoney("bank")), items = items })
end

local function open(player, place, atm: boolean)
	local limit = atm and Config.atmLimit > 0 and say("upTo", { amount = XEL.money(Config.atmLimit) }) or nil
	local items = {
		{ label = say("deposit"), description = limit or say("depositHelp"), value = "deposit" },
		{ label = say("withdraw"), description = limit or say("withdrawHelp"), value = "withdraw" },
	}
	if not atm then
		table.insert(items, { label = say("transfer"), description = say("transferHelp"), value = "transfer" })
		table.insert(items, { label = say("history"), value = "history" })
	end
	-- Back to this menu after each operation, until they close it or leave.
	while near(player, place) do
		-- The game's list shows no balance above the rows: each says what there is to move.
		items[1].short = `{say("deposit")} ({XEL.money(player:getMoney("cash"))})`
		items[2].short = `{say("withdraw")} ({XEL.money(player:getMoney("bank"))})`
		local choice = player:menu({
			title = place.label,
			game = true,
			subtitle = say("balances", {
				bank = XEL.money(player:getMoney("bank")),
				cash = XEL.money(player:getMoney("cash")),
			}),
			items = items,
		})
		if not choice or not here(player, place) then
			return
		end
		if choice == "deposit" then
			move(player, place, atm, DEPOSIT)
		elseif choice == "withdraw" then
			move(player, place, atm, WITHDRAW)
		elseif choice == "transfer" then
			transfer(player, place)
		elseif choice == "history" then
			history(player)
		end
	end
end

XEL.registerPlaceType("bank", { icon = "blip_location_bank", colour = "green", label = function() return say("bank") end, prompt = function() return say("bankPrompt") end, radius = 2, group = "banks", need = true }, function(player, place)
	open(player, place, false)
end)

XEL.registerPlaceType("atm", { icon = "blip_ambient_atm", colour = "green", label = function() return say("atm") end, prompt = function() return say("atmPrompt") end, radius = 1.5, group = "banks" }, function(player, place)
	open(player, place, true)
end)

-- The game's own cash machines (Config.gameAtms). The player's game finds the one they stand at (atm.near) and says
-- where it is; nothing here can check that a machine is really there, so the menu only moves their own money, as at
-- any cash machine: up to atmLimit, near the spot their game named, and that spot near where they stand.
local atAtm = {}
net.limit("xel_banking:atm", 4, 5000)
net.on("xel_banking:atm", function(source, x, y, z)
	if not Config.gameAtms or atAtm[source] then
		return
	end
	x, y, z = tonumber(x), tonumber(y), tonumber(z)
	if not x or not y or not z or math.abs(x) > 1e5 or math.abs(y) > 1e5 or math.abs(z) > 1e4 then
		return
	end
	XEL.thread(function()
		local player = XEL.getPlayer(source)
		if not player then
			return
		end
		local place = { x = x, y = y, z = z, label = say("atm"), data = {} }
		if not player:isNear(place, Config.gameAtmReach) then
			return
		end
		atAtm[source] = true
		local ok, problem = pcall(open, player, place, true)
		atAtm[source] = nil
		if not ok then
			print("error: " .. tostring(problem))
		end
	end)
end)

on("player_left", function(p)
	atAtm[p.id] = nil
end)
