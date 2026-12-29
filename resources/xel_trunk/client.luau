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

if type(car) ~= "table" or type(car.nearest) ~= "function" or type(car.doors) ~= "function" or type(call) ~= "function" then
	return -- the actions menu and /trunk remain
end

local CORE, ME = "xel_core", "xel_trunk"
local rules = nil -- the words and the distances, from the server
net.on("xel_trunk:rules", function(r)
	if type(r) ~= "table" or type(r.words) ~= "string" or type(r.reach) ~= "number" or type(r.behind) ~= "number" then
		return
	end
	rules = r
	-- The game's own actions at a boot (stow the long guns, put the bag down). Its lid still opens and shuts by its own.
	if type(interaction) == "table" and type(interaction.block) == "function" then
		local ok, why = pcall(interaction.block, "trunk", true, { claim = "xel_trunk" })
		if not ok then
			print(`xel_trunk: the game's own actions at a boot can't be switched off here: {why}`)
		end
	end
end)
net.emit("xel_trunk:hello")

local function here()
	local self = me()
	local p = self and player(self.id)
	return p and p.pos
end

-- Which way a car faces: only the server can say. Asked once for each car, and again when it stands elsewhere.
local faces = { id = nil, x = 0, y = 0, heading = nil, asked = -10 }
net.on("xel_trunk:faces", function(id, heading)
	if id == faces.id and (type(heading) == "number" or heading == false) then
		faces.heading = heading
	end
end)
local function heading_of(c): (number | false)?
	if faces.id ~= c.id or math.abs(faces.x - c.x) + math.abs(faces.y - c.y) > 0.3 then
		faces = { id = c.id, x = c.x, y = c.y, heading = nil, asked = -10 }
	end
	if faces.heading == nil and now() - faces.asked > 1 then
		faces.asked = now()
		net.emit("xel_trunk:faces", c.id)
	end
	return faces.heading
end

-- The car whose open boot they stand at, and where its button goes: in it, before them.
local function open_boot()
	if type(car.model) == "function" and car.model() ~= nil then
		return nil -- they sit in one
	end
	local pos = here()
	local c = pos and car.nearest(math.min(rules.reach + 1, 30))
	if not c or c.driven then
		return nil
	end
	local x, y = pos.x - c.x, pos.y - c.y
	local away = math.sqrt(x * x + y * y)
	if away > rules.reach or away < 0.1 then
		return nil
	end
	local ok, doors = pcall(car.doors, c.id)
	if not ok or type(doors) ~= "table" or not table.find(doors, "boot") then
		return nil
	end
	local heading = heading_of(c)
	if heading == nil then
		return nil
	end
	local dx, dy = x / away, y / away -- where the server can't say, any side is its back
	if heading then
		local h = math.rad(heading)
		dx, dy = math.sin(h), -math.cos(h) -- from its middle to its back
	end
	local along = x * dx + y * dy
	if along < rules.behind or math.abs(x * dy - y * dx) > 1.5 then
		return nil -- at its side, or its nose
	end
	local far = math.max(along - 0.6, 0)
	return c.id, { x = c.x + dx * far, y = c.y + dy * far, z = pos.z }
end

local at, spot, till = nil, nil, 0
set_interval(200, function()
	local object, where = nil, nil
	if rules and rules.button ~= false then
		object, where = open_boot()
	end
	-- The same place while they shuffle: the button would jump about.
	if object ~= at or not spot or not where or math.abs(where.x - spot.x) + math.abs(where.y - spot.y) > 0.5 then
		spot = where
	end
	if at and not object then
		pcall(call, CORE, "prompt", ME, false)
	end
	at = object
end)

on("tick", function()
	if not at then
		return
	end
	local ok, pressed = pcall(call, CORE, "prompt", ME, rules.words, false, spot)
	if ok and pressed == true and now() > till then
		till = now() + 1
		net.emit("xel_trunk:open", at)
	end
end)
