-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Puts on what the server names. It is asked for again and again: that costs nothing while it
-- is worn, and brings the clothes back after a death, a new body or a hiccup of the game.

local able = type(skin) == "table" and type(skin.outfit) == "function" and type(skin.outfit_done) == "function"
local body, items = nil, nil -- the 16 hex digits of the body they are for, and the clothes
local stripped_at = -100
-- Another resource dresses them for a while (a uniform): it says so at least every three seconds.
local lent_till = -1
if type(provide) == "function" then
	provide("lend", function(on_)
		lent_till = on_ == true and now() + 3 or -1
		return true
	end)
end

local function full(model: string): string
	return string.rep("0", 16 - #model) .. model:lower()
end

local function dress()
	if not able or not items or #items == 0 or not XEL.isLoaded() or now() < lent_till or now() - stripped_at < 0.7 then
		return
	end
	if skin.current() == body then
		-- Refused while the body changes or they are down: the next time will do.
		local called, why = pcall(skin.outfit, { items = items })
		if not called then
			print("clothes: " .. tostring(why))
			items = nil
		end
	end
end

net.on("xel_clothing:wear", function(model, list, strip)
	if type(model) ~= "string" or type(list) ~= "table" or #model > 16 then
		return
	end
	if model == "" then
		body, items = nil, nil
		return
	end
	body, items = full(model), list
	if strip and able and skin.current() == body then
		-- The game only puts clothes on. The same body again comes as it was made.
		skin.set(model)
		stripped_at = now()
	end
	dress()
end)

set_interval(500, dress)

XEL.onStart(function()
	net.emit("xel_clothing:hello", able)
end)
XEL.on("playerLoaded", function()
	net.emit("xel_clothing:hello", able)
end)
