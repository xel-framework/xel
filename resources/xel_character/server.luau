-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Who looks like what. The look is kept with the character, as hashes of this server's own list:
-- what a player's game sends is read through Pieces.checked and never worn as it came.

local able = {} -- player number -> their game can make faces; nil: not heard yet
local choosing = {} -- player number -> {citizenid, prices: in a shop, what a new piece of each part costs}

local function texts()
	return Config.text[XEL.language(Config.locale)] or Config.text.en
end
local function say(key: string): string
	return texts()[key] or Config.text.en[key] or key
end

local function sex_of(player): string
	return player.sex == "f" and "f" or "m"
end
local function same_model(a: any, b: string): boolean
	return type(a) == "string" and a:lower():gsub("^0+", "") == b:lower():gsub("^0+", "")
end
local function ours(player): boolean
	return same_model(player.model, Pieces.model(sex_of(player)))
end

local function wear(player)
	local look = player:getMeta("look")
	if player.source and look and ours(player) then
		local sex = sex_of(player)
		net.emit(player.source, "xel_character:wear", sex, Pieces.checked(sex, look, Config.drop))
	end
end

-- The screen, for a player who is in the city. `prices`: only their clothes, to buy. True, or false and why.
-- The screen goes, and whoever stands at the place they are in may be seen again.
local function shut(source: number, ...)
	net.emit(source, "xel:client:alone", false)
	net.emit(source, "xel_character:close", ...)
end

local function open(player, fresh: boolean, prices): (boolean, string?)
	local source = player.source
	if not source or able[source] ~= true then
		return false, "old"
	end
	local sex = sex_of(player)
	if not ours(player) then
		local ok, why = player:setModel(Pieces.model(sex))
		if not ok then
			return false, why
		end
	end
	choosing[source] = { citizenid = player.citizenid, prices = prices }
	local words = table.clone(Config.text.en)
	for key, text in texts() do
		words[key] = text
	end
	net.emit(source, "xel:client:alone", true)
	net.emit(source, "xel_character:open", {
		sex = sex,
		look = Pieces.checked(sex, player:getMeta("look"), Config.drop),
		name = `{player.firstname} {player.lastname}`,
		words = words,
		ready = say(fresh and "ready" or prices and "leave" or "keep"),
		leave = not fresh and say("leave") or nil,
		prices = prices,
		drop = Config.drop,
	})
	return true
end

local function keep(source, look)
	local player, c = XEL.getPlayer(source), choosing[source]
	if not player or not c or c.citizenid ~= player.citizenid or not XEL.cooldown(source, "face", 1) then
		return
	end
	local sex = sex_of(player)
	local kept = Pieces.checked(sex, look, Config.drop)
	local total, account = 0, nil
	if c.prices then
		-- A shop changes clothes, whatever else was sent.
		local before = Pieces.checked(sex, player:getMeta("look"), Config.drop)
		local bought = table.clone(before)
		for _, part in Pieces.garments do
			bought[part] = kept[part]
			if kept[part] and kept[part] ~= before[part] then
				total += c.prices[part] or 0
			end
		end
		kept = bought
		if total > 0 then
			for _, name in { "cash", "bank" } do
				if not account and player:removeMoney(name, total, say("bought")) then
					account = name
				end
			end
			if not account then
				return net.emit(source, "xel_character:note", say("poor"))
			end
		end
	end
	local ok, why = player:setMeta("look", kept)
	if not ok then
		print(`look of {player.citizenid} not saved: {why}`)
		if account then
			player:addMoney(account, total, say("bought"))
		end
		return net.emit(source, "xel_character:note", say("failed"))
	end
	choosing[source] = nil
	shut(source, sex, kept)
	player:notify(say("saved"), "success")
end
net.on("xel_character:done", function(source, look)
	XEL.thread(keep, source, look)
end)

-- Away without a change.
net.on("xel_character:leave", function(source)
	local c, player = choosing[source], XEL.getPlayer(source)
	if c and player and player:getMeta("look") then
		choosing[source] = nil
		shut(source)
	end
end)

-- For the core: whether new characters can only choose a face of their own.
provide("everyone", function()
	return Config.everyone == true
end)

-- For an ID card: which picture of the sheet of faces is theirs, from 0. Nil for an unknown face.
provide("face", function(sex, face)
	for i, line in Looks[sex == "f" and "f" or "m"].faces do
		if line[1] == face then
			return i - 1
		end
	end
	return nil
end)

-- For the core: what a character kept with `look` is made of. Nil for a body that isn't ours.
provide("pieces", function(sex, model, look)
	sex = sex == "f" and "f" or "m"
	return same_model(model, Pieces.model(sex)) and Pieces.list(sex, Pieces.checked(sex, look, Config.drop)) or nil
end)

-- For a clothes shop: `call("xel_character", "shop", source, {top = 35, ...})`. Nil for someone this
-- resource doesn't dress; else whether the screen opened.
provide("shop", function(source, prices)
	local player = XEL.getPlayer(source)
	if not player or not player:getMeta("look") or not ours(player) then
		return nil
	end
	return (open(player, false, type(prices) == "table" and prices or {}))
end)

local function begin(player)
	if not player.source or able[player.source] == nil then
		return -- heard of again when their game says hello
	end
	-- Chosen with "Change look" in the list: the screen, once.
	if player:getMeta("lookAgain") then
		player:setMeta("lookAgain", nil)
		local has = player:getMeta("look") ~= nil and ours(player)
		if has then
			wear(player)
		end
		local ok, why = open(player, not has)
		if not ok then
			player:notify(say(why == "old" and "old" or "failed"), "warning")
		end
		return
	end
	if player:getMeta("look") then
		wear(player)
	elseif (Config.onCreate and ours(player)) or Config.everyone then
		local ok, why = open(player, true)
		if not ok and why == "old" then
			player:notify(say("old"), "warning")
		end
	end
end

-- Their game stands in the city, and can or can't do this.
net.on("xel_character:hello", function(source, can)
	able[source] = can == true
	local player = XEL.getPlayer(source)
	if player and XEL.cooldown(source, "look", 1) then
		XEL.thread(begin, player)
	end
end)
XEL.on("playerUnloaded", function(_, _, source)
	choosing[source] = nil
	shut(source)
end)
on("player_left", function(p)
	able[p.id], choosing[p.id] = nil, nil
end)

XEL.registerCommand("face", {
	help = function() return say("command") end,
	group = "admin",
	args = { { name = "player", type = "player", optional = true } },
}, function(ctx, args)
	local player = args.player or ctx.player
	local ok, why = false, nil
	if player then
		ok, why = open(player, false)
	end
	if not ok then
		ctx.reply(say(why == "old" and "old" or "failed"))
	end
end)
