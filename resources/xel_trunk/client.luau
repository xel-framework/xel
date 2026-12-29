-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Opens and shuts the boot when the server says so. The server asks the game that runs the car (its holder), the
-- only one whose door moves for everyone. A platform build without car.door leaves the boot as it is.
-- And at a boot that stands open: the button that opens what is in it, in the place of the game's own, which know
-- nothing of XEL's items.

local able = type(car) == "table" and type(car.door) == "function"

net.on("xel_trunk:boot", function(object, open)
	if able and type(object) == "number" and type(open) == "boolean" then
		pcall(car.door, object, "boot", open)
	end
end)

if type(car) ~= "table" or type(car.doors) ~= "function" or type(call) ~= "function" then
	return -- the actions menu and /trunk remain
end

local CORE, ME = "xel_core", "xel_trunk"
local words, at, spot = nil, nil, nil -- what the button says; the car at whose back they stand, and where its button goes
local open_, till = false, 0

net.on("xel_trunk:words", function(text)
	if type(text) ~= "string" then
		return
	end
	words = text
	-- The game's own actions at a boot (stow the long guns, put the bag down). Its lid still opens and shuts by its own.
	if type(interaction) == "table" and type(interaction.block) == "function" then
		local ok, why = pcall(interaction.block, "trunk", true, { claim = ME })
		if not ok then
			print(`xel_trunk: the game's own actions at a boot can't be switched off here: {why}`)
		end
	end
end)
net.on("xel_trunk:at", function(id, where)
	local good = type(id) == "number" and type(where) == "table" and type(where.x) == "number" and type(where.y) == "number" and type(where.z) == "number"
	at, spot = good and id or nil, good and where or nil
end)
net.emit("xel_trunk:hello")

set_interval(200, function()
	local was = open_
	open_ = false
	if at and words then
		local ok, doors = pcall(car.doors, at)
		open_ = ok and type(doors) == "table" and table.find(doors, "boot") ~= nil
	end
	if was and not open_ then
		pcall(call, CORE, "prompt", ME, false)
	end
end)

on("tick", function()
	if not open_ or not at then
		return
	end
	local ok, pressed = pcall(call, CORE, "prompt", ME, words, false, spot)
	if ok and pressed == true and now() > till then
		till = now() + 1
		net.emit("xel_trunk:open", at)
	end
end)
