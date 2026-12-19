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
		local d = not place.mapOnly and XEL.distance(place, at)
		if d and d <= place.radius and d < least and mine(place) then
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

-- The game takes 100 marks from all resources together (20 before FasterMP build 195): those
-- only for the map (the staff's blips) all go in, then the nearest places.
-- style "icon": each kind of place has the game's own icon, where the platform lets
-- scripts choose one (it doesn't yet on build 192: a plain point then).
local shown, icons, most = "", true, 100

-- The colours of the game's own marks. FasterMP has one list for what stands on a pin and one for the
-- small pictures without: those are all black until they get a colour. An older FasterMP reads neither.
local ON_PIN = { white = true, black = true, blue = true, green = true, pink = true, purple = true, red = true, teal = true, yellow = true }
local BARE = { white = true, grey = true, blue = true, green = true, pink = true, purple = true, red = true, teal = true, yellow = true }
-- What has no pin, by the beginning of its name (docs/xel_core/blips.md shows them all; tools/blips.mjs checks this).
local NO_PIN = {
	"ambient_", "emoji_", "app_", "overlay_", "heat_", "compass_", "vehicle_", "bag", "cash", "npc", "wanted_", "objective", "weapon_",
	"car", "taxi", "van", "boat", "bicycle", "motorcycle", "heli", "plane", "parking", "waypoint", "lock", "clock", "complete", "north",
	"law", "sonar", "warning_", "robbery_", "tip_", "collectible_",
}
local PIN_AFTER_ALL = { vehicle_stolen = true, collectible_card = true, weapon_warning_grenade = true }
local function bare(icon: string): boolean
	local name = icon:match("^blip_(.+)$")
	for _, start in name and not PIN_AFTER_ALL[name] and NO_PIN or {} do
		if name:sub(1, #start) == start then
			return true
		end
	end
	return false
end

local function mark(p, style: string)
	local cut = utf8.offset(p.label, 33)
	local m = { x = p.x, y = p.y, z = p.z, kind = "after", label = p.label:sub(1, cut and cut - 1 or -1) }
	if p.mapOnly then
		style = "icon" -- chosen for its icon, and no race flag with a ring on the ground
	end
	if style == "race" then
		m.kind = "start"
	elseif style == "icon" and icons then
		m.kind, m.icon = "place", p.icon
		-- The server knows it of the icons with a picture in the docs; the name tells the others.
		local no_pin = if p.pin ~= nil then not p.pin else (p.icon ~= nil and bare(p.icon))
		if p.icon and no_pin then
			m.icon_colour = if BARE[p.colour] then p.colour else "white"
		elseif p.icon and ON_PIN[p.colour] then
			m.colour = p.colour
		end
	end
	return m
end

set_interval(1000, function()
	local at = XEL.player and position()
	local list = {}
	for _, place in at and all or {} do
		if mine(place) and not place.mapOnly then
			table.insert(list, place)
		end
	end
	World.draw(list, at)
end)

set_interval(2000, function()
	if type(map) ~= "table" or type(map.marks) ~= "function" or not Page.settings then
		return
	end
	local blips = Page.settings.blips or {}
	local at = XEL.player and position()
	local always, nearby = {}, {}
	if at then
		for _, place in all do
			if place.blip and mine(place) then
				local far = { place = place, distance = XEL.distance(place, at) }
				if place.mapOnly then
					table.insert(always, far)
				elseif blips.enabled then
					table.insert(nearby, far)
				end
			end
		end
	end
	local function closer(a, b)
		return a.distance < b.distance
	end
	table.sort(always, closer)
	table.sort(nearby, closer)
	table.move(nearby, 1, math.min(#nearby, tonumber(blips.max) or 0), #always + 1, always)
	local marks, ids = {}, {}
	for i = 1, math.min(#always, most) do
		local p = always[i].place
		marks[i] = mark(p, blips.style)
		ids[i] = p.id .. p.label
	end
	table.sort(ids)
	local key = table.concat(ids, "|")
	if key ~= shown or Places.redraw then
		shown, Places.redraw = key, false
		if not pcall(map.marks, marks) then
			-- An older game: at most 20, or no icons at all.
			if #marks > 20 and most > 20 then
				most, Places.redraw = 20, true
			elseif icons then
				icons, Places.redraw = false, true
			end
		end
	end
end)

XEL.on("playerUnloaded", function()
	set_near(nil)
end)
