-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What the platform can do. There are several, and builds of each: XEL never asks for a name or a number, only whether a
-- function is there. Each script looks for itself and has another way where one is missing. This is the list of
-- them in words, for whoever runs the server: what theirs lacks, and what players get instead.

Platform = {}

local function has(from: any, ...: string): boolean
	if type(from) ~= "table" then
		return false
	end
	for _, name in { ... } do
		if type(from[name]) ~= "function" then
			return false
		end
	end
	return true
end

-- {id, what the game does with it, what there is without it, whether it is there}. An id is said to the server: letters only.
local GAME = {
	{ "menus", "the game's own button and lists", "XEL's prompts and menus", function() return has(ui, "prompt", "prompt_pressed", "list_menu", "list_menu_highlight", "list_menu_pressed") end },
	{ "target", "the game's targeting", "the menus on F5 and F6", function() return has(target, "add", "remove") end },
	{ "passers", "a button on passers-by one aims at", "nothing on them", function() return has(peds, "focus") end },
	{ "cuffs", "the game's stance in handcuffs", "a gesture", function() return has(ped, "cuff") end },
	{ "food", "food held and eaten the game's way", "a gesture", function() return has(ped, "hold_item", "held_item", "put_item") end },
	{ "seat", "knowing at once who sits where", "what the vehicle says", function() return has(seat, "current") or has(car, "model") end },
	{ "accessories", "one accessory off by itself", "the whole look made again", function() return has(skin, "take_off") end },
	{ "marks", "400 more marks and areas on the map", "the nearest 100, without areas", function() return has(map, "blips") end },
	{ "prompts", "hiding buttons of the game", "they stay in sight", function() return has(interaction, "hide_prompts") end },
	{ "shops", "hiding what the game's shops may not sell", "it stays in sight", function() return has(shop, "hide") end },
	{ "thrown", "seeing at once what others throw", "seen by the others 10 minutes later", function() return has(prop, "nearest", "hide") or has(objects, "nearest", "hide") end },
	{ "machines", "one's own movements in the cash machines", "the game's list", function() return has(atm, "movements") end },
}
local SERVER = {
	{ "bag", "a bag carried the game's way", "hung on the back, without its strap", function() return has(props, "wear") or has(props, "carry") end },
	{ "parts", "parts of a gun seen by the others", "only their owner sees them", function() return type(set_weapon_parts) == "function" end },
	{ "holds", "handcuffs put on by the server", "the player's own game holds them still", function() return type(cuff) == "function" end },
	{ "attach", "someone carried or led along", "led step by step, not carried", function() return type(attach_player) == "function" and type(detach_player) == "function" end },
	{ "locks", "vehicles that lock", "no locks", function() return type(car_lock) == "function" end },
}

-- The ids of what isn't there, on this side.
function Platform.missing(): { string }
	local out = {}
	for _, f in if CLIENT then GAME else SERVER do
		if not f[4]() then
			table.insert(out, f[1])
		end
	end
	return out
end

if CLIENT then
	return
end

local MOST = 5 -- different games told of in the console: a changed one can say anything
local told, sets = {}, 0
local last = nil -- what the last game to come lacks

local function lines_of(list, missing: { [string]: boolean }): { string }
	local out = {}
	for _, f in list do
		if missing[f[1]] then
			table.insert(out, `  no {f[2]}: {f[3]}`)
		end
	end
	return out
end

local function own(): { string }
	local missing = {}
	for _, id in Platform.missing() do
		missing[id] = true
	end
	return lines_of(SERVER, missing)
end

-- What there is to say, for the console when XEL starts and for /xel.
function Platform.lines(): { string }
	local out = own()
	for _, line in last or {} do
		table.insert(out, line)
	end
	if #out > 0 then
		table.insert(out, 1, "This platform does without some of it. XEL has another way for each:")
	elseif last then
		out[1] = "This platform has all that XEL can use"
	end
	return out
end

function Platform.start()
	local out = own()
	if #out > 0 then
		print("This platform's server does without some of it. XEL has another way for each:")
		for _, line in out do
			print(line)
		end
	end
end

-- A player's game says what it lacks as it says hello. Only known words are read, and nothing goes by them.
function Platform.heard(list: any)
	if type(list) ~= "table" then
		return
	end
	local missing = {}
	for i = 1, math.min(#list, #GAME) do
		if type(list[i]) == "string" then
			missing[list[i]] = true
		end
	end
	local out = lines_of(GAME, missing)
	last = out
	local key = table.concat(out, "\n")
	if key == "" or told[key] or sets >= MOST then
		return
	end
	told[key] = true
	sets += 1
	print("The players' game does without some of it. XEL has another way for each:")
	for _, line in out do
		print(line)
	end
end
