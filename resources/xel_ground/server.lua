-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
local SLOTS, EVERY = 6, 300 -- milliseconds between two looks: things dropped together come together
local me = GetCurrentResourceName()
local piles, dirty = {}, false -- as xel_core last gave them
local slot_of, written, up = {}, {}, {} -- pile -> slot; slot -> its file's text; slot -> it runs
local told = false
local fresh, off = false, false -- one was just started; they aren't there at all

-- A platform build after p11.201 makes objects itself (prop.place), each in its own zone and with the game's own prompt on it:
-- then none of the slots is needed, and a press goes to xel_core (dropTake). Else the slots, as before.
local props = type(prop) == 'table' and type(prop.place) == 'function' and type(prop.remove) == 'function'
local prompts = props -- false once the platform refused words on an object
local placed, by_prop = {}, {} -- pile -> {prop, model, tint, words}; prop -> pile

local function number(v)
	return type(v) == 'number' and v == v and v > -100000 and v < 100000
end

-- The colour of a pile's object: the item's own, or the one of its line in Config.tints. Nil on a box, or for a bad one.
local function tint_for(pile, model)
	local tint = pile.tint or Config.tints and Config.tints[pile.item]
	if not pile.item or model ~= Config.models[pile.item] or not number(tint) or tint % 1 ~= 0 or tint < 0 or tint > 31 then
		return nil
	end
	return tint
end

-- The object for a pile: the thing itself when there is only one kind of it, else a box. Two objects of one model closer
-- than two metres can be taken for each other by the platform, so a neighbour gets another box.
local function model_for(pile, chosen)
	local wanted = {}
	local model = pile.item and Config.models[pile.item]
	if pile.item and not model then
		for _, like in ipairs(Config.like or {}) do
			if pile.item:sub(1, #like[1]) == like[1] then
				model = Config.models[like[2]]
				break
			end
		end
	end
	wanted[1] = model
	for i = 0, #Config.boxes - 1 do
		wanted[#wanted + 1] = Config.boxes[(pile.id + i) % #Config.boxes + 1]
	end
	for _, model in ipairs(wanted) do
		local free = true
		for _, other in ipairs(chosen) do
			local dx, dy, dz = other.x - pile.x, other.y - pile.y, other.z - pile.z
			if other.model == model and dx * dx + dy * dy + dz * dz < 2.5 * 2.5 then
				free = false
			end
		end
		if free then
			return model
		end
	end
	return wanted[1]
end

-- How high its object is put: on the ground, whichever point of it the game measures from.
local function height(pile, model)
	return pile.z - Config.down + (Config.lift and Config.lift[model] or 0)
end

local function tip(model)
	return Config.tip and Config.tip[model] or 0
end

-- A slot is made anew as a whole, and what is in it blinks. So a new pile goes where its neighbours aren't.
local function slot_for(pile, all)
	local best, most = 1, -1
	for n = 1, SLOTS do
		local least = 1e9
		for _, other in ipairs(all) do
			if slot_of[other.id] == n then
				local dx, dy = other.x - pile.x, other.y - pile.y
				least = math.min(least, dx * dx + dy * dy)
			end
		end
		if least > most then
			best, most = n, least
		end
	end
	return best
end

local function apply()
	local list, seen = {}, {}
	for _, pile in ipairs(piles) do
		-- A map file is the same in every world: only what lies in the main one.
		if not pile.zone or pile.zone == 0 then
			list[#list + 1] = pile
			seen[pile.id] = true
		end
	end
	for id in pairs(slot_of) do
		if not seen[id] then
			slot_of[id] = nil
		end
	end
	local texts, chosen = {}, {}
	for _, pile in ipairs(list) do
		slot_of[pile.id] = slot_of[pile.id] or slot_for(pile, list)
		local model = model_for(pile, chosen)
		chosen[#chosen + 1] = { x = pile.x, y = pile.y, z = pile.z, model = model }
		local n = slot_of[pile.id]
		texts[n] = texts[n] or {}
		table.insert(texts[n], ('{"model":"0x%s","pos":[%.3f,%.3f,%.3f],"rotation":[%d,0,%d],"solid":%s,"frozen":%s,"distance":%d}'):format(
			model, pile.x, pile.y, height(pile, model), tip(model), (pile.id * 67) % 360, tostring(Config.solid), tostring(Config.frozen or tip(model) ~= 0), Config.distance))
	end
	for n = 1, SLOTS do
		local text = texts[n] and '{"version":1,"objects":[' .. table.concat(texts[n], ',') .. ']}' or nil
		if text ~= written[n] then
			written[n] = text
			if not text then
				up[n] = nil
				ExecuteCommand('stop ' .. me .. '_' .. n)
			elseif SaveResourceFile(me, 'slots/' .. n .. '/maps/pile.map.json', text) then
				up[n] = true
				ExecuteCommand('restart ' .. me .. '_' .. n)
				if fresh == false then
					fresh = true
				end
			elseif not told then
				told = true
				print("can't write into resources/" .. me .. '/slots: nothing dropped is shown')
			end
		end
	end
end

local function unplace(id)
	local p = placed[id]
	if p then
		placed[id], by_prop[p.prop] = nil, nil
		pcall(prop.remove, p.prop)
	end
end

-- The objects as xel_core last gave them: a new model or colour is a new object, new words are changed on it.
local function place_all()
	local had = prompts
	local seen, chosen = {}, {}
	for _, pile in ipairs(piles) do
		seen[pile.id] = true
	end
	for id in pairs(placed) do
		if not seen[id] then
			unplace(id)
		end
	end
	for _, pile in ipairs(piles) do
		local model = model_for(pile, chosen)
		chosen[#chosen + 1] = { x = pile.x, y = pile.y, z = pile.z, model = model }
		local words, tint = prompts and pile.prompt or nil, tint_for(pile, model)
		local p = placed[pile.id]
		if p and p.model == model and p.tint == tint then
			if p.words ~= words and type(prop.set) == 'function' and pcall(prop.set, p.prop, { interact = words or false }) then
				p.words = words
			end
		else
			unplace(pile.id)
			local spec = {
				model = '0x' .. model, x = pile.x, y = pile.y, z = height(pile, model), rx = tip(model), heading = (pile.id * 67) % 360,
				solid = Config.solid, frozen = Config.frozen or tip(model) ~= 0, distance = Config.distance, zone = pile.zone, tint = tint,
				interact = words, data = { pile = pile.id },
			}
			local ok, id = pcall(prop.place, spec)
			if not ok and words then
				-- A platform from before prompts on objects: the object alone, and XEL's prompt.
				prompts, words, spec.interact = false, nil, nil
				ok, id = pcall(prop.place, spec)
			end
			if ok and type(id) == 'number' then
				placed[pile.id] = { prop = id, model = model, tint = tint, words = words }
				by_prop[id] = pile.id
			else
				print('xel_ground: no object for pile ' .. pile.id .. ': ' .. tostring(id))
			end
		end
	end
	if had and not prompts then
		-- xel_core was told the objects carry the prompt: now it gives XEL's own again.
		pcall(function()
			exports.xel_core:dropsAgain()
		end)
	end
end

-- From xel_core, each time something changed: all there is, {{id, x, y, z, zone?, item?, tint?, prompt?}}. `prompt`: the words
-- of the game's own prompt. The answer: "prompts" when the objects carry them, so that XEL's prompt is left out there.
exports('show', function(list)
	local clean, worded = {}, false
	for _, pile in ipairs(type(list) == 'table' and list or {}) do
		if type(pile) == 'table' and number(pile.id) and number(pile.x) and number(pile.y) and number(pile.z) and #clean < 300 then
			clean[#clean + 1] = {
				id = math.floor(pile.id), x = pile.x + 0.0, y = pile.y + 0.0, z = pile.z + 0.0,
				zone = number(pile.zone) and pile.zone >= 0 and math.floor(pile.zone) or nil,
				item = type(pile.item) == 'string' and pile.item or nil,
				tint = number(pile.tint) and pile.tint or nil,
				prompt = type(pile.prompt) == 'string' and pile.prompt ~= '' and pile.prompt:sub(1, 60) or nil,
			}
			worded = worded or clean[#clean].prompt ~= nil
		end
	end
	piles, dirty = clean, true
	-- "prompts" only when there are words to put on them: with `interaction = "menus"` xel_core gives none.
	if props then
		return prompts and worded and 'prompts' or 'objects'
	end
	return true
end)

-- The game's own prompt on one of ours was pressed. The platform checked 4 m from where it put it; xel_core looks again.
if props then
	AddEventHandler('prop_interact', function(player, id, data)
		local pile = by_prop[id]
		if pile and type(data) == 'table' and data.pile == pile then
			pcall(function()
				exports.xel_core:dropTake(player, pile)
			end)
		end
	end)
end

CreateThread(function()
	-- Started again while xel_core ran on: what lies there already.
	pcall(function()
		exports.xel_core:dropsAgain()
	end)
	if props then
		-- The slots of before would show the same things twice.
		for n = 1, SLOTS do
			if pcall(function() return exports[me .. '_' .. n]:here() end) then
				ExecuteCommand('stop ' .. me .. '_' .. n)
			end
		end
	end
	while true do
		Wait(EVERY)
		if dirty and props then
			dirty = false
			place_all()
		elseif dirty and not off then
			dirty = false
			apply()
		elseif fresh then
			-- The first time, see that they are there: else the server's window would say so at each drop.
			fresh = nil
			local there = false
			for n in pairs(up) do
				there = there or pcall(function()
					return exports[me .. '_' .. n]:here()
				end)
			end
			if not there then
				off = true
				print('resources/' .. me .. '_1 and the others are missing: what is dropped has no object. See the README of ' .. me .. '.')
			end
		end
	end
end)

AddEventHandler('onResourceStop', function(name)
	if name == me then
		for n in pairs(up) do
			ExecuteCommand('stop ' .. me .. '_' .. n)
		end
	end
end)
