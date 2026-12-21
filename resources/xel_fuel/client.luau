-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Keeps the engine off while the server says so. Only the driver's own game can.
--
-- The platform has one hold on the engine for all resources: the last to ask has it, and
-- when that one lets go, nobody has. So it is asked for on every frame (that costs
-- nothing): whoever else lets go, ours is back at once. And we never ask for "on", which
-- would start an engine that another resource keeps off.

local able = type(car) == "table" and type(car.engine) == "function"
local held, again = false, false

local function let_go()
	if held then
		held = false
		car.engine() -- only our own hold: the engine stays off, but they may start it
	end
end

net.on("xel_fuel:hold", function(on_)
	if not able then
		if on_ then
			net.emit("xel_fuel:old")
		end
	elseif on_ == true then
		-- The platform switches it off once and doesn't look again, and the game may start it after
		-- that, as when the driver has just sat down. Letting go for a frame makes it a new order.
		held, again = true, held
	else
		let_go()
	end
end)

on("tick", function()
	if again then
		again = false
		car.engine()
		return
	end
	-- False: they left the seat. The next car may be anyone's, and the server says it
	-- again every second if it has to.
	if held and not car.engine(false) then
		let_go()
	end
end)

-- The game's own pumps (Config.gamePumps): XEL's prompt at the one the player is at, and the key asks the server for the
-- pump's menu. The server checks where they stand. Games without `pump.near` (FasterMP p11.202 and older) do nothing here.
local pumps = type(pump) == "table" and type(pump.near) == "function"
local found = nil -- the pump their game sees within reach, {x, y, z}
local asking = false

local function prompt_text(): string
	local ok, lang = pcall(XEL.language, Config.locale)
	local words = ok and Config.text[lang] or Config.text.en
	return words.prompt or Config.text.en.prompt
end

local function stop()
	found = nil
	if asking then
		asking = false
		call("xel_core", "prompt", "xel_fuel", false)
	end
end

-- pump.near reads the map's parts: a few times a second, not every frame.
set_interval(250, function()
	if not Config.gamePumps or not pumps or not XEL.isLoaded() then
		return stop()
	end
	local ok, near = pcall(pump.near, 4)
	if ok and type(near) == "table" and tonumber(near.x) then
		found = near
	else
		stop()
	end
end)

-- The prompt is said again every frame while they are there, and tells whether the key was pressed.
on("tick", function()
	if not found then
		return
	end
	asking = true
	if call("xel_core", "prompt", "xel_fuel", prompt_text()) == true then
		net.emit("xel_fuel:pump", found.x, found.y, found.z)
	end
end)
