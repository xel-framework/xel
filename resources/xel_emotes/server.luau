-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The menu of gestures. The list is in emotes.luau; the player's own game plays the one
-- it is told to, and the others see it on their screens.

local platform_player = player -- the platform's own record: {pos, car, ...}
local ORDER = {
	"attitude", "talk", "greet", "dance", "ground", "lying", "kneel", "seat", "lean",
	"smoke", "phone", "use", "workout", "sport", "work", "hurt", "fear",
}
local HANDS = "handsup" -- the gesture with a key of its own
local MANY = 40 -- a group with more than this opens on its parts

local function texts()
	return Config.text[XEL.language(Config.locale)] or Config.text.en
end

local function say(key: string, values): string
	return (((texts()[key] or Config.text.en[key]):gsub("{(%w+)}", values or {})))
end

local function group_name(group: string): string
	return texts().groups[group] or Config.text.en.groups[group] or group
end

local function part_name(part: string): string
	-- The config of an older version has no parts.
	return texts().parts and texts().parts[part] or Config.text.en.parts and Config.text.en.parts[part] or part
end

-- A place of the list -> the dictionary and the clip, with {sex} or {s} where they differ.
local function clip_of(place: string): (string, string)
	local at = place:find(":", 1, true)
	if not at then
		return `ambient@scenarios@{place}@\{sex}_a@average@base`, "base"
	end
	local dict = place:sub(1, at - 1)
	return if dict:sub(1, 1) == "~" then "ambient@scenarios@" .. dict:sub(2) else dict, place:sub(at + 1)
end

-- {name, "group/part", place, words, sex?, seconds?}, as emotes.luau explains.
local all, by_name = {}, {}
local groups = {} -- group -> its gestures
local parts = {} -- group -> the names of its parts, in the list's order, "other" last
local of_part = {} -- "group/part" -> its gestures
local walking = {} -- what one does while walking
for _, name in Config.walking or { HANDS } do -- the config of an older version has no such list
	walking[name] = true
end
local hidden = {}
for _, name in Config.hidden do
	hidden[name] = true
end
for _, e in Emotes do
	local name, part = e[1], e[2]
	local group = part:match("^[^/]+") :: string
	if not (hidden[name] or hidden[group] or hidden[part]) then
		local dict, clip = clip_of(e[3])
		local one = { name = name, group = group, part = part, dict = dict, clip = clip, words = e[4]:split(" "), sex = e[5] ~= "" and e[5] or nil, seconds = e[6] }
		table.insert(all, one)
		by_name[name] = one
		groups[group] = groups[group] or {}
		table.insert(groups[group], one)
		if not of_part[part] then
			of_part[part] = {}
			parts[group] = parts[group] or {}
			local list = parts[group]
			table.insert(list, if #list > 0 and list[#list]:match("/other$") then #list else #list + 1, part)
		end
		table.insert(of_part[part], one)
	end
end

-- "Phone, smoking 2", in the server's language: the number is the one of its name.
local function label(e): string
	local words = EmoteWords[XEL.language(Config.locale)] or EmoteWords.en
	local said = {}
	for _, w in e.words do
		if w ~= "" then
			table.insert(said, words[w] or EmoteWords.en[w] or w)
		end
	end
	local number = e.name:match("_(%d+)$")
	local text = (if #said == 0 then say("plain") else table.concat(said, ", ")) .. (if number then " " .. number else "")
	local first = utf8.offset(text, 2) or #text + 1
	local letter = text:sub(1, first - 1)
	return (if #letter == 1 then letter:upper() else letter) .. text:sub(first)
end

local recent = {} -- citizen id -> names, the last one first

local function remember(player, name: string)
	if Config.recent < 1 then
		return
	end
	local list = recent[player.citizenid] or {}
	local at = table.find(list, name)
	if at then
		table.remove(list, at)
	end
	table.insert(list, 1, name)
	list[Config.recent + 1] = nil
	recent[player.citizenid] = list
end

-- Nil, or why they can't move about as they like now.
local function hindered(player): string?
	if player.metadata.isDead or player.metadata.cuffed or call("xel_carry", "busy", player.source) == true then
		return "busy"
	end
	local p = player.source and platform_player(player.source)
	return p and type(p.car) == "table" and "inCar" or nil
end

-- What each player does now, by its name, until their game says it is over. For other resources: hands up, say.
local doing = {}
provide("gesture", function(source)
	return doing[source]
end)
net.on("xel_emotes:ended", function(source)
	doing[source] = nil
end)
on("player_left", function(p)
	doing[p.id] = nil
end)

local function play(player, e)
	local why = hindered(player)
	if why then
		return player:notify(say(why), "warning")
	end
	-- What the game has for one sex only, everyone plays with that one's clip.
	local s = e.sex or (player.sex == "f" and "f" or "m")
	local who = { s = s, sex = if s == "f" then "female" else "male" }
	local dict, clip = e.dict:gsub("{(%w+)}", who), e.clip:gsub("{(%w+)}", who)
	net.emit(player.source, "xel_emotes:play", dict, clip, e.seconds and e.seconds * 1000, walking[e.name])
	doing[player.source] = e.name
	remember(player, e.name)
end

local function stop(player)
	net.emit(player.source, "xel_emotes:stop")
end

-- A list of gestures that stays open, so that one can try them in a row.
local function browse(player, title: string, list)
	local at = 1
	while player.source do
		local items = {}
		for i, e in list do
			items[i] = { label = label(e), description = e.name, value = i }
		end
		local choice = player:menu({ title = title, items = items, at = at })
		if not choice then
			return
		end
		at = choice
		play(player, list[choice])
	end
end

-- A group: its gestures, or first its parts when there are too many to go through.
local function open_group(player, group: string)
	if #groups[group] <= MANY or #parts[group] < 2 then
		return browse(player, group_name(group), groups[group])
	end
	local at = 1
	while player.source do
		local items = {}
		for i, part in parts[group] do
			items[i] = { label = part_name(part), right = tostring(#of_part[part]), value = i }
		end
		local choice = player:menu({ title = group_name(group), items = items, at = at })
		if not choice then
			return
		end
		at = choice
		local part = parts[group][choice]
		browse(player, part_name(part), of_part[part])
	end
end

local function search(player)
	local form = player:input({ title = say("search"), fields = { { name = "text", label = say("searchLabel"), type = "text", min = 1, max = 30, required = true } } })
	local text = form and XEL.trim(form.text):lower()
	if not text or text == "" then
		return
	end
	local wanted = text:split(" ")
	local found = {}
	for _, e in all do
		local about = (`{e.name} {label(e)} {group_name(e.group)} {part_name(e.part)}`):lower()
		local is = true
		for _, word in wanted do
			is = is and about:find(word, 1, true) ~= nil
		end
		if is then
			table.insert(found, e)
		end
	end
	if #found == 0 then
		return player:notify(say("nothing"), "warning")
	end
	browse(player, `{say("search")}: {text}`, found)
end

local open = {} -- player numbers with the menu open

local function menu(player)
	local source = player.source
	if open[source] then
		return
	end
	local why = hindered(player)
	if why then
		return player:notify(say(why), "warning")
	end
	open[source] = true
	local at = 1
	while player.source do
		local items = {
			{ label = say("stop"), icon = "cross", value = "stop" },
			{ label = say("search"), icon = "info", value = "search" },
		}
		local last = {}
		for _, name in recent[player.citizenid] or {} do
			table.insert(last, by_name[name])
		end
		if #last > 0 then
			table.insert(items, { label = say("recent"), right = tostring(#last), value = "recent" })
		end
		for _, group in ORDER do
			if groups[group] then
				table.insert(items, { label = group_name(group), right = tostring(#groups[group]), value = group })
			end
		end
		local choice = player:menu({ title = say("title"), items = items, at = at })
		if not choice then
			break
		end
		for i, item in items do
			if item.value == choice then
				at = i
			end
		end
		if choice == "stop" then
			stop(player)
		elseif choice == "search" then
			search(player)
		elseif choice == "recent" then
			browse(player, say("recent"), last)
		else
			open_group(player, choice)
		end
	end
	open[source] = nil
end

XEL.registerCommand("emotes", { help = function() return say("helpMenu") end, playersOnly = true }, function(ctx)
	menu(ctx.player)
end)

XEL.registerCommand("e", {
	help = function() return say("helpPlay") end,
	playersOnly = true,
	args = { { name = "name", type = "string", optional = true, help = "a name of the menu, or stop" } },
}, function(ctx, args)
	if not args.name then
		return menu(ctx.player)
	end
	local name = args.name:lower()
	if name == "stop" then
		return stop(ctx.player)
	end
	if not by_name[name] then
		return ctx.player:notify(say("unknown", { name = args.name:sub(1, 40) }), "error")
	end
	if XEL.cooldown(ctx.source, "emote", 0.5) then
		play(ctx.player, by_name[name])
	end
end)

-- Their game asks for the keys, and says when it can't play anything.
net.on("xel_emotes:hello", function(source, able)
	-- The config of an older version has no key for the hands. Left out of the list, the gesture has none either.
	local hands = by_name[HANDS] and Config.handsKey or ""
	net.emit(source, "xel_emotes:keys", { menu = Config.menuKey, stop = Config.stopKey, hands = hands })
	if able == false then
		local player = XEL.getPlayer(source)
		if player then
			player:notify(say("old"), "warning")
		end
	end
end)

net.on("xel_emotes:menu", function(source)
	local player = XEL.getPlayer(source)
	if player and XEL.cooldown(source, "emotes", 0.7) then
		XEL.thread(menu, player)
	end
end)

-- The key of the hands: up, or down again when they are up.
net.on("xel_emotes:hands", function(source)
	local player = XEL.getPlayer(source)
	if not player or not by_name[HANDS] or not XEL.cooldown(source, "emote", 0.5) then
		return
	elseif doing[source] == HANDS then
		return stop(player)
	end
	play(player, by_name[HANDS])
end)

XEL.on("playerUnloaded", function(player, _, source)
	open[source] = nil
	recent[player.citizenid] = nil
end)
XEL.on("playerDown", function(player)
	if player.source then
		stop(player)
	end
end)
