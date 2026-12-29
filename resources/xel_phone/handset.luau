-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The phone in the hand is the item they carry: its shape and its colour, in their own game and on them in everyone else's.
-- A platform that knows the shape alone leaves the colour to the game.

if type(phone) ~= "table" or type(phone.model) ~= "function" then
	return
end

local EVERY = 5000 -- milliseconds between two looks at who is around: what was set before they came close

local function valid(model, tint): (string?, number?)
	if type(model) ~= "string" or not model:match("^%x+$") or #model ~= 16 then
		return nil, nil
	end
	return model, type(tint) == "number" and tint % 1 == 0 and tint >= 0 and tint <= 23 and tint or nil
end

local mine

function PHONE_HANDSET(state)
	local model, tint = valid(state and state.model, state and state.tint)
	local key = `{model} {tint}`
	if key ~= mine and pcall(phone.model, model, tint) then
		mine = key
	end
end

if type(phone.copy_model) ~= "function" or type(player_data) ~= "table" or type(player_data.get) ~= "function" then
	return
end

local others = {} -- by player, what their copy was given

local function other(id: number)
	local model, tint = valid(player_data.get(id, "xel_phone:model"), player_data.get(id, "xel_phone:tint"))
	local key = model and `{model} {tint}` or nil
	if key ~= others[id] and pcall(phone.copy_model, id, model, tint) then
		others[id] = key
	end
end

on("player_data", function(id, key)
	if (key == "xel_phone:model" or key == "xel_phone:tint") and id ~= 0 and id ~= me().id then
		other(id)
	end
end)

set_interval(EVERY, function()
	for _, player in players() do
		if player.id ~= me().id then
			other(player.id)
		end
	end
end)
