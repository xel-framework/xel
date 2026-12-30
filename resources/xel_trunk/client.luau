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
local words, at, spot = nil, nil, nil -- what the button says; the car at whose boot they stand, and where its button goes
local open_, till = false, 0
-- The doors that are the lid of it. In front, the platform may call it the hood: not seen yet for every vehicle.
local REAR, NOSE = { "boot" }, { "boot", "hood" }
local lids = REAR

-- The game's button that shuts the boot has the same key, and the game shows nothing else while it is up. So it is theirs
-- while they look at the lid, and ours while they look lower, into the boot.
local SHUT = "3491773f" -- that action of the game
local EDGE = 0.7 -- metres above the place of our button: where the lid begins
local LOOSE = 1.5 -- degrees: at the edge the two don't change places over and over
local lower, shut = true, false

local function look_in(): boolean
	if not spot or type(camera) ~= "table" or type(camera.get) ~= "function" then
		return true
	end
	local ok, c = pcall(camera.get)
	if not ok or type(c) ~= "table" or type(c.pitch) ~= "number" then
		return true
	end
	local flat = math.sqrt((spot.x - c.x) ^ 2 + (spot.y - c.y) ^ 2)
	local edge = math.deg(math.atan2(spot.z + EDGE - c.z, flat))
	lower = c.pitch < edge + (if lower then LOOSE else -LOOSE)
	return lower
end

local function keep_shut(off: boolean)
	if shut ~= off and type(interaction) == "table" and type(interaction.block) == "function" then
		shut = off
		pcall(interaction.block, SHUT, off, { claim = ME })
	end
end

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
net.on("xel_trunk:at", function(id, where, front)
	local good = type(id) == "number" and type(where) == "table" and type(where.x) == "number" and type(where.y) == "number" and type(where.z) == "number"
	at, spot = good and id or nil, good and { x = where.x, y = where.y, z = where.z + 0.2, exact = true } or nil
	lids = if front == true then NOSE else REAR
end)
net.emit("xel_trunk:hello")

set_interval(200, function()
	local was = open_
	open_ = false
	if at and words then
		local ok, doors = pcall(car.doors, at)
		for _, lid in lids do
			open_ = open_ or (ok and type(doors) == "table" and table.find(doors, lid) ~= nil)
		end
	end
	if was and not open_ then
		pcall(call, CORE, "prompt", ME, false)
		keep_shut(false)
	end
end)

on("tick", function()
	if not open_ or not at then
		return
	end
	local ours = look_in()
	keep_shut(ours)
	if not ours then
		pcall(call, CORE, "prompt", ME, false)
		return
	end
	local ok, pressed = pcall(call, CORE, "prompt", ME, words, false, spot)
	if ok and pressed == true and now() > till then
		till = now() + 1
		net.emit("xel_trunk:open", at)
	end
end)
