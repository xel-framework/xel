-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- An app in the game's own phone (Config.phoneApp): the balance, the identifier others send money to, and the last
-- movements. It is one of the phone's stock screens with our words in it (the platform's `phone`), not a page. It only shows
-- what the server says: the balance the core keeps in this game, and the movements it is asked for.

if not Config.phoneApp or type(phone) ~= "table" or type(phone.app_add) ~= "function" then
	return
end

local APP = "bank"
local SCREEN = "a4feb6f7" -- the stock screen it borrows: a head of two lines, two rows, and the list its second row opens
local HEAD, UNDER, FIRST, SECOND = "0C7108C0", "8C61189D", "BF03BCA5", "26806143" -- its words, by the game's labels
local LONGEST = 30 -- letters of a movement's own words in a row: the amount and the date have to fit too
local AGAIN = 3 -- seconds before the movements are asked for again

local id = nil -- the tile's, once it is there
local ICON = 10 -- times our icon is asked for at once; then one time in ICON
local picture, bare = nil, nil -- our icon's key; how often it was asked for, until the tile has it
local asked = -math.huge
local shown = nil -- the words the screen has: only what changed goes to the phone

local function say(key: string, values): string
	local ok, lang = pcall(XEL.language, Config.locale)
	local words = ok and Config.text[lang] or Config.text.en
	return ((words[key] or Config.text.en[key]):gsub("{(%w+)}", values or {}))
end

-- Cut between two letters, never inside one.
local function cut(text: string, most: number): string
	local stop = utf8.len(text) and utf8.len(text) > most and utf8.offset(text, most) or nil
	return if stop then text:sub(1, stop - 1) .. "..." else text
end

-- The screen reads its words when it opens: they are ready before.
local function balance()
	local me_ = XEL.player
	if not id or not me_ then
		return
	end
	local money = me_.money or {}
	local head, under = XEL.money(money.bank or 0), say("phoneCash", { cash = XEL.money(money.cash or 0) })
	local first = say("phoneId", { id = me_.citizenid })
	local key = head .. under .. first
	if key == shown then
		return
	end
	if pcall(phone.screen_texts, APP, { [HEAD] = head, [UNDER] = under, [FIRST] = first, [SECOND] = say("phoneHistory") }) then
		shown = key
	end
end

local function rows(list)
	local out = {}
	for _, m in list do
		table.insert(out, `{m.right}  {cut(tostring(m.label), LONGEST)}  {m.description}`)
	end
	if #out == 0 then
		out[1] = say("noMovements")
	end
	pcall(phone.screen_list, APP, out)
end

local function ask()
	if now() - asked < AGAIN then
		return
	end
	asked = now()
	XEL.callback("movements", function(list)
		if id and type(list) == "table" then -- nothing: what is there stays
			rows(list)
		end
	end)
end

-- After a restart or a cut the last one's picture may not be gone yet: asked again until the game takes ours.
local function dress()
	bare += 1
	if bare > ICON and bare % ICON ~= 0 then
		return
	end
	if not picture then
		local made, key = pcall(phone.picture, "bank", PHONE_ICON)
		picture = made and type(key) == "string" and key or nil
	end
	if picture then
		bare = nil
		pcall(phone.app_icon, APP, picture)
	end
end

local function add()
	if id and bare then
		dress()
	end
	local ok, there = pcall(phone.available)
	if id or not ok or not there or not XEL.isLoaded() then
		return
	end
	local fine, tile = pcall(phone.app_add, APP, say("phoneApp"), SCREEN, SCREEN, 1000) -- its icon too, until ours is in; after those of xel_phone
	if not fine or type(tile) ~= "string" then
		return
	end
	id, shown = tile, nil
	bare = 0
	dress()
	pcall(phone.capture, id) -- a row chosen is ours, never the stock screen's
	pcall(phone.screen_rows, APP, 0)
	for _, stock in Config.phoneHide or {} do
		pcall(phone.hide, stock)
	end
	rows({})
	balance()
	ask()
end

-- Another character: nothing of the last one's stays in the phone.
local function remove()
	if id then
		id = nil
		bare = nil
		pcall(phone.app_remove, APP)
	end
end

XEL.on("playerLoaded", add)
XEL.on("playerUnloaded", remove)
XEL.on("moneyChanged", balance)
set_interval(2000, add) -- the phone's own screens may not be there yet when they arrive

on("tick", function()
	if not id then
		return
	end
	local ok, events = pcall(phone.events)
	for _, e in ok and type(events) == "table" and events or {} do
		if e.app == id and (e.kind == "focus" or e.kind == "launch") then
			ask() -- as soon as they are on the tile: there when the list opens
		end
	end
end)
