-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What the game takes by itself from whoever it brings back after a death or an arrest: the money it shows as they fall, and
-- once they are back. The server puts the difference back (server/wallet.luau).

if type(wallet) ~= "table" or type(wallet.get) ~= "function" or type(health) ~= "table" or type(health.get) ~= "function" then
	return
end

local TOLD = 0.6 -- seconds after they fell: what they had just bought has been told by then, and the bill comes later
local BACK = 0.4 -- seconds after the life: the bill comes in the same instant
local ARREST = 3 -- seconds after an arrest: the bill comes one second after it
local fallen = nil -- {since, cash, bank, told?, back?}. `back`: when to say what is there again. None: not alive yet

local function purse(): (number?, number?)
	local cash, bank = wallet.get("cash"), wallet.get("bank")
	return cash and bank and cash + (wallet.get("stash") or 0) or nil, bank
end

local function fell(back: number?)
	local cash, bank = purse()
	fallen = cash and { since = now(), cash = cash, bank = bank, back = back } or nil
end

local function tell()
	if fallen and not fallen.told then
		fallen.told = true
		net.emit("xel:bill:fell", fallen.cash, fallen.bank)
	end
end

on("own_died", function()
	fell()
end)
on("player_busted", function()
	fell(now() + ARREST)
end)
net.on("xel:body:revive", tell) -- helped up at once: the bill comes now

on("tick", function()
	if not fallen then
		return
	end
	if now() - fallen.since >= TOLD then
		tell()
	end
	if not fallen.back then
		local has = health.get()
		if has and has > 0 then
			tell()
			fallen.back = now() + BACK
		end
	elseif now() >= fallen.back then
		local cash, bank = purse()
		if cash then
			fallen = nil
			net.emit("xel:bill:back", cash, bank)
		end
	end
end)
