-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Parts of guns are items. Fitted, one leaves the pockets and is written on the gun's own item, `metadata.parts`: so it goes
-- wherever that gun goes. The player's game asks what is on a gun as it comes to the hand, and puts it there (client.luau).

local record = player -- the platform's player(id): elsewhere `player` is a character
local english = Config.text.en
local able = {} -- source -> their game can fit parts

local function say(key: string, values): string
	local text = Config.text[XEL.language(Config.locale)] or english
	return (((text[key] or english[key]):gsub("{(%w+)}", values or {})))
end

local by_hash = {} -- the game's number for a gun -> its item
for name, gun in Config.guns do
	by_hash[tonumber(gun.hash, 16)] = name
end

net.on("xel_gunparts:able", function(source, yes)
	able[source] = yes == true or nil
end)
on("player_left", function(p)
	able[p.id] = nil
end)

-- What is fitted on a gun's item, of what this server still has: { suppressor = true, ... }, and how many.
local function fitted(name: string, item)
	local own = type(item.metadata) == "table" and item.metadata.parts
	local list, n = {}, 0
	for _, part in type(own) == "table" and own or {} do
		if type(part) == "string" and Config.parts[part] and Config.guns[name][part] and not list[part] then
			list[part] = true
			n += 1
		end
	end
	return list, n
end

-- The item of a gun, by its name. The game knows one gun of each model: of two in the pockets, the one with the most on it.
local function find(player, name: string)
	local inventory = player:getInventory()
	local best, most = nil, -1
	for _, item in inventory and inventory.items or {} do
		if item.name == name then
			local _, n = fitted(name, item)
			if n > most then
				best, most = item, n
			end
		end
	end
	return best
end

-- The gun in their hand: its name and its item, or nil and what to tell them.
local function in_hand(player)
	local who = player.source and record(player.source)
	if not who or player.metadata.isDead or player.metadata.cuffed or type(who.car) == "table" then
		return nil, "unable"
	elseif not able[player.source] then
		return nil, "notHere"
	end
	local name = type(who.weapon) == "string" and by_hash[tonumber(who.weapon, 16) or 0]
	local item = name and find(player, name)
	if not item then
		return nil, "needGun"
	end
	return name, item
end

local function tell(player)
	if player.source then
		net.emit(player.source, "xel_gunparts:again")
	end
end

-- The gun with `list` on it, instead of what it had. `take` and `give`: the part that goes on, the one that comes off.
local function write(player, name: string, item, list, take: string?, give: string?)
	local names = {}
	for part in list do
		table.insert(names, part)
	end
	table.sort(names)
	local metadata = table.clone(item.metadata or {})
	metadata.parts = if #names > 0 then names else nil
	local takes = { { name = name, count = 1, slot = item.slot, metadata = item.metadata or {} } }
	local gives = { { name = name, count = 1, metadata = metadata } }
	if take then
		table.insert(takes, { name = take, count = 1 })
	end
	if give then
		table.insert(gives, { name = give, count = 1 })
	end
	return player:exchange({ take = takes, give = gives }, "gun parts")
end

local busy = {}
local function work(player, label: string): boolean
	local source, who = player.source, player.source and record(player.source)
	if not who or busy[source] then
		return false
	end
	local held = who.weapon
	busy[source] = true
	local ok, done = pcall(player.progress, player, {
		label = label,
		ms = Config.ms,
		stop = function()
			local still = record(source)
			return not still or still.weapon ~= held
		end,
	})
	busy[source] = nil
	return ok and done
end

local function fit(player, part: string)
	local name, item = in_hand(player)
	if not name then
		return player:notify(say(item), "warning")
	end
	local gun, on = Config.guns[name], fitted(name, item)
	if not gun[part] then
		return player:notify(say("noFit"), "warning")
	elseif on[part] then
		return player:notify(say("already"), "warning")
	elseif not work(player, say("fitting")) then
		return
	end
	-- Asked again: a bar is long enough to have given the gun away.
	local again, now_item = in_hand(player)
	if again ~= name then
		return player:notify(say("needGun"), "warning")
	end
	on = fitted(name, now_item)
	-- One thing in each place: a sight takes the place of the one there, which comes back.
	local off = nil
	for other in on do
		if gun[other][2] == gun[part][2] then
			off = other
		end
	end
	if off then
		on[off] = nil
	end
	on[part] = true
	local ok, reason = write(player, name, now_item, on, part, off)
	if not ok then
		return player:notify(say(if reason == "no_room" or reason == "too_heavy" then "full" else "failed"), "error")
	end
	tell(player)
	player:notify(say("on", { part = say(part) }), "success")
end

local function take_off(player)
	local name, item = in_hand(player)
	if not name then
		return player:notify(say(item), "warning")
	end
	local rows = {}
	for part in fitted(name, item) do
		table.insert(rows, { label = say(part), value = part, icon = "tool" })
	end
	table.sort(rows, function(a, b)
		return a.label < b.label
	end)
	if #rows == 0 then
		return player:notify(say("nothing"), "warning")
	end
	local part = if #rows == 1 then rows[1].value else player:menu({ title = say("which"), items = rows, game = true })
	if not part or not work(player, say("takingOff")) then
		return
	end
	local again, now_item = in_hand(player)
	local on = again == name and fitted(name, now_item)
	if not on or not on[part] then
		return player:notify(say("needGun"), "warning")
	end
	on[part] = nil
	local ok, reason = write(player, name, now_item, on, nil, part)
	if not ok then
		return player:notify(say(if reason == "no_room" or reason == "too_heavy" then "full" else "failed"), "error")
	end
	tell(player)
	player:notify(say("off", { part = say(part) }), "success")
end

for part, def in Config.parts do
	XEL.registerItem(part, {
		label = function()
			return say(part)
		end,
		description = function()
			return say("about")
		end,
		weight = def.weight,
		arms = true,
	})
	XEL.registerUsableItem(part, function(player)
		if XEL.cooldown(player.source, "part", 0.5) then
			fit(player, part)
		end
	end)
end

XEL.registerAction("partoff", {
	label = function()
		return say("takeOff")
	end,
	everyone = true,
	icon = "tool",
}, function(player)
	if XEL.cooldown(player.source, "part", 0.5) then
		take_off(player)
	end
end)

-- What belongs on the gun this game has in its hand now: { { the part, its place }, ... }.
XEL.registerCallback("parts", function(player, hash)
	local name = type(hash) == "string" and by_hash[tonumber(hash, 16) or 0]
	local item = name and find(player, name)
	local list = {}
	for part in item and fitted(name, item) or {} do
		table.insert(list, Config.guns[name][part])
	end
	if item and type(set_weapon_parts) == "function" then -- the others' games put them on the gun they see
		local hashes = {}
		for _, part in list do
			table.insert(hashes, part[1])
		end
		pcall(set_weapon_parts, player.source, Config.guns[name].hash, hashes)
	end
	return list
end)
