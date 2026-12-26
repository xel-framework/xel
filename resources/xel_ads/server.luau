-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Ads, in everyone's chat and in a list kept in memory. An ad always starts with the word
-- "Ad" and who it is from, both written here: that is what tells it from the staff.

local record = player -- the platform's player(id): elsewhere `player` is a character
local english = Config.text.en

local function say(key: string, values): string
	local text = Config.text[XEL.language(Config.locale)] or english
	return (((text[key] or english[key]):gsub("{(%w+)}", values or {})))
end

---------------------------------------------------------------------------
-- The text
---------------------------------------------------------------------------

-- Letters nobody sees, or that turn the line around or break it.
local HIDDEN = {
	{ 0x00, 0x1F }, { 0x7F, 0x9F }, { 0xAD, 0xAD }, { 0x034F, 0x034F }, { 0x061C, 0x061C }, { 0x115F, 0x1160 },
	{ 0x17B4, 0x17B5 }, { 0x180B, 0x180F }, { 0x200B, 0x200F }, { 0x2028, 0x202E }, { 0x2060, 0x206F },
	{ 0x2800, 0x2800 }, { 0x3164, 0x3164 }, { 0xFE00, 0xFE0F }, { 0xFEFF, 0xFEFF }, { 0xFFA0, 0xFFA0 },
	{ 0xFFF0, 0xFFFB }, { 0xE0000, 0xE0FFF },
}
local SPACES = { { 0x09, 0x0D }, { 0x85, 0x85 }, { 0xA0, 0xA0 }, { 0x1680, 0x1680 }, { 0x2000, 0x200A }, { 0x2028, 0x2029 }, { 0x202F, 0x202F }, { 0x205F, 0x205F }, { 0x3000, 0x3000 } }
local MARKS = { { 0x0300, 0x036F }, { 0x1AB0, 0x1AFF }, { 0x1DC0, 0x1DFF }, { 0x20D0, 0x20FF }, { 0xFE20, 0xFE2F } }
-- Square brackets are how a tag looks in plain text: "[Admin]".
local BRACKETS = { [0x5B] = "(", [0x5D] = ")", [0xFF3B] = "(", [0xFF3D] = ")", [0x3010] = "(", [0x3011] = ")" }

local function within(code: number, ranges): boolean
	for _, r in ranges do
		if code >= r[1] and code <= r[2] then
			return true
		end
	end
	return false
end

-- What they typed, ready for everyone; nil, and they are told, when it can't be. The
-- length is looked at before anything walks it.
local function clean(player, text: string): string?
	if #text > Config.length * 4 or not utf8.len(text) then
		player:notify(say("tooLong", { max = Config.length }), "error")
		return nil
	end
	local out, marks = {}, 0
	for _, code in utf8.codes(text) do
		local mark = within(code, MARKS)
		marks = mark and marks + 1 or 0
		if within(code, SPACES) then
			table.insert(out, " ")
		elseif not within(code, HIDDEN) and marks <= 2 then -- piled up, they cover the lines around
			table.insert(out, BRACKETS[code] or utf8.char(code))
		end
	end
	text = XEL.trim((table.concat(out):gsub(" +", " ")))
	if text == "" then
		player:notify(say("empty"), "error")
		return nil
	elseif utf8.len(text) > Config.length then
		player:notify(say("tooLong", { max = Config.length }), "error")
		return nil
	end
	return text
end

---------------------------------------------------------------------------
-- Room for one more
---------------------------------------------------------------------------

local sent = {} -- who ("job:taxi", or a person whatever their character) -> when, oldest first
local next_at = 0 -- when the next ad may come, from anyone

-- A place taken before the money is asked for: two at once can't both have it. Nil, and
-- they are told, when there is none; else what gives it back.
local function reserve(player, who: string)
	local t, span = now(), Config.minutes * 60
	for key, list in sent do
		while list[1] and list[1] + span <= t do
			table.remove(list, 1)
		end
		if #list == 0 then
			sent[key] = nil
		end
	end
	local mine = sent[who] or {}
	if #mine >= Config.most then
		local left = math.ceil((mine[1] + span - t) / 60)
		player:notify(say("tooMany", { count = Config.most, minutes = Config.minutes, left = left }), "warning")
		return nil
	elseif t < next_at then
		player:notify(say("gap", { seconds = math.ceil(next_at - t) }), "warning")
		return nil
	end
	sent[who] = mine
	table.insert(mine, t)
	local before, after = next_at, t + Config.gap
	next_at = after
	return function()
		local at = table.find(mine, t)
		if at then
			table.remove(mine, at)
		end
		if next_at == after then
			next_at = before
		end
	end
end

---------------------------------------------------------------------------
-- Ads
---------------------------------------------------------------------------

local ads = {} -- {id, citizenid, name, text, at, color?}, oldest first
local next_id = 1

local function publish(player, name: string, text: string, color)
	local ad = { id = next_id, citizenid = player.citizenid, name = name, text = text, at = now() }
	next_id += 1
	table.insert(ads, ad)
	while #ads > math.min(Config.keep, 60) do
		table.remove(ads, 1)
	end
	net.emit(-1, "chat:add", {
		kind = "system",
		tag = { text = say("tag"), color = Config.color },
		author = say("author", { name = name, source = player.source }),
		color = color,
		text = text,
	})
	if Config.log then
		print(`[ad {ad.id}] #{player.source} {player.fullname}{name ~= player.fullname and " for " .. name or ""}: {text}`)
	end
end

-- Alive, and with their hands free to write.
local function able(player): boolean
	if player.metadata.isDead or player.metadata.cuffed then
		player:notify(say("unable"), "error")
		return false
	end
	return true
end

local function here(player): boolean
	return player.source ~= nil and XEL.getPlayer(player.source) == player
end

local TEXT = { { name = "text", type = "text", max = Config.length * 4 } }

-- An ad of their own, paid by them.
local function place(player, words: string)
	local them = record(player.source)
	local text = them and able(player) and clean(player, words)
	local release = text and reserve(player, "player:" .. them.key)
	if not text or not release then
		return
	end
	local paid, reason = nil, nil
	if Config.price > 0 then
		for _, account in Config.accounts do
			local ok
			ok, reason = player:removeMoney(account, Config.price, say("reason"))
			if ok then
				paid = account
				break
			elseif reason ~= "not_enough_money" then
				break
			end
		end
		if not paid then
			release()
			return player:notify(say(reason == "not_enough_money" and "noMoney" or "failed", { price = XEL.money(Config.price) }), "error")
		elseif not here(player) then -- gone while paying: nobody could reach them
			release()
			player:addMoney(paid, Config.price, say("reason"))
			return
		end
	end
	publish(player, player.fullname, text)
	player:notify(say(paid and "sentPaid" or "sent", { price = XEL.money(Config.price) }), "success")
end

XEL.registerCommand("ad", {
	help = function() return say(Config.price > 0 and "helpAd" or "helpAdFree", { price = XEL.money(Config.price) }) end,
	playersOnly = true,
	args = TEXT,
}, function(ctx, args)
	place(ctx.player, args.text)
end)

XEL.registerCommand("advert", {
	help = function() return say("helpAnnounce") end,
	playersOnly = true,
	args = TEXT,
}, function(ctx, args)
	local player = ctx.player
	local job, rule = player.job, Config.companies[player.job.name]
	local company = job.label
	local no
	if not rule then
		no = "noCompany"
	elseif job.grade.level < rule.grade then
		no = "lowGrade"
	elseif Config.onDuty and not job.onDuty then
		no = "offDuty"
	end
	if no then
		return player:notify(say(no, { company = company }), "error")
	end
	local text = able(player) and clean(player, args.text)
	local release = text and reserve(player, "job:" .. job.name)
	if not text or not release then
		return
	end
	local name, price = job.name, rule.price or 0
	if price > 0 then
		local ok, reason = XEL.society.remove(name, price, say("reason"))
		if not ok then
			release()
			return player:notify(say(reason == "not_enough_money" and "companyPoor" or "failed", { price = XEL.money(price) }), "error")
		elseif not here(player) then
			release()
			XEL.society.add(name, price, say("reason"))
			return
		end
	end
	publish(player, company, text, rule.color)
	player:notify(say(price > 0 and "sentCompanyPaid" or "sentCompany", { company = company, price = XEL.money(price) }), "success")
end)

---------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------

local function is_staff(player): boolean
	return player:can(Config.permission) or (Config.group ~= nil and player:isAtLeast(Config.group))
end

local function age(ad): string
	local minutes = (now() - ad.at) // 60
	if minutes < 1 then
		return say("justNow")
	end
	return minutes < 60 and say("minutesAgo", { count = minutes }) or say("hoursAgo", { count = minutes // 60 })
end

-- Their number now: it changes when they come back, and then goes to someone else.
local function number_of(ad): number?
	local author = XEL.getPlayerByCitizenId(ad.citizenid)
	return author and author.source
end

local function remove(player, ad)
	-- The menu may have been open for minutes: asked again.
	local own = ad.citizenid == player.citizenid
	if not own and not is_staff(player) then
		return player:notify(say("notAllowed"), "error")
	end
	local at = table.find(ads, ad)
	if not at then
		return player:notify(say("already"), "warning")
	end
	table.remove(ads, at)
	player:notify(say("removed", { name = ad.name }), "success")
	local author = not own and XEL.getPlayerByCitizenId(ad.citizenid)
	if author then
		author:notify(say("youRemoved"), "warning", 8000)
	end
	if Config.log then
		print(`[ad {ad.id}] taken down by {player.fullname} ({player.name})`)
	end
end

-- False when they step back to the list.
local function look(player, ad): boolean
	local source = number_of(ad)
	local items = {
		{ label = ad.name, description = ad.text, right = age(ad), icon = "paper", disabled = true },
		{ label = source and say("reach", { source = source }) or say("away"), icon = "send", disabled = true },
	}
	if ad.citizenid == player.citizenid or is_staff(player) then
		table.insert(items, { label = say("remove"), icon = "trash", value = "remove" })
	end
	local choice = player:menu({ title = ad.name, subtitle = say("title"), items = items })
	if choice == "remove" and here(player) then
		remove(player, ad)
	end
	return choice ~= nil
end

XEL.registerCommand("ads", { help = function() return say("helpAds") end, playersOnly = true }, function(ctx)
	local player = ctx.player
	if not XEL.cooldown(player.source, "ads", 0.5) then
		return
	elseif #ads == 0 then
		return player:notify(say("none"))
	end
	local ad
	repeat
		local items = {}
		for i = #ads, 1, -1 do
			local one = ads[i]
			local source = number_of(one)
			table.insert(items, {
				label = source and say("author", { name = one.name, source = source }) or one.name,
				description = one.text,
				right = age(one),
				icon = "paper",
				value = one,
			})
		end
		ad = player:menu({ title = say("title"), items = items })
	until not ad or not here(player) or look(player, ad)
end)

---------------------------------------------------------------------------
-- The app in the game's phone (xel_phone)
---------------------------------------------------------------------------

local function phone_home()
	local rows = {}
	for i = #ads, 1, -1 do
		table.insert(rows, { text = `{ads[i].name}: {ads[i].text}`, go = `ad:{ads[i].id}` })
	end
	return {
		name = say("title"),
		head = say("title"),
		under = if #ads == 0 then say("none") else say("phoneCount", { count = #ads }),
		first = { text = say(Config.price > 0 and "phoneNew" or "phoneNewFree", { price = XEL.money(Config.price) }), go = "new" },
		list = say("helpAds"),
		rows = #rows > 0 and rows or { say("none") },
	}
end

XEL.registerCallback("phone", function(player, go)
	if type(go) == "string" and XEL.cooldown(player.source, "phone", 0.3) then
		if go == "new" then
			XEL.thread(function() -- the form stays while they write: the phone isn't kept waiting
				local form = player:input({ title = say("phoneNewFree"), fields = { { name = "text", label = say("phoneText"), type = "text", max = Config.length, required = true } } })
				if form and here(player) then
					place(player, tostring(form.text))
				end
			end)
			return phone_home()
		end
		local id, what = tonumber(go:match("^%a+:(%d+)$")), go:match("^(%a+):")
		for _, ad in ads do
			if ad.id ~= id then
				continue
			elseif what == "remove" then
				remove(player, ad)
				return phone_home()
			end
			local source = number_of(ad)
			local rows = { `{ad.name}, {age(ad)}`, ad.text, source and say("reach", { source = source }) or say("away") }
			if ad.citizenid == player.citizenid or is_staff(player) then
				table.insert(rows, { text = say("remove"), go = `remove:{ad.id}` })
			end
			return { deep = true, rows = rows }
		end
	end
	return phone_home()
end)
