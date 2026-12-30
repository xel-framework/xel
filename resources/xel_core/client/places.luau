-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Places near the player: the prompt, the key, and the marks on the map.

Places = {}

local all = {}
local near = nil

-- A spot of another resource's own, such as the next door of a round: it asks for our prompt while the player
-- stands there, says it again at least once a second, and hears whether the key was pressed meanwhile.
local guest = nil -- {name, till, pressed, place}
local spots = {} -- see Places.spot
if type(provide) == "function" then
	-- `person`: it is about somebody, and an action on players does it too. The button on them goes first, as its list has it.
	provide("prompt", function(name, text, person, at)
		if type(name) ~= "string" or name == "" or #name > 64 then
			return false
		end
		local here = guest and now() < guest.till and guest or nil
		if here and here.name ~= name then
			return false -- another one has it
		elseif type(text) ~= "string" or text == "" or (person == true and spots.person ~= nil) then
			guest = nil
			return false
		end
		if not here or here.place.prompt ~= text:sub(1, 200) then
			here = { name = name, till = 0, pressed = here ~= nil and here.pressed, place = { prompt = text:sub(1, 200), guest = true } }
		end
		-- Where it is about, for the game's own button to stand there: {x, y, z}; `exact = true`: at that height too.
		local set = type(at) == "table" and type(at.x) == "number" and type(at.y) == "number" and type(at.z) == "number"
		here.place.x, here.place.y, here.place.z = set and at.x or nil, set and at.y or nil, set and at.z or nil
		here.place.exact = set and at.exact == true or nil
		local pressed = here.pressed
		here.till, here.pressed = now() + 1, false
		guest = here
		return pressed
	end)
end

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

-- The game's own button where it can, on whoever or whatever it is about; else the page's.
local by_game = false
local function show_prompt(place)
	local about, page = not place.run and World.theirs(place.id) or place.ped and place.pedAt or place, not by_game
	by_game = GameMenu.prompt(place.prompt, if type(about.x) == "number" then about else nil)
	if by_game then
		if page then
			Page.hide("prompt", { visible = false })
		end
		return
	end
	Page.show("prompt", { visible = true, key = Page.keyLabel("interact"), text = place.prompt })
end

-- The prompt follows the keyboard or the controller, whichever was used last.
Page.onInput(function()
	if near then
		show_prompt(near)
	end
end)

-- What isn't a place but gets the same prompt and key while the player stands there, such as things on the ground:
-- one of each kind, {id, x, y, z, radius, prompt}, nil for none. `run`: what the key does, with the id.
function Places.spot(kind: string, spot, run: (any) -> ())
	local old = spots[kind]
	-- The same one stays the same: its prompt isn't drawn again.
	if not spot or not old or old.id ~= spot.id or old.prompt ~= spot.prompt then
		spots[kind] = spot and { id = spot.id, x = spot.x, y = spot.y, z = spot.z, radius = spot.radius, prompt = spot.prompt, run = run }
	elseif old then
		old.x, old.y, old.z = spot.x, spot.y, spot.z -- a person walks
	end
end

local function set_near(place)
	if near == place then
		if place and by_game then
			show_prompt(place) -- they walk: it stays within the game's reach
		end
		return
	end
	near = place
	GameMenu.unprompt()
	-- The key of places is the game's own for taking cover: they would run off to a wall.
	Body.block("place", { "INPUT_COVER" }, place ~= nil and Page.settings.keys.interact == "e")
	if place then
		show_prompt(place)
		if not Page.works and not by_game then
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
	local at = XEL.player and not Body.down and not Page.isOpen() and not Page.clear() and not title_menu() and position()
	if not at then
		return set_near(nil)
	end
	if guest and now() < guest.till then
		return set_near(guest.place) -- what they are busy with comes before what is there for everyone
	end
	local best, least = nil, math.huge
	for _, place in all do
		local d = not place.mapOnly and place.prompt ~= false and XEL.distance(place, at)
		if d and d <= place.radius and d < least and mine(place) then
			best, least = place, d
		end
	end
	for _, spot in spots do
		local d = XEL.distance(spot, at)
		if d <= spot.radius and d < least then
			best, least = spot, d
		end
	end
	set_near(best)
end)

on("tick", function()
	local hit = near and (GameMenu.promptPressed() or Page.pressed("interact"))
	if hit and not title_menu() and not Page.clear() then
		if near.run then
			near.run(near.id)
		elseif not near.guest then
			net.emit("xel:place:use", near.id)
		elseif guest then
			guest.pressed = true
		end
	end
end)

-- The platform takes 100 marks from each resource, or what server.toml says (500 from all together; 20 on older builds): those only for
-- the map (the staff's blips) all go in, then the nearest places, `blips.max` of them, so that the
-- other resources keep room for theirs.
-- style "icon": each kind of place has the game's own icon, where the platform lets
-- scripts choose one (it doesn't yet on build 192: a plain point then).
local SURE = 100 -- the marks one resource may have, unless server.toml says more (map_marks_per_resource)
local shown, icons, most = "", true, math.huge
-- What is over that, ours and what other resources bring (moreBlips), goes to the platform's other list (map.blips), which has 400
-- at once and no rows beside the map. It is one resource's at a time: ours.
local ROOM = 400
local refused = false

-- The colours of the game's own marks. The platform has one list for what stands on a pin and one for the
-- small pictures without: those are all black until they get a colour. An older platform build reads neither.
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
-- For the marks other resources give the map: one on a pin takes `colour`, one without `icon_colour`, never both.
if type(provide) == "function" then
	provide("blipHasPin", function(icon)
		return type(icon) == "string" and not bare(icon)
	end)
end

-- That list takes the game's own hashes: its icon by name, and as `tint` the style that gives a mark its colour. A platform
-- without `tint` has no colours there, and an empty world takes that list off with the game's icons: the first list alone, then.
local STYLE = "b10e6543"
local PIN_STYLES = {
	black = "bb360971", blue = "c277c3a0", green = "7cb769ab", pink = "589cbab2", purple = "1eb0123a", red = "93efb87c",
	teal = "c0c51d12", yellow = "2302eb23",
}
local BARE_STYLES = {
	white = "2f8dc236", blue = "76743d16", green = "8ed59b22", grey = "07d256f7", pink = "20d2d6ca", purple = "55ac73f2",
	red = "50f499ff", teal = "8884f563", yellow = "4ccdb7e8",
}
local function hash_of(icon: string): string
	if icon:match("^0[xX]%x+$") then
		return icon:sub(3):lower()
	end
	local h = 0
	for i = 1, #icon do
		h = bit32.band(h + icon:lower():byte(i), 0xffffffff)
		h = bit32.band(h + bit32.lshift(h, 10), 0xffffffff)
		h = bit32.bxor(h, bit32.rshift(h, 6))
	end
	h = bit32.band(h + bit32.lshift(h, 3), 0xffffffff)
	h = bit32.bxor(h, bit32.rshift(h, 11))
	return string.format("%08x", bit32.band(h + bit32.lshift(h, 15), 0xffffffff))
end
local function as_blip(m)
	return {
		x = m.x, y = m.y, z = m.z, label = m.label, sprite = hash_of(m.icon), style = STYLE,
		tint = PIN_STYLES[m.colour] or BARE_STYLES[m.icon_colour],
	}
end

-- What the first list has, as places in `marks`, and what the second one has. Each mark says how far it is, `far`.
local function shared(marks): ({ number }, { any })
	local order, first, second = {}, {}, {}
	for i, m in marks do
		order[i] = { i = i, m = m, far = m.far, rank = if m.listed or not m.icon then 1 else 2 }
	end
	table.sort(order, function(a, b)
		return if a.rank ~= b.rank then a.rank < b.rank elseif a.far ~= b.far then a.far < b.far else a.i < b.i
	end)
	for n, o in order do
		if n <= SURE then
			table.insert(first, o.i)
		elseif o.m.icon then
			table.insert(second, as_blip(o.m))
		end
	end
	return first, second
end

-- Other resources' share of the second list, as the platform has one for everybody: owner -> {blips, till}.
local brought = {}
local own_rest = {}
local areas = {} -- owner -> {blips, till}: discs drawn on the map, on a platform that has them
local second_shown = ""
local function draw_second(): boolean
	local list = {}
	for owner, a in table.clone(areas) do
		if now() >= a.till then
			areas[owner] = nil
		else
			table.move(a.blips, 1, #a.blips, #list + 1, list)
		end
	end
	table.move(own_rest, 1, #own_rest, #list + 1, list)
	for owner, b in table.clone(brought) do
		if now() >= b.till then
			brought[owner] = nil
		else
			table.move(b.blips, 1, math.min(#b.blips, 2000 - #list), #list + 1, list)
		end
	end
	local lines = {}
	for i, b in list do
		lines[i] = `{b.x} {b.y} {b.sprite} {b.style} {b.tint} {b.radius} {b.label}`
	end
	table.sort(lines)
	local key = table.concat(lines, "|")
	if key == second_shown then
		return true
	end
	second_shown = key
	local called, done = pcall(map.blips, if #list > 0 then list else nil)
	return called and done ~= false
end
local tints: boolean? = nil -- it refuses a tint that is no hash, where it has them
local function has_second(): boolean
	if refused or type(map) ~= "table" or type(map.blips) ~= "function" then
		return false
	elseif tints == nil then
		tints = not pcall(map.blips, { { x = 0, y = 0, z = 0, label = "", tint = "none" } })
		if not tints then
			pcall(map.blips, nil)
		end
	end
	return tints == true
end
local discs: boolean? = nil -- it refuses an area of no width, where it has them
local function has_areas(): boolean
	if type(map) ~= "table" or type(map.blips) ~= "function" then
		return false
	elseif discs == nil then
		discs = not pcall(map.blips, { { x = 0, y = 0, z = 0, label = "", radius = 0 } })
		if not discs then
			second_shown = "?" -- it took the try for a list: what was there goes back
			draw_second()
		end
	end
	return discs == true
end
-- The game's own discs: the one of its police, which turns from red to blue by itself, and a dark red one that stays.
local FLASHING, STILL = "1c86eeff", "6d6be4b8"
if type(provide) == "function" then
	-- list: {x, y, z, radius, label?, flashing?}, 50 at most; it holds for 70 seconds, or until the next one of that owner. True:
	-- they are on the map. Nil: this platform draws no areas, show the place another way.
	provide("areas", function(owner, list)
		if type(owner) ~= "string" or type(list) ~= "table" or not has_areas() then
			return nil
		end
		local out = {}
		for i, a in ipairs(list) do
			local radius = type(a) == "table" and tonumber(a.radius)
			if not radius or type(a.x) ~= "number" or type(a.y) ~= "number" or i > 50 then
				return nil
			end
			out[i] = {
				x = a.x, y = a.y, z = tonumber(a.z) or 0, radius = math.clamp(radius, 1, 5000), label = if type(a.label) == "string" then a.label else "",
				style = if a.flashing == true then FLASHING else STILL,
			}
		end
		areas[owner] = if #out > 0 then { blips = out, till = now() + 70 } else nil
		return draw_second() or nil
	end)
	-- marks: as for map.marks, with `far`, metres from the player; or each as one text, "x|y|z|far|icon|colour|label", as a call
	-- passes 4096 values at most. Which of them the caller has to draw itself, or nil: all.
	provide("moreBlips", function(owner, marks)
		if type(owner) ~= "string" or type(marks) ~= "table" or not has_second() or not Page.settings then
			return nil
		end
		local list = {}
		for i, m in ipairs(marks) do
			if type(m) == "string" then
				local x, y, z, far, icon, colour, label = m:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|(.*)$")
				m = { x = tonumber(x), y = tonumber(y), z = tonumber(z), far = tonumber(far), label = label, icon = if icon ~= "" then icon else nil, colour = if colour ~= "" then colour else nil }
			end
			if type(m) ~= "table" or type(m.x) ~= "number" or type(m.y) ~= "number" or type(m.far) ~= "number" or type(m.label) ~= "string"
				or m.icon ~= nil and type(m.icon) ~= "string" or i > 2000 then
				return nil
			end
			list[i] = { x = m.x, y = m.y, z = tonumber(m.z) or 0, label = m.label, icon = m.icon, colour = m.colour, icon_colour = m.icon_colour, listed = m.listed, far = m.far }
		end
		local first, second = shared(list)
		brought[owner] = if #second > 0 then { blips = second, till = now() + 70 } else nil
		if not draw_second() then
			refused, brought = true, {}
			return nil
		end
		return first
	end)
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

-- Which blips a player wants on their map: the Map tab of /ui. {kinds = {[key] = "off" | "on" | "always"}, nearest = false}:
-- what isn't there is as the server has it. A kind of ours is what its blips are called.
local groups = {} -- the kinds other resources draw by themselves: owner -> {title, kinds, till}
local trial = nil -- while they are choosing, before it is saved
local function choices()
	local saved = type(Page.settings) == "table" and type(Page.settings.ui) == "table" and Page.settings.ui.map
	local c = trial or type(saved) == "table" and saved or {}
	return { kinds = type(c.kinds) == "table" and c.kinds or {}, nearest = c.nearest ~= false }
end

-- Ours by what they are called, in whole letters: the server keeps no broken ones.
local function key_of(place): string
	local cut = utf8.offset(place.label, 33)
	return "place." .. place.label:sub(1, cut and cut - 1 or -1)
end

local function has_blip(place): boolean
	-- Its icon may be for everyone while its use stays for its job (a company's showroom).
	return place.blip and (place.seen == "everyone" or mine(place))
		and (place.mapOnly or (Page.settings.blips or {}).enabled)
end

-- What the Map tab shows: those of other resources first, then the places of this server.
function Places.kinds()
	local out, owners = {}, {}
	for owner, g in groups do
		if now() < g.till then
			table.insert(owners, owner)
		end
	end
	table.sort(owners)
	for _, owner in owners do
		table.insert(out, { title = groups[owner].title, kinds = groups[owner].kinds })
	end
	local own, by = {}, {}
	for _, place in Page.settings and all or {} do
		if has_blip(place) then
			local kind = by[place.label]
			if kind then
				kind.count += 1
			elseif #own < 100 then
				kind = { key = key_of(place), label = place.label, icon = place.icon, colour = place.colour, count = 1, now = "on" }
				by[place.label] = kind
				table.insert(own, kind)
			end
		end
	end
	table.sort(own, function(a, b)
		return a.label:lower() < b.label:lower()
	end)
	if #own > 0 then
		table.insert(out, { own = true, kinds = own })
	end
	return out
end

-- A resource with blips of its own puts their kinds in the Map tab: {{id, label, icon?, colour?, count?, now}}, where
-- `now` is how it has them without a choice: "off", "on" or "always". Said again every few seconds, and gone after 10.
-- It hears what the player chose: {kinds = {[id] = "off" | "on" | "always"}, nearest = boolean, places}, now and from its own
-- "blipsChosen" when that changes. `places`: ours that are on the map now, {{x, y, icon}}, so that nothing is there twice.
local STATES = { off = true, on = true, always = true }
local drawn = {}
local function chosen(owner: string)
	local c, out = choices(), {}
	for _, kind in groups[owner].kinds do
		out[kind.id] = c.kinds[kind.key]
	end
	return { kinds = out, nearest = c.nearest, places = drawn }
end
if type(provide) == "function" then
	provide("blipKinds", function(owner, title, kinds)
		if type(owner) ~= "string" or not owner:match("^[%w_%-]+$") or #owner > 40 or type(kinds) ~= "table" then
			return nil
		end
		local list = {}
		for i, k in ipairs(kinds) do
			if i <= 60 and type(k) == "table" and type(k.id) == "string" and k.id:match("^[%w_%-]+$") and #k.id <= 30 and type(k.label) == "string" then
				table.insert(list, {
					id = k.id, key = owner .. "." .. k.id, label = k.label:sub(1, 60), count = tonumber(k.count),
					icon = type(k.icon) == "string" and k.icon or nil, colour = type(k.colour) == "string" and k.colour or nil,
					now = STATES[k.now] and k.now or "on", three = true,
				})
			end
		end
		groups[owner] = { title = type(title) == "string" and title:sub(1, 60) or owner, kinds = list, till = now() + 10 }
		return chosen(owner)
	end)
end

-- Map icons made from pictures of somebody's own (map.icon): only the resource a picture belongs to can draw it. Such a
-- resource (xel_decor) says each second which ones it can draw, {name, ...}, and gets the marks to draw with them:
-- {x, y, z, label, icon = name, colour?, listed?}. Without it, ours have the game's icon of their type.
local pictures = {} -- name -> {owner, till}
local lent = {} -- owner -> its marks
if type(provide) == "function" then
	provide("iconMarks", function(owner, names)
		if type(owner) ~= "string" or type(names) ~= "table" then
			return nil
		end
		for name, picture in table.clone(pictures) do
			if picture.owner == owner or now() >= picture.till then
				pictures[name] = nil -- one it can't draw after all goes back to the game's icon
			end
		end
		for _, name in names do
			if type(name) == "string" and not pictures[name] then
				pictures[name] = { owner = owner, till = now() + 5 }
			end
		end
		return lent[owner] or {}
	end)
end

-- Who draws the picture of a place: nil for the game's own icons, or when nobody has it.
local function painter(place, style: string): string?
	local picture = (style == "icon" or place.mapOnly) and place.own and pictures[place.own]
	return picture and now() < picture.till and picture.owner or nil
end

local draw_blips
-- Shown at once while they choose; nil: what is saved counts again.
function Places.try(wanted: any)
	trial = type(wanted) == "table" and wanted or nil
	draw_blips()
	for owner, g in type(call) == "function" and groups or {} do
		if now() < g.till then
			call(owner, "blipsChosen", chosen(owner))
		end
	end
end

function draw_blips()
	if type(map) ~= "table" or type(map.marks) ~= "function" or not Page.settings then
		return
	end
	local blips = Page.settings.blips or {}
	local at = XEL.player and position()
	local wanted = choices().kinds
	local always, nearby = {}, {}
	if at then
		for _, place in all do
			if has_blip(place) and wanted[key_of(place)] ~= "off" then
				local far = { place = place, distance = XEL.distance(place, at) }
				table.insert(if place.mapOnly then always else nearby, far)
			end
		end
	end
	local function closer(a, b)
		return a.distance < b.distance
	end
	table.sort(always, closer)
	table.sort(nearby, closer)
	table.move(nearby, 1, math.min(#nearby, tonumber(blips.max) or 0), #always + 1, always)
	local more = has_second()
	local marks, ids, order, by = {}, {}, {}, {}
	drawn = {}
	for i = 1, math.min(#always, if more then ROOM else most) do
		local p = always[i].place
		marks[i] = mark(p, blips.style)
		drawn[i] = { x = p.x, y = p.y, icon = p.icon }
		by[i] = painter(p, blips.style)
		ids[i] = p.id .. p.label .. (by[i] or "")
		order[i] = i
	end
	-- 12 of them, staff blips or places, have a row in the list beside the game's map (the platform after
	-- build 194; earlier ones ignore it): the nearest of each kind, then the nearest of the rest.
	if blips.listed ~= false then
		table.sort(order, function(a, b)
			return always[a].distance < always[b].distance
		end)
		local kinds, rows, rest = {}, {}, {}
		for _, i in order do
			local kind = key_of(always[i].place)
			table.insert(if kinds[kind] then rest else rows, i)
			kinds[kind] = true
		end
		table.move(rest, 1, #rest, #rows + 1, rows)
		for n = 1, math.min(#rows, 12) do
			marks[rows[n]].listed = true
			ids[rows[n]] ..= "|listed" -- so that other rows on the way are sent, with the same marks
		end
	end
	-- Those with a picture of somebody's own go to who has it, the rest are ours.
	local ours = {}
	lent = {}
	for i, m in marks do
		local owner, p = by[i], always[i].place
		if owner then
			lent[owner] = lent[owner] or {}
			table.insert(lent[owner], { x = m.x, y = m.y, z = m.z, label = m.label, icon = p.own, colour = p.ownColour, listed = m.listed })
		else
			m.at = i
			table.insert(ours, m)
		end
	end
	marks = ours
	-- Those with a row in the list, and those without an icon, only the first list can have.
	own_rest = {}
	if more and #marks > SURE then
		for _, m in marks do
			m.far = always[m.at].distance
		end
		local first, second = shared(marks)
		local kept = {}
		for i, n in first do
			kept[i] = marks[n]
		end
		marks, own_rest = kept, second
	end
	for _, m in marks do
		m.at, m.far = nil, nil
	end
	if more and not draw_second() then
		refused, own_rest, brought, Places.redraw = true, {}, {}, true -- the first list alone, then
		return draw_blips()
	end
	table.sort(ids)
	local key = table.concat(ids, "|")
	if key ~= shown or Places.redraw then
		shown, Places.redraw = key, false
		local ok = pcall(map.marks, marks)
		if not ok and most > SURE and #marks > SURE then
			most, Places.redraw = SURE, true
			return draw_blips()
		end
		-- An older game raises for more than 20: the first 20 then (the staff's blips, then the nearest places).
		if not ok and #marks > 20 then
			ok = pcall(map.marks, table.move(marks, 1, 20, 1, {}))
		end
		if not ok and icons then
			icons, Places.redraw = false, true -- or no icons at all
		end
	end
end
set_interval(2000, draw_blips)

-- `blips.game = false`: the game's own icons (its shops, its people to meet) off the map, where the platform can. All of
-- them or none; ours stay. Asked again now and then: the platform keeps who asked last, and another resource may have let go.
local hidden = false
set_interval(2000, function()
	if type(map) ~= "table" or type(map.hide_game_icons) ~= "function" or not Page.settings then
		return
	end
	local hide = (Page.settings.blips or {}).game == false
	if hide or hidden then
		hidden = hide
		pcall(map.hide_game_icons, hide)
	end
end)

XEL.on("playerUnloaded", function()
	set_near(nil)
end)
