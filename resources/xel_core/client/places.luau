-- Places near the player: the prompt, the key, and the marks on the map.

Places = {}

local all = {}
local near = nil

net.on("xel:client:places", function(list)
	all = type(list) == "table" and list or {}
	Places.redraw = true
end)

local function position()
	local self = me()
	local p = self and player(self.id)
	return p and p.pos
end

local function mine(place): boolean
	local p = XEL.player
	return p ~= nil
		and (not place.job or place.job == p.job.name)
		and (not place.gang or place.gang == p.gang.name)
end

local function show_prompt(place)
	Page.show("prompt", { visible = true, key = Page.keyLabel("interact"), text = place.prompt })
end

-- The prompt follows the keyboard or the controller, whichever was used last.
Page.onInput(function()
	if near then
		show_prompt(near)
	end
end)

local function set_near(place)
	if near == place then
		return
	end
	near = place
	-- The key of places is the game's own for taking cover: they would run off to a wall.
	Body.block("place", { "INPUT_COVER" }, place ~= nil and Page.settings.keys.interact == "e")
	if place then
		show_prompt(place)
		if not Page.works then
			ui.notify(`[{Page.keyLabel("interact")}] {place.prompt}`, 2500)
		end
	else
		Page.hide("prompt", { visible = false })
	end
end

-- The game's own map and menus are over everything: its keys are its own there.
local function title_menu(): boolean
	return type(IsTitleOverlayOpen) == "function" and IsTitleOverlayOpen() == true
end

set_interval(200, function()
	local at = XEL.player and not Body.down and not Page.isOpen() and not title_menu() and position()
	if not at then
		return set_near(nil)
	end
	local best, least = nil, math.huge
	for _, place in all do
		local d = XEL.distance(place, at)
		if d <= place.radius and d < least and mine(place) then
			best, least = place, d
		end
	end
	set_near(best)
end)

on("tick", function()
	if near and Page.pressed("interact") and not title_menu() then
		net.emit("xel:place:use", near.id)
	end
end)

-- The game takes 20 marks from all resources together: the nearest ones go in.
-- style "icon": each kind of place has the game's own icon, where the platform lets
-- scripts choose one (it doesn't yet on build 192: a plain point then).
local shown, icons = "", true

local function mark(p, style: string)
	local cut = utf8.offset(p.label, 33)
	local m = { x = p.x, y = p.y, z = p.z, kind = "after", label = p.label:sub(1, cut and cut - 1 or -1) }
	if style == "race" then
		m.kind = "start"
	elseif style == "icon" and icons then
		m.kind, m.icon = "place", p.icon
	end
	return m
end

set_interval(1000, function()
	local at = XEL.player and position()
	local list = {}
	for _, place in at and all or {} do
		if mine(place) then
			table.insert(list, place)
		end
	end
	World.draw(list, at)
end)

set_interval(2000, function()
	if type(map) ~= "table" or type(map.marks) ~= "function" or not Page.settings then
		return
	end
	local blips = Page.settings.blips
	local at = XEL.player and position()
	local list = {}
	if at and blips and blips.enabled then
		for _, place in all do
			if place.blip and mine(place) then
				table.insert(list, { place = place, distance = XEL.distance(place, at) })
			end
		end
		table.sort(list, function(a, b)
			return a.distance < b.distance
		end)
	end
	local marks, ids = {}, {}
	for i = 1, math.min(#list, blips and blips.max or 0, 20) do
		local p = list[i].place
		marks[i] = mark(p, blips.style)
		ids[i] = p.id .. p.label
	end
	table.sort(ids)
	local key = table.concat(ids, "|")
	if key ~= shown or Places.redraw then
		shown, Places.redraw = key, false
		if not pcall(map.marks, marks) and icons then
			icons, Places.redraw = false, true
		end
	end
end)

XEL.on("playerUnloaded", function()
	set_near(nil)
end)

-- Safe zones: told when they come in and go out. Nobody is hurt there; the server
-- cancels the hits, so this only says so.
local zones, zone_say, inside = {}, {}, nil
net.on("xel:client:zones", function(list, say)
	zones = type(list) == "table" and list or {}
	zone_say = type(say) == "table" and say or {}
	inside = nil -- shown again from the new list
end)

-- Weapons work as anywhere (games, volleyball): the server cancels the hits instead.
local function in_zone(on_: boolean)
	Page.show("zone", { visible = on_, text = zone_say.badge })
end

set_interval(500, function()
	local at = Body.placed and position()
	if not at then
		if inside then
			in_zone(false)
		end
		inside = nil
		return
	end
	local now_in = false
	for _, z in zones do
		local dx, dy = at.x - z.x, at.y - z.y
		if dx * dx + dy * dy <= z.radius * z.radius then
			now_in = true
			break
		end
	end
	-- Coming in, also by spawning there; going out only once they were in.
	if now_in ~= inside and (now_in or inside ~= nil) then
		local text = now_in and zone_say.enter or zone_say.leave
		if text then
			Page.notify({ text = text, type = now_in and "success" or "info" })
		end
	end
	if now_in ~= inside then
		in_zone(now_in)
	end
	inside = now_in
end)
