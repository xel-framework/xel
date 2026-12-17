-- Puts on what the server names. It is asked for again and again: that costs nothing while it
-- is worn, and brings the clothes back after a death, a new body or a hiccup of the game.
-- The look is the whole outfit (`replace`): the body's own clothes come off first, on any body
-- the game can dress.

local able = type(skin) == "table" and type(skin.outfit) == "function" and type(skin.outfit_done) == "function"
local body, items = nil, nil -- the 16 hex digits of the body they are for, and the clothes
-- While a look of ours is on: the key of the body's own look, to make it again when nothing of
-- ours is wanted any more (no call takes a look off: the body is made again in its own).
local own = nil -- {body, preset}
local said = nil -- the last reason a look wasn't taken, said once
-- After a death the game takes our pieces off again a few seconds after the respawn, while
-- FasterMP still counts them as on: asking for the same look then does nothing. So the look
-- is asked again as another one (the same pieces with their plain colour named), which has
-- every piece checked and put back. `died`: they were dead; `again`: when to ask, in order.
local BASE_COLOUR = "44e21c90" -- the plain colour every piece has
local died = false
local again = {}
local other = false -- the look asked with its colours named

local function full(model: string): string
	return string.rep("0", 16 - #model) .. model:lower()
end

local function dress()
	if not able or not items or #items == 0 or not XEL.isLoaded() then
		return
	end
	if skin.current() ~= body then
		return
	end
	if not own or own.body ~= body then
		own = { body = body, preset = skin.preset() }
	end
	if again[1] and now() >= again[1] then
		table.remove(again, 1)
		other = not other
		print(`clothes: asked again after the respawn ({#again} more)`)
	end
	local look = { items = items, replace = true }
	if other then
		look.variants = {}
		for i, item in items do
			look.variants[i] = { item, BASE_COLOUR }
		end
	end
	-- Refused while the body changes or they are down: the next time will do.
	local called, ok, why = pcall(skin.outfit, look)
	if not called then
		print("clothes: " .. tostring(ok))
		items = nil
	elseif ok == false then
		if why == "you are dead" then
			died = true
		elseif other then
			other = false -- the colour named wasn't taken: the plain look again, the next time
		end
		if why ~= said then
			said = why
			print("clothes not on yet: " .. tostring(why))
		end
	elseif ok then
		said = nil
		if died then
			died = false
			again = { now() + 5, now() + 12 }
		end
	end
end

-- Nothing of ours wanted: the body in its own look again, if one of ours was on it.
local function undress()
	if own and able and skin.current() == own.body then
		skin.set(own.body, own.preset)
	end
	own = nil
end

net.on("xel_clothing:wear", function(model, list, _strip)
	if type(model) ~= "string" or type(list) ~= "table" or #model > 16 then
		return
	end
	if model == "" then
		body, items = nil, nil
		own = nil -- they left: nothing to give back
		return
	end
	body, items = full(model), list
	if #list == 0 then
		undress()
		return
	end
	dress()
end)

set_interval(500, dress)

on("resource_started", function()
	net.emit("xel_clothing:hello", able)
end)
XEL.on("playerLoaded", function()
	net.emit("xel_clothing:hello", able)
end)
