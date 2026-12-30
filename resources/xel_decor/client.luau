-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Map icons made from the owner's own pictures. The game lets only the resource a picture belongs to draw it, so the core
-- says each second which places want one of ours, and we put those on the map.

local COLOURS = { white = true, grey = true, blue = true, green = true, pink = true, purple = true, red = true, teal = true, yellow = true }
local handles = {} -- name -> what map.marks takes for it
local refused = {} -- name -> when it may be tried again: the core shows the game's icon meanwhile
local shown = ""

-- Made when a place wants it: the game has room for few, for all resources together.
local function handle(name: string): string?
	if handles[name] then
		return handles[name]
	end
	local ok, made, why = pcall(map.icon, name, Config.icons[name].file)
	if ok and type(made) == "string" then
		handles[name] = made
		return made
	end
	if not refused[name] then
		print(`icon {name}: {tostring(if ok then why else made)}`)
	end
	refused[name] = now() + 60
	return nil
end

local function show()
	if not XEL.isLoaded() then
		return
	end
	local names = {}
	for name, def in Config.icons or {} do
		if type(def) == "table" and type(def.file) == "string" and now() >= (refused[name] or 0) then
			table.insert(names, name)
		end
	end
	table.sort(names)
	local list, marks, look = call("xel_core", "iconMarks", resource, names), {}, {}
	for _, m in type(list) == "table" and list or {} do
		local icon = Config.icons[m.icon] and handle(m.icon)
		if icon then
			local colour = COLOURS[m.colour] and m.colour or COLOURS[Config.icons[m.icon].colour] and Config.icons[m.icon].colour or "yellow"
			table.insert(marks, { x = m.x, y = m.y, z = m.z, kind = "place", label = m.label, icon = icon, icon_colour = colour, listed = m.listed })
			table.insert(look, `{m.x} {m.y} {m.z} {m.label} {icon} {colour} {m.listed}`)
		end
	end
	local key = table.concat(look, "|")
	if key == shown then
		return
	end
	local ok, done = pcall(map.marks, marks)
	if not ok then
		print("the map's marks were refused: " .. tostring(done))
	end
	if not ok or done == true then
		shown = key -- a refused list isn't sent again until it changes
	end
end

-- A platform build without map.icon: the core keeps the game's icons.
if type(map) == "table" and type(map.icon) == "function" and type(map.marks) == "function" and type(call) == "function" then
	set_interval(1000, show)
end
