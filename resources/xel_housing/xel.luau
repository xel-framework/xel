-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- XEL SDK. Copy this file into your resource as `xel.luau` and list it FIRST in
-- `server_scripts` and in `client_scripts`. It gives you one global: `XEL`.
-- Don't edit it: `node tools/sdk.mjs` brings every copy up to date.
--
-- A call to the core waits for its answer, so `if player:removeMoney("cash", 50) then`
-- does what it says. Waiting works inside anything XEL calls for you (XEL.on, commands,
-- callbacks, places, usable items) and inside XEL.thread(function() ... end).
--
-- XEL framework, LGPL-3.0-or-later. Documentation: docs/ in the repository.

local VERSION = "1.2.1"
local RELEASE: string? = "1.2.1" -- in a copy: the version of its resource, from resource.toml (`node tools/sdk.mjs`)
local CORE = "xel_core"

XEL = {
	version = VERSION,
	resource = resource,
	-- Jobs, gangs, items, groups and settings, filled in by the core.
	shared = { jobs = {}, gangs = {}, items = {}, groups = {}, config = {} },
	isReady = false,
}

---------------------------------------------------------------------------
-- Waiting
---------------------------------------------------------------------------

-- An error goes to the log, and to `xel_bug` where it runs: the log of a player's game is on
-- their PC, where nobody who could mend it would read it.
-- The same error once a minute, and thirty different ones: an error on every frame stays small.
local told, distinct = {}, 0
local function tell(reason: any)
	local text = tostring(reason):sub(1, 600)
	local before = told[text]
	if resource == "xel_bug" or (before and now() - before < 60) or (not before and distinct >= 30) then
		return
	end
	if not before then
		distinct += 1
	end
	told[text] = now()
	if CLIENT then
		pcall(net.emit, "xel:bug:error", resource, text, VERSION)
	else
		pcall(emit, "xel:bug:error", resource, text, VERSION)
	end
end

local function report(reason: any)
	print("error: " .. tostring(reason))
	tell(reason)
end

-- What the platform calls by itself (events, timers) is watched too. The error goes on as before.
local function watched(fn)
	if type(fn) ~= "function" then
		return fn -- the platform says what is wrong with it
	end
	return function(...)
		local result = table.pack(pcall(fn, ...))
		if not result[1] then
			tell(result[2])
			error(result[2], 0)
		end
		return table.unpack(result, 2, result.n)
	end
end
do
	local on_, hear, later, every = on, net.on, set_timeout, set_interval
	function on(name, fn)
		return on_(name, watched(fn))
	end
	net.on = function(name, fn)
		return hear(name, watched(fn))
	end
	function set_timeout(ms, fn)
		return later(ms, watched(fn))
	end
	function set_interval(ms, fn)
		return every(ms, watched(fn))
	end
end

-- Runs `fn` so that it may wait. An error inside is printed, not lost.
function XEL.thread(fn, ...)
	local co = coroutine.create(fn)
	local ok, reason = coroutine.resume(co, ...)
	if not ok then
		report(reason)
	end
	return co
end

-- `start(resolve)` begins something; the thread sleeps until `resolve(...)`.
local function await(start)
	if not coroutine.isyieldable() then
		error("this waits for an answer: call it inside XEL.thread(function() ... end), or pass a callback last", 3)
	end
	local co = coroutine.running()
	local settled, sleeping, early = false, false, nil
	start(function(...)
		if settled then
			return
		end
		settled = true
		if not sleeping then
			early = table.pack(...)
			return
		end
		local ok, reason = coroutine.resume(co, ...)
		if not ok then
			report(reason)
		end
	end)
	if early then
		return table.unpack(early, 1, early.n)
	end
	sleeping = true
	return coroutine.yield()
end
XEL.await = await

function XEL.wait(ms: number)
	await(function(resolve)
		set_timeout(ms, resolve)
	end)
end

-- Ids no other run of this resource has used: an answer meant for the copy
-- before a restart is never taken for one of ours.
local boot = string.format("%x%x", os.time() % 0xFFFFFF, math.random(0, 0xFFFFFF))
local sequence = 0
local function next_id(): string
	sequence += 1
	return boot .. "-" .. sequence
end

-- The last argument as a callback, if it is one, and the others.
local function split(...)
	local n = select("#", ...)
	if n > 0 then
		local last = select(n, ...)
		if type(last) == "function" then
			local rest = table.pack(...)
			rest[n] = nil
			rest.n = n - 1
			return last, rest
		end
	end
	return nil, table.pack(...)
end

---------------------------------------------------------------------------
-- Local events: XEL.on("playerLoaded", function(player) ... end)
---------------------------------------------------------------------------

local listeners = {}

function XEL.on(name: string, fn)
	local list = listeners[name]
	if not list then
		list = {}
		listeners[name] = list
	end
	table.insert(list, fn)
	return function()
		local at = table.find(list, fn)
		if at then
			table.remove(list, at)
		end
	end
end

local function fire(name: string, ...)
	local list = listeners[name]
	if not list then
		return
	end
	for _, fn in table.clone(list) do
		XEL.thread(fn, ...)
	end
end

---------------------------------------------------------------------------
-- Small helpers, both sides
---------------------------------------------------------------------------

-- 1234567 -> "1,234,567"
function XEL.comma(n: number): string
	local s = string.format("%d", math.abs(n))
	s = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return (n < 0 and "-" or "") .. s
end

function XEL.money(n: number): string
	local sign = XEL.shared.config.currency or "$"
	return (n < 0 and "-" or "") .. sign .. XEL.comma(math.abs(n))
end

function XEL.distance(a, b): number
	if not a or not b then
		return math.huge
	end
	local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- The nearest of a list of points (places, spots, anything with x, y and z), and how far it is; nil for none.
-- `reach`: that many metres at most. `fits(item, distance)`: only those it answers true for.
function XEL.nearest(list, at, reach: number?, fits): (any, number?)
	local best, least = nil, nil
	for _, item in list or {} do
		local d = XEL.distance(item, at)
		if d < (least or math.huge) and d <= (reach or math.huge) and (not fits or fits(item, d)) then
			best, least = item, d
		end
	end
	return best, least
end

-- Which way `to` is from `from`: 1 for north, 2 for north-east, and so on clockwise to 8, north-west. Nil if one of
-- them is missing. The words are yours: `directions[XEL.direction(a, b)]`.
function XEL.direction(from, to): number?
	if not from or not to then
		return nil
	end
	-- x grows to the east and y to the north.
	return math.floor(math.deg(math.atan2(to.x - from.x, to.y - from.y)) / 45 + 0.5) % 8 + 1
end

function XEL.trim(s: string): string
	-- Two plain passes: the usual one-liner takes forever on a long run of spaces.
	return s:match("^%s*$") and "" or (s:match("^%s*(.*%S)"))
end

-- The server's language, as xel_core's config says: "en", "fr". A resource's own
-- config may name another.
function XEL.language(own: string?): string
	return own or XEL.shared.config.locale or "en"
end

-- The texts of a config, in the server's language or in `own`, and in English where the translation lacks one:
-- local words = XEL.texts(Config.text, Config.locale) -- Config.text = {en = {paid = "Paid {amount}.", reasons = {...}}, fr = {...}}
-- words.say("paid", {amount = "$5"}), words.why(reason), words.get("directions", 3)
-- Not the platform's `t`: that one reads its words in other files, and picks the language in another way.
function XEL.texts(all, own: string?)
	local english = all.en or {}
	local words = {}

	-- What the config has under that name, as it is, or line `id` of it when it is a list. Nil if it isn't there.
	function words.get(key: string, id: any?): any
		-- Looked up each time: the server's language is known once the core has answered.
		local here, there = (all[XEL.language(own)] or english)[key], english[key]
		if id == nil then
			return here or there
		end
		return (type(here) == "table" and here[id]) or (type(there) == "table" and there[id]) or nil
	end

	-- A line, with each {name} in it replaced by values.name. One that is nowhere is its own name.
	function words.say(key: string, values): string
		local text = words.get(key) or key
		return if values then (text:gsub("{(%w+)}", values)) else text
	end

	-- The core's short reason in words: those of `reasons`, or its line `other`.
	function words.why(reason: any): string
		local code = tostring(reason)
		local text = words.get("reasons", code)
		if not text then
			print("refused: " .. code) -- one the config has no words for: the owner should see it
			text = words.get("reasons", "other") or code
		end
		return text
	end

	return words
end

-- What a description says now: a field may be a function, so that it can use the
-- server's language, which is only known once the core has answered.
local function settled(def)
	if type(def) ~= "table" then
		return def
	end
	local out = {}
	for k, v in def do
		out[k] = if type(v) == "function" then v() else v
	end
	return out
end

-- A whole number within bounds, or nil. For anything a player typed or sent.
function XEL.int(value: any, min: number?, max: number?): number?
	local n = tonumber(value)
	if not n or n ~= n or n % 1 ~= 0 or math.abs(n) > 9007199254740991 then
		return nil
	end
	if (min and n < min) or (max and n > max) then
		return nil
	end
	return n
end

-- What a player typed, fit to keep or to show: a space for each control character (a new line, a tab), none at the ends,
-- and from `min` to `max` letters; else nil. With 0 for `min`, nothing typed is "" and nil is only too much of it.
function XEL.cleanText(text: any, min: number, max: number): string?
	-- Its size comes before anything that walks it. A letter is 4 bytes at most.
	if type(text) ~= "string" or #text > max * 4 then
		return nil
	end
	text = XEL.trim((text:gsub("%c", " ")))
	local length = utf8.len(text)
	if not length or length < min or length > max then
		return nil
	end
	return text
end

---------------------------------------------------------------------------
-- Zones, both sides: an area, and who goes in and out of it
---------------------------------------------------------------------------

-- local zone = XEL.zones.poly({points={{x=, y=, z=}, ...}, onEnter=function(player, zone) end, onLeave=function(player, zone, why) end})
-- zone:contains(point or player), zone:remove(). Those staff draw with /zone: XEL.zones.named, on the server.
XEL.zones = {}
local Zone = {}
Zone.__index = Zone

-- Each side has its own: everyone there is now, key -> {who, at}, or nil when that can't be told; and one player's position.
local people_now, position_of

local function between(n: any, min: number, max: number): boolean
	return type(n) == "number" and n >= min and n <= max -- no NaN passes
end

-- Above 0: `p` is to the left of the line from `a` to `b`. Below: to the right.
local function left_of(a, b, p): number
	return (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x)
end

-- Whether `p` is on the side from `a` to `b`, to a centimetre.
local function on_side(a, b, p): boolean
	local dx, dy = b.x - a.x, b.y - a.y
	local long = dx * dx + dy * dy
	local t = if long > 0 then math.clamp(((p.x - a.x) * dx + (p.y - a.y) * dy) / long, 0, 1) else 0
	local ex, ey = a.x + t * dx - p.x, a.y + t * dy - p.y
	return ex * ex + ey * ey <= 0.0001
end

-- Whether sides through these corners, in this order, cross, touch or turn back on themselves. `open`: without the
-- side from the last corner to the first, for a shape still being drawn.
function XEL.zones.crosses(points, open: boolean?): boolean
	local n = #points
	local sides = if open then n - 1 else n
	for i = 1, sides do
		local a, b = points[i], points[i % n + 1]
		if on_side(a, a, b) then
			return true -- two corners in the same spot
		end
		for j = i + 1, sides do
			local c, d = points[j], points[j % n + 1]
			local after, before = j == i + 1, i == 1 and j == n
			if after or before then
				-- They share a corner, and may meet nowhere else.
				if (after and (on_side(a, b, d) or on_side(c, d, a))) or (before and (on_side(c, d, b) or on_side(a, b, c))) then
					return true
				end
			elseif (left_of(a, b, c) * left_of(a, b, d) < 0 and left_of(c, d, a) * left_of(c, d, b) < 0)
				or on_side(a, b, c) or on_side(a, b, d) or on_side(c, d, a) or on_side(c, d, b)
			then
				return true
			end
		end
	end
	return false
end

-- One timer for all the zones of this resource with a function to call; none while there are none.
local LOOK = if CLIENT then 200 else 500 -- milliseconds
local watched_zones = {}
local look_timer = nil

local function gone(zone, key, why: string)
	local who = zone._in[key]
	zone._in[key] = nil
	if who and zone.onLeave then
		XEL.thread(zone.onLeave, who, zone, why)
	end
end

local function look()
	local people = people_now()
	if not people then
		return
	end
	for zone in table.clone(watched_zones) do
		for key, who in table.clone(zone._in) do
			local p = people[key]
			if not p or p.who.citizenid ~= who.citizenid then
				gone(zone, key, "left") -- no longer there at all, or someone else by now
			end
		end
		for key, p in people do
			if not watched_zones[zone] then
				break -- one of its functions removed it
			end
			if not zone:contains(p.at) then
				gone(zone, key, "moved")
			else
				local new = not zone._in[key]
				zone._in[key] = p.who
				if new and zone.onEnter then
					XEL.thread(zone.onEnter, p.who, zone)
				end
			end
		end
	end
end

local function pulse()
	if next(watched_zones) and not look_timer then
		look_timer = set_interval(LOOK, look)
	elseif not next(watched_zones) and look_timer then
		clear_timer(look_timer)
		look_timer = nil
	end
end

local function new_zone(def, name: any)
	local zone = setmetatable({ name = name, onEnter = def.onEnter, onLeave = def.onLeave, _in = {} }, Zone)
	if zone.onEnter or zone.onLeave then
		watched_zones[zone] = true
		pulse()
	end
	return zone
end

-- Gives a zone its shape: that of another zone, or none.
local function shape_as(zone, from)
	for _, key in { "kind", "points", "bottom", "top", "x", "y", "z", "radius", "_box" } do
		zone[key] = from and from[key]
	end
	return zone
end

-- Any shape, walked round corner by corner: 3 to 64 of them. `bottom` and `top` are heights; without them, from 2 metres
-- under the lowest corner to 4 over the highest.
function XEL.zones.poly(def)
	local given = type(def) == "table" and def.points
	if type(given) ~= "table" or #given < 3 or #given > 64 then
		return nil, "invalid_zone"
	end
	local points, low, high = {}, math.huge, -math.huge
	local box = { math.huge, -math.huge, math.huge, -math.huge }
	for i, p in ipairs(given) do
		if type(p) ~= "table" or not between(p.x, -100000, 100000) or not between(p.y, -100000, 100000) or (p.z ~= nil and not between(p.z, -100000, 100000)) then
			return nil, "invalid_zone"
		end
		points[i] = { x = p.x, y = p.y, z = p.z }
		low, high = math.min(low, p.z or math.huge), math.max(high, p.z or -math.huge)
		-- A centimetre more: as far as a side reaches.
		box[1], box[2] = math.min(box[1], p.x - 0.01), math.max(box[2], p.x + 0.01)
		box[3], box[4] = math.min(box[3], p.y - 0.01), math.max(box[4], p.y + 0.01)
	end
	if #points ~= #given then
		return nil, "invalid_zone" -- a hole in the list
	end
	local bottom = if def.bottom == nil then low - 2 else def.bottom
	local top = if def.top == nil then high + 4 else def.top
	if not between(bottom, -100000, 100000) or not between(top, -100000, 100000) or top <= bottom then
		return nil, "invalid_zone"
	end
	if XEL.zones.crosses(points) then
		return nil, "crossing_sides"
	end
	return shape_as(new_zone(def, def.name), { kind = "poly", points = points, bottom = bottom, top = top, _box = box })
end

-- Its sides go north-south and east-west: `from` and `to` are two opposite corners. Heights as for poly.
function XEL.zones.box(def)
	local a, b = type(def) == "table" and def.from, type(def) == "table" and def.to
	if type(a) ~= "table" or type(b) ~= "table" then
		return nil, "invalid_zone"
	end
	local z = if type(a.z) == "number" and type(b.z) == "number" then (a.z + b.z) / 2 else nil
	local corners = table.clone(def)
	corners.points = { a, { x = b.x, y = a.y, z = z }, b, { x = a.x, y = b.y, z = z } }
	return XEL.zones.poly(corners)
end

function XEL.zones.sphere(def)
	if type(def) ~= "table" or not between(def.x, -100000, 100000) or not between(def.y, -100000, 100000)
		or not between(def.z, -100000, 100000) or not between(def.radius, 0.1, 100000)
	then
		return nil, "invalid_zone"
	end
	return shape_as(new_zone(def, def.name), { kind = "sphere", x = def.x, y = def.y, z = def.z, radius = def.radius })
end

-- Whether a point ({x, y, z}), or where a player is now, is in it. A side is part of it.
function Zone:contains(what: any): boolean
	local at = what
	if type(what) == "table" and what.citizenid then
		at = position_of(what)
	end
	if not self.kind or not at then
		return false
	end
	local x, y, z = at.x, at.y, at.z
	if self.kind == "sphere" then
		local dx, dy, dz = x - self.x, y - self.y, z - self.z
		return dx * dx + dy * dy + dz * dz <= self.radius * self.radius
	end
	local box = self._box
	if x < box[1] or x > box[2] or y < box[3] or y > box[4] or z < self.bottom or z > self.top then
		return false
	end
	-- A line from there to the east crosses the sides an odd number of times.
	local inside, a = false, self.points[#self.points]
	for _, b in self.points do
		if on_side(a, b, at) then
			return true
		end
		if (a.y > y) ~= (b.y > y) and x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x then
			inside = not inside
		end
		a = b
	end
	return inside
end

local named_zones = {} -- those that follow what staff draw (server)

-- It is nowhere from now on. Whoever is in it leaves it.
function Zone:remove()
	watched_zones[self], named_zones[self] = nil, nil
	pulse()
	shape_as(self, nil)
	for key in table.clone(self._in) do
		gone(self, key, "removed")
	end
end

---------------------------------------------------------------------------
-- Client
---------------------------------------------------------------------------

if CLIENT then
	XEL.player = nil -- your own character's data, or nil before it is loaded

	function XEL.isLoaded(): boolean
		return XEL.player ~= nil
	end

	-- `fn` runs when this script starts, and again each time the server half of the resource does. The platform leaves a
	-- game's script running when the resource restarts with the same client files: `resource_started` isn't heard then,
	-- and the server half has forgotten what the game told it.
	function XEL.onStart(fn)
		on("resource_started", fn)
		net.on(`xel:client:again:{resource}`, fn)
	end

	function XEL.notify(text: string, ms: number?)
		ui.notify(text, ms)
	end

	net.on("xel:client:load", function(data, shared)
		local again = XEL.player ~= nil and XEL.player.citizenid == data.citizenid
		XEL.player, XEL.shared, XEL.isReady = data, shared, true
		if not again then
			fire("playerLoaded", data)
		end
	end)

	net.on("xel:client:update", function(key, value)
		if not XEL.player then
			return
		end
		local old = XEL.player[key]
		XEL.player[key] = value
		fire("playerUpdated", key, value, old)
		if key == "job" then
			fire("jobChanged", value, old)
		elseif key == "gang" then
			fire("gangChanged", value, old)
		elseif key == "money" then
			fire("moneyChanged", value, old)
		end
	end)

	net.on("xel:client:shared", function(key, value)
		XEL.shared[key] = value
	end)

	net.on("xel:client:unload", function()
		local old = XEL.player
		XEL.player = nil
		if old then
			fire("playerUnloaded", old)
		end
	end)

	-- Zones made here follow this player alone. For what is shown or heard: what counts is decided on the server.
	function position_of(_)
		local self = me()
		local p = self and player(self.id)
		return p and p.pos
	end
	function people_now()
		local at = XEL.player and position_of(XEL.player)
		return { at and { who = XEL.player, at = at } or nil }
	end

	-- The menus the game itself opens, and their rows, by the game's own texts: they are in the player's language.
	-- One script of the game opens several of them: `beside` is a row that only this one has.
	local GAME_MENUS = {
		station = { script = "5b5eeffe", beside = "repair", rows = { repair = "c0381474", refuel = "c791951b" } }, -- a petrol station's pump
	}
	local changed = {} -- menu -> the rows asked for
	local chosen = {} -- the name a row of ours has for the platform -> what it does
	local listens, later = false, false

	local function listen()
		listens = true
		on("tick", function()
			local action = ui.game_row_chosen()
			local row = action and chosen[action]
			if not row then
				return
			end
			if row.event then
				net.emit(row.event)
			end
			if row.onSelect then
				XEL.thread(row.onSelect)
			end
		end)
	end

	-- The words of one of the game's rows: a name from the table, the id of one of its texts, or words as they are.
	-- nil: its texts aren't loaded yet.
	local function words_of(menu, row: string): string?
		local id = menu.rows[row] or row
		if not id:match("^%x%x%x%x%x%x%x%x$") then
			return id
		end
		local words = text.get(id)
		return if type(words) == "string" and words ~= "" then words else nil
	end

	local function put_rows()
		local out, wait_ = {}, false
		table.clear(chosen)
		for name, rows in changed do
			local menu = GAME_MENUS[name]
			local beside = words_of(menu, menu.beside)
			for i, row in rows do
				local words = row.row and words_of(menu, row.row)
				if (row.row and not words) or (not row.row and not beside) then
					wait_ = true -- the others don't wait for it
				elseif row.remove then
					table.insert(out, { script = menu.script, row = words, remove = true })
				else
					local action = if row.event or row.onSelect then `{name}:{i}` else nil
					if action then
						chosen[action] = row
					end
					table.insert(out, { script = menu.script, row = words, words = row.label, action = action, beside = if row.row then nil else beside })
				end
			end
		end
		ui.game_rows(out)
		if not listens and next(chosen) then
			listen()
		end
		if wait_ and not later then
			later = true
			set_timeout(5000, function()
				later = false
				put_rows()
			end)
		end
	end

	-- Changes a menu the game itself opens, from the next time it opens:
	-- XEL.changeGameMenu("station", {
	--     { row = "repair", remove = true },
	--     { label = "Wash the car ($10)", event = "my_wash:pay" },
	-- })
	-- Said again, it takes the place of what this resource said before; nil: the game's own again.
	-- false: the platform can't.
	function XEL.changeGameMenu(name: string, rows): boolean
		if not GAME_MENUS[name] then
			error(`XEL.changeGameMenu: no menu "{name}" of the game's is known`, 2)
		end
		for i, row in rows or {} do
			local does = row.event or row.onSelect
			if row.remove and (not row.row or row.label or does) then
				error(`XEL.changeGameMenu: row {i}: remove goes with row alone`, 2)
			elseif not row.remove and not (if row.row then row.label or does else row.label and does) then
				error(`XEL.changeGameMenu: row {i}: a row of yours needs a label, and event or onSelect`, 2)
			end
		end
		if type(ui.game_rows) ~= "function" or type(text) ~= "table" or type(text.get) ~= "function" then
			return false
		end
		changed[name] = rows
		put_rows()
		return true
	end

	-- XEL.callback("name", ...): asks this resource's server side, or another's
	-- with "resource/name". Waits for the answer, or calls back with it.
	local waiting = {}
	local heard = {}

	function XEL.callback(name: string, ...)
		local target, short = name:match("^([%w_-]+)/(.+)$")
		target, name = target or resource, short or name
		if not heard[target] then
			heard[target] = true
			net.on("xel:cbr:" .. target, function(id, ok, ...)
				local resolve = waiting[id]
				if resolve then
					waiting[id] = nil
					if ok then
						resolve(...)
					else
						resolve(nil, ...)
					end
				end
			end)
		end
		local cb, args = split(...)
		local id = next_id()
		local function send(resolve)
			waiting[id] = resolve
			net.emit("xel:cb:" .. target, id, name, table.unpack(args, 1, args.n))
			set_timeout(15000, function()
				if waiting[id] then
					waiting[id] = nil
					resolve(nil, "timeout")
				end
			end)
		end
		if cb then
			send(function(...)
				XEL.thread(cb, ...)
			end)
			return
		end
		return await(send)
	end

	-- XEL.registerCallback("look", function(data) return ... end): answers XEL.ask and player:ask of this resource's
	-- server side. It may wait.
	local answers = {}
	function XEL.registerCallback(name: string, fn)
		answers[name] = fn
	end

	net.on("xel:ask:" .. resource, function(id, question)
		local name = question.name
		local fn = answers[name]
		if not fn then
			return net.emit("xel:ui:result", id, false, "unknown callback")
		end
		XEL.thread(function()
			local result = table.pack(pcall(fn, question.data))
			if result[1] then
				net.emit("xel:ui:result", id, true, table.unpack(result, 2, result.n))
			else
				report(name .. ": " .. tostring(result[2]))
				net.emit("xel:ui:result", id, false, "failed")
			end
		end)
	end)

	-- The prompt of places and its key, for a spot of this script's own. Say it again at least once a second while it
	-- should stay: true once after the key was pressed. False for `text` takes it away at once.
	-- The core's on every build. The platform's own (`ui.prompt`, after build 198) has the game's key, stays until it is
	-- taken down, and the last resource to ask has it.
	function XEL.prompt(text: string | false): boolean
		return type(call) == "function" and call(CORE, "prompt", resource, text) == true
	end

	on("resource_started", function()
		if resource ~= CORE then
			net.emit("xel:client:hello")
		end
	end)
	return
end

---------------------------------------------------------------------------
-- Server: calling the core
---------------------------------------------------------------------------

local pending = {}
local online = {} -- player number -> Player
local call_resource = call -- the platform's own, which asks another resource and doesn't wait

-- The number of the last change the core made to each part of a player we keep: a change that comes by event after
-- a newer one came with a direct call's answer doesn't take its place.
local stamps = {} -- player number -> key -> number

-- What a direct call changed, so that what a script reads after its call is up to date, as with the event.
local function absorb(changes)
	if type(changes) ~= "table" then
		return
	end
	for _, c in changes do
		local source, key, number = c[1], c[2], c[4]
		local p = online[source]
		if p and type(key) == "string" and type(number) == "number" then
			local mine = stamps[source]
			if not mine then
				mine = {}
				stamps[source] = mine
			end
			if not mine[key] or number > mine[key] then
				mine[key] = number
				p[key] = c[3]
			end
		end
	end
end

-- Straight to the core with the platform's calls between resources where they exist (build 196 and later), else
-- by event. The core itself keeps to its events.
local direct = type(call_resource) == "function" and resource ~= CORE

local function send(method: string, resolve, seconds: number?, args)
	local id = next_id()
	if direct then
		local r = table.pack(pcall(call_resource, CORE, "rpc", resource, id, method, table.unpack(args, 1, args.n)))
		local how = r[1] and r[2]
		if how == "done" then
			absorb(r[3])
			if r[4] then
				resolve(table.unpack(r, 5, r.n))
			else
				resolve(nil, table.unpack(r, 5, r.n))
			end
			return
		end
		pending[id] = { resolve = resolve, till = now() + (seconds or 10) }
		-- "later": the answer comes by event. Nothing: the core didn't take the call (an older core, not running, too
		-- many calls inside each other), or its answer couldn't come back this way, in which case it sends it again.
		if how == "later" or select(2, pcall(call_resource, CORE, "rpc.resend", resource, id)) == true then
			return
		end
	else
		pending[id] = { resolve = resolve, till = now() + (seconds or 10) }
	end
	emit("xel:rpc", resource, id, method, table.unpack(args, 1, args.n))
end

on("xel:rpc:" .. resource, function(id, ok, ...)
	local p = pending[id]
	if not p then
		return
	end
	pending[id] = nil
	if ok then
		p.resolve(...)
	else
		p.resolve(nil, ...)
	end
end)

-- XEL.call(method, ..., callback?): any core method by name. Returns what it
-- returns, or nil and a reason.
function XEL.call(method: string, ...)
	local cb, args = split(...)
	if cb then
		send(method, function(...)
			XEL.thread(cb, ...)
		end, nil, args)
		return
	end
	return await(function(resolve)
		send(method, resolve, nil, args)
	end)
end
local call = XEL.call

---------------------------------------------------------------------------
-- Server: players
---------------------------------------------------------------------------

local Player = {}
Player.__index = Player
XEL.Player = Player -- add your own methods here if you like

local function wrap(data)
	return setmetatable(data, Player)
end

-- The character a connected player is playing, or nil.
function XEL.getPlayer(source: number)
	return online[source]
end

function XEL.getPlayers()
	local list = {}
	for _, p in online do
		table.insert(list, p)
	end
	table.sort(list, function(a, b)
		return a.source < b.source
	end)
	return list
end

function XEL.getPlayerByCitizenId(citizenid: string)
	for _, p in online do
		if p.citizenid == citizenid then
			return p
		end
	end
	return nil
end

-- Everyone in a job. `onDuty` true: only those on duty.
function XEL.getPlayersByJob(job: string, onDuty: boolean?)
	local list = {}
	for _, p in XEL.getPlayers() do
		if p.job.name == job and (not onDuty or p.job.onDuty) then
			table.insert(list, p)
		end
	end
	return list
end

-- A character whether or not they are connected. Its methods work the same;
-- `source` is nil while they are away. Waits.
function XEL.getCharacter(citizenid: string, cb)
	local live = XEL.getPlayerByCitizenId(citizenid)
	if live then
		if cb then
			XEL.thread(cb, live)
			return
		end
		return live
	end
	if cb then
		call("character.get", citizenid, function(data, reason)
			cb(data and wrap(data), reason)
		end)
		return
	end
	local data, reason = call("character.get", citizenid)
	return data and wrap(data), reason
end

function XEL.nearbyPlayers(source: number, radius: number)
	local here = player(source)
	local list = {}
	if here and here.pos then
		for _, p in XEL.getPlayers() do
			local other = p.source ~= source and player(p.source)
			if other and other.zone == here.zone and XEL.distance(here.pos, other.pos) <= radius then
				table.insert(list, p)
			end
		end
	end
	return list
end

-- The nearest other player within `reach` metres in the same world, and how far they are; nil for nobody.
-- `fits(player, distance)`: only those it answers true for.
function XEL.nearestPlayer(source: number, reach: number, fits): (any, number?)
	local here = player(source)
	local best, least = nil, nil
	for _, p in XEL.nearbyPlayers(source, reach) do
		local other = player(p.source)
		local d = XEL.distance(here and here.pos, other and other.pos)
		if d < (least or math.huge) and (not fits or fits(p, d)) then
			best, least = p, d
		end
	end
	return best, least
end

-- Where they stand ({x, y, z}), or nil.
function Player:position()
	local p = self.source and player(self.source)
	return p and p.pos
end

function Player:isNear(target, radius: number): boolean
	local at = target
	if type(target) == "table" and target.citizenid then
		at = target:position()
	end
	return XEL.distance(self:position(), at) <= radius
end

-- Still connected, and still playing this character. Ask it again after every wait.
function Player:isStillHere(): boolean
	return self.source ~= nil and online[self.source] == self
end

-- The same, and still at that place (or point, or player): a menu stays open while they walk away. `reach`: metres, and
-- more when an admin made the place itself bigger. Without it, as far as a menu of the place stays open.
function Player:isStillAt(place, reach: number?): boolean
	if not place or not self:isStillHere() then
		return false
	end
	local own = type(place.data) == "table" and tonumber(place.data.radius) or nil
	return self:isNear(place, if reach then math.max(reach, (own or 0) + 3) else (tonumber(place.radius) or own or 2) + 3)
end

-- Money. Accounts: "cash", "bank", "dirty". Amounts are whole numbers above 0.
function Player:getMoney(account: string): number
	return self.money[account] or 0
end
function Player:addMoney(account: string, amount: number, reason: string?, cb)
	return call("money.add", self.citizenid, account, amount, reason, cb)
end
-- Nil when they can't afford it: nothing is taken. Never check first and take after.
function Player:removeMoney(account: string, amount: number, reason: string?, cb)
	return call("money.remove", self.citizenid, account, amount, reason, cb)
end
function Player:setMoney(account: string, amount: number, reason: string?, cb)
	return call("money.set", self.citizenid, account, amount, reason, cb)
end
-- Between two people, all or nothing. `to`: a player object or a citizen id.
function Player:transferMoney(to, account: string, amount: number, reason: string?, cb)
	return call("money.transfer", self.citizenid, type(to) == "table" and to.citizenid or to, account, amount, reason, cb)
end
-- From one of their own accounts to another (deposit, withdraw).
function Player:moveMoney(from: string, to: string, amount: number, reason: string?, cb)
	return call("money.move", self.citizenid, from, to, amount, reason, cb)
end
-- Their last movements, newest first: {{account, delta, balance, reason, at}}.
function Player:getTransactions(account: string?, limit: number?, cb)
	return call("money.history", self.citizenid, account, limit, cb)
end

-- Job, gang, staff group.
function Player:setJob(name: string, grade: number?, cb)
	return call("job.set", self.citizenid, name, grade, cb)
end
function Player:setDuty(onDuty: boolean, cb)
	return call("job.duty", self.citizenid, onDuty, cb)
end
function Player:hasJob(name: string, minGrade: number?): boolean
	return self.job.name == name and self.job.grade.level >= (minGrade or 0)
end
function Player:setGang(name: string, grade: number?, cb)
	return call("gang.set", self.citizenid, name, grade, cb)
end
function Player:hasGang(name: string, minGrade: number?): boolean
	return self.gang.name == name and self.gang.grade.level >= (minGrade or 0)
end
function Player:setGroup(group: string, cb)
	return call("group.set", self.citizenid, group, cb)
end

local function node_matches(have: string, wanted: string): boolean
	if have == "*" or have == wanted then
		return true
	end
	return have:sub(-2) == ".*" and wanted:sub(1, #have - 1) == have:sub(1, -2)
end

-- Whether their staff group holds a permission, e.g. player:can("command.setjob").
-- The server's own admins (admins.txt) have all of them.
function Player:can(node: string): boolean
	if self.source and is_admin(self.source) then
		return true
	end
	local group = XEL.shared.groups[self.group]
	if group then
		for _, have in group.permissions do
			if node_matches(have, node) then
				return true
			end
		end
	end
	return false
end
-- Whether their staff group is this one or above it.
function Player:isAtLeast(group: string): boolean
	if self.source and is_admin(self.source) then
		return XEL.shared.groups[group] ~= nil
	end
	local mine, wanted = XEL.shared.groups[self.group], XEL.shared.groups[group]
	return mine ~= nil and wanted ~= nil and mine.level >= wanted.level
end

-- Who they look like from now on: the hash of a person of the game, in hex.
function Player:setModel(model: string, cb)
	return call("model.set", self.citizenid, model, cb)
end

-- Anything you want kept with the character. Values: text, numbers, booleans, tables.
function Player:getMeta(key: string)
	return self.metadata[key]
end
function Player:setMeta(key: string, value: any, cb)
	return call("meta.set", self.citizenid, key, value, cb)
end
-- Adds to a number and keeps it within min and max (0 and 100 unless given).
function Player:addMeta(key: string, delta: number, min: number?, max: number?, cb)
	return call("meta.add", self.citizenid, key, delta, min, max, cb)
end

-- Items. What is in the bag they carry counts with the pockets, but for weapons, things to wear and other bags: what doesn't fit
-- the pockets goes there by itself, and is taken from there when the pockets haven't enough.
function Player:itemCount(name: string): number
	return self.items[name] or 0
end
function Player:hasItem(name: string, count: number?): boolean
	return self:itemCount(name) >= (count or 1)
end
function Player:addItem(name: string, count: number?, metadata, cb)
	return call("item.add", self.citizenid, name, count or 1, metadata, cb)
end
function Player:removeItem(name: string, count: number?, slot: number?, cb)
	return call("item.remove", self.citizenid, name, count or 1, slot, cb)
end
-- Hands items to someone, all or nothing. Distance is yours to check.
function Player:giveItem(to, name: string, count: number?, cb)
	return call("item.transfer", self.citizenid, type(to) == "table" and to.citizenid or to, name, count or 1, cb)
end
-- As many as fit, into the bag they carry first, then the pockets: how many went in.
function Player:stow(name: string, count: number?, cb)
	return call("item.stow", self.citizenid, name, count or 1, cb)
end
-- What is in the bag they carry, as getInventory says it; nil and "not_found" without one.
function Player:getBag(cb)
	return call("bag.get", self.citizenid, cb)
end
function Player:canCarry(name: string, count: number?, cb)
	return call("item.canCarry", self.citizenid, name, count or 1, cb)
end
-- Every stack that itemCount counts, as the items of getInventory. Those in the bag have inBag = true: exchange wants it back
-- with their slot.
function Player:getItems(cb)
	return call("item.list", self.citizenid, cb)
end
-- What is in their pockets, slot by slot.
function Player:getInventory(cb)
	return call("inventory.get", "player:" .. self.citizenid, cb)
end
-- Money for items in one step: pays only if everything fits, gives only if paid.
-- cart = {{name="bread", count=2, price=5}, ...}
function Player:buy(cart, account: string, reason: string?, cb)
	return call("shop.buy", self.citizenid, cart, account, reason, cb)
end
-- Several changes at once, all or nothing: work that turns one thing into another, a sale, a pay.
-- deal = {take={{name, count, slot?, inBag?}}, give={{name, count, metadata?}}, money=50 (or -50), account="cash",
-- society={name, amount} (on top, for a company), meta={key=value}, bag=true (the bag they carry before the pockets)}.
-- Every part may be left out.
function Player:exchange(deal, reason: string?, cb)
	return call("exchange", self.citizenid, deal, reason, cb)
end
-- Opens a shared container: a stash, a trunk, an evidence locker.
-- options = {label="Evidence", slots=50, maxWeight=100000}
function Player:openStash(id: string, options, cb)
	return call("inventory.openStash", self.source, id, options, cb)
end

-- Vehicles they own.
function Player:getVehicles(cb)
	return call("vehicle.list", self.citizenid, cb)
end
-- options = {label="Tulip", garage="central", plate="MYPLATE"}
function Player:giveVehicle(model: string, options, cb)
	return call("vehicle.create", self.citizenid, model, options, cb)
end

-- The money and the vehicle in one step, like player:buy.
function Player:buyVehicle(model: string, price: number, account: string, options, cb)
	return call("vehicle.buy", self.citizenid, model, price, account, options, cb)
end

-- Body.
function Player:revive(position, cb)
	return call("body.revive", self.source, position, cb)
end
function Player:heal(cb)
	return call("body.heal", self.source, cb)
end
function Player:teleport(position, cb)
	return call("body.teleport", self.source, position, cb)
end
function Player:kick(reason: string?)
	return self.source ~= nil and kick(self.source, reason)
end

---------------------------------------------------------------------------
-- Server: what a player sees. No page of your own needed.
---------------------------------------------------------------------------

local asked = {} -- request id -> {source, kind, resolve, moved}

-- One question at a time for each player, and one progress bar: a newer one closes
-- the older, as it does on their screen. Nothing piles up for who never answers.
-- `unseen`: something their game answers by itself (XEL.ask). It is on no screen, so it closes nothing.
local function ask(source: number, event: string, def, resolve, seconds: number?, unseen: boolean?)
	local kind = if unseen then "unseen" elseif event == "xel:ui:progress" then "progress" else "question"
	for id, a in asked do
		if not unseen and a.source == source and a.kind == kind then
			asked[id] = nil
			set_timeout(0, function()
				a.resolve(nil)
			end)
			break
		end
	end
	local id = next_id()
	asked[id] = { source = source, kind = kind, resolve = resolve, till = now() + (seconds or 900) }
	net.emit(source, event, id, def)
	return id
end

-- What follows `id` came from a player's game: each caller checks it before using it.
net.on("xel:ui:result", function(source, id, ...)
	local a = type(id) == "string" and asked[id]
	if a and a.source == source then
		asked[id] = nil
		a.resolve(...)
	end
end)

-- The row they are on, while a menu with `moved` is open.
net.on("xel:ui:at", function(source, id, index)
	local a = type(id) == "string" and asked[id]
	if a and a.source == source and a.moved then
		a.moved(index)
	end
end)

local function drop_questions(source: number)
	local gone = {}
	for id, a in asked do
		if a.source == source then
			gone[id] = a
		end
	end
	for id, a in gone do
		asked[id] = nil
		a.resolve(nil)
	end
end

-- XEL.ask(source, "look", 6, data): asks a player's game, where this resource's client side answers with
-- XEL.registerCallback("look", function(data) return ... end). Waits, `seconds` at most (15 unless given). Returns what
-- that function did, or nil and why: "timeout", "offline" (they left), "unknown callback" or "failed".
-- A player's game can answer anything: check every value.
-- By our own events: platform build 198 has no questions of its own. Later ones do (`net.ask`), with one time limit for
-- all those of a resource.
function XEL.ask(source: number, name: string, seconds: number?, data: any?, cb)
	local function start(resolve)
		if not source or not player(source) then
			return resolve(nil, "offline")
		end
		ask(source, "xel:ask:" .. resource, { name = name, data = data }, function(ok, ...)
			if ok == true then
				return resolve(...)
			end
			local why = (...)
			if ok == nil and why == nil then
				why = "offline" -- drop_questions: nobody answered, and nobody will
			elseif why ~= "timeout" and why ~= "unknown callback" then
				why = "failed"
			end
			resolve(nil, why)
		end, seconds or 15, true)
	end
	if cb then
		start(function(...)
			XEL.thread(cb, ...)
		end)
		return
	end
	return await(start)
end
function Player:ask(name: string, seconds: number?, data: any?, cb)
	return XEL.ask(self.source, name, seconds, data, cb)
end

-- type: "info", "success", "warning" or "error".
function XEL.notify(source: number, text: string, type_: string?, ms: number?)
	net.emit(source, "xel:ui:notify", { text = text, type = type_ or "info", ms = ms })
end
function Player:notify(text: string, type_: string?, ms: number?)
	if self.source then
		XEL.notify(self.source, text, type_, ms)
	end
end

-- The way through menus. One asked for after a choice in another, in the same thread, is
-- under it: there the player has a key for one step back, and a key that closes it all.
-- Scripts say nothing of it. A step back is nil, as closing always was, and a script whose
-- menus are in loops shows the one before again by itself. When they close it all, those
-- before answer nil too, without being shown.
local trails = setmetatable({}, { __mode = "k" }) -- thread -> its trail

-- `place`: where the thread began, if it was at a place.
local function trail_of(source: number)
	local co = coroutine.running()
	local trail = trails[co]
	if not trail or trail.source ~= source then
		trail = { source = source, menus = {}, after = nil, left = 0, at = 0, place = nil }
		if coroutine.isyieldable() then
			trails[co] = trail
		end
	end
	return trail
end

local function follow(trail, fn, ...)
	XEL.thread(function(...)
		trails[coroutine.running()] = trail
		fn(...)
	end, ...)
end

local AT_ONCE = 2 -- seconds in which a script comes back to the menus before

-- Where a menu called `title` is on the trail.
local function find(trail, title: string): number?
	for i, m in trail.menus do
		if m.title == title then
			return i
		end
	end
	-- After a step back it is the one before, whatever it is called now.
	return trail.after == "back" and math.max(#trail.menus, 1) or nil
end

-- The row they had chosen in it, if they step back to it.
local function chosen_before(trail, title: string): number?
	local m = trail.after == "back" and trail.menus[find(trail, title)]
	return m and m.row or nil
end

-- How deep it is, from 1. Nil: it was just closed along with the others.
local function enter(trail, title: string): number?
	local menus = trail.menus
	if trail.after == "closed" then
		if trail.left > 0 and now() - trail.at < AT_ONCE then
			trail.left -= 1
			trail.at = now()
			return nil
		end
		table.clear(menus)
	end
	local depth = find(trail, title) or #menus + 1
	for i = #menus, depth + 1, -1 do
		menus[i] = nil
	end
	menus[depth] = { title = title }
	return depth
end

local function leave(trail, row: number?, back: boolean)
	local menus = trail.menus
	if row then
		trail.after = "choice"
		if #menus > 0 then
			menus[#menus].row = row
		end
	elseif back then
		trail.after = "back"
		menus[#menus] = nil
	else
		trail.after, trail.left, trail.at = "closed", math.max(#menus - 1, 0), now()
	end
end

-- player:menu({title="Garage", items={{label="Tulip", value=1, right="$50"}, ...}})
-- Waits for the choice: returns its value (or its place in the list) and the item;
-- nil when they close it, or after def.timeout seconds (15 minutes unless given). A third
-- value is true when they went one step back rather than closed it all.
-- An item with onSelect has it called first. `at`: the row it opens on, from 1.
-- The player goes on walking meanwhile; `hold = true` keeps them there, with the mouse.
-- `moved`: called with the number of the row they stop on, and its item, before they choose any. Not where the game's own
-- list draws the menu, nor where it is written as text.
-- `game`: true and the game's own list draws it where it can (Config.interaction): the rows alone, 12 at most, those that are
-- disabled left out. An item's `short` is what its row says there, instead of its label and what is at its right.
-- `near`: a position, or false; further than `reach` metres from it the menu closes. In
-- what a place runs, that is the place, unless said otherwise.
-- In an action's function the list it was chosen in is before its first menu, and the core shows that one again.
-- `back`: true if there is something before this menu that the trail can't know of. False
-- if there isn't: a new start, as the next question of a test is.
-- An item's `item`: the name of the thing it is about. If the owner gave that a picture of their own, the row has it.
local PAGE = 60

local function own_picture(name)
	local def = type(name) == "string" and XEL.shared.items and XEL.shared.items[name]
	return def and def.image and name or nil
end

-- The rows from `first`, with a way to the rest: a page's message has a limit.
local function page_of(def, first: number, at: number)
	local n = #def.items
	local items = {}
	if first > 1 then
		table.insert(items, { label = `{math.max(1, first - PAGE)}-{first - 1} / {n}`, icon = "left", page = math.max(1, first - PAGE) })
	end
	for i = first, math.min(n, first + PAGE - 1) do
		local item = table.clone(def.items[i])
		item.value = if item.value ~= nil then item.value else i
		item._row = i
		table.insert(items, item)
	end
	if first + PAGE <= n then
		table.insert(items, { label = `{first + PAGE}-{math.min(n, first + 2 * PAGE - 1)} / {n}`, icon = "right", page = first + PAGE })
	end
	local at = at >= first and at < first + PAGE and at - first + (if first > 1 then 2 else 1) or nil
	local page = table.clone(def)
	page.items, page.at = items, at
	return page
end

function Player:menu(def, cb)
	if not self.source then
		return nil
	end
	local trail, title = trail_of(self.source), tostring(def.title)
	local at = def.at or chosen_before(trail, title) or 1
	if #def.items > PAGE + 2 then
		if cb then
			follow(trail, function()
				cb(self:menu(def))
			end)
			return
		end
		local first = ((XEL.int(at, 1, #def.items) or 1) - 1) // PAGE * PAGE + 1
		while self.source do
			local value, item, back = self:menu(page_of(def, first, at))
			if not item or not item.page then
				return value, item, back
			end
			first = item.page
		end
		return nil
	end
	local shown = {}
	for i, item in def.items do
		shown[i] = {
			label = tostring(item.label),
			description = item.description,
			right = item.right,
			icon = item.icon,
			blip = type(item.blip) == "string" and item.blip or nil, -- a map icon's picture, by its name
			item = own_picture(item.item),
			disabled = item.disabled,
			short = def.game == true and item.short or nil,
		}
	end
	if def.back == false then
		table.clear(trail.menus)
		trail.after = nil
	end
	local depth = enter(trail, title)
	if not depth then
		if cb then
			follow(trail, cb, nil)
		end
		return nil
	end
	local before = def.back
	local up = before == nil and depth == 1 and trail.up or nil -- the core's list this action was chosen in
	if before == nil then
		before = depth > 1 or up ~= nil
	end
	local function choose(index)
		local i = XEL.int(index, 1, #def.items)
		local item = i and def.items[i]
		if not item or item.disabled then
			local back = index == "back" and before == true
			leave(trail, nil, back)
			if back and up then
				up()
			end
			return nil, nil, back
		end
		leave(trail, item._row or i, false)
		if item.onSelect then
			item.onSelect(self, item)
		end
		if item.value ~= nil then
			return item.value, item
		end
		return i, item
	end
	local near = def.near
	if near == nil then
		near = trail.place
	end
	local public = {
		title = def.title,
		subtitle = def.subtitle,
		items = shown,
		at = XEL.int(at, 1, #def.items),
		back = before == true,
		hold = def.hold == true,
		game = def.game == true or nil,
		tells = def.moved ~= nil or nil,
		near = near and { x = near.x, y = near.y, z = near.z } or nil,
		reach = near and (tonumber(def.reach) or (tonumber(near.radius) or 2) + 3) or nil,
	}
	local function show(resolve)
		local id = ask(self.source, "xel:ui:menu", public, resolve, def.timeout)
		asked[id].moved = def.moved and function(index)
			local i = XEL.int(index, 1, #def.items)
			local item = i and def.items[i]
			if item and not item.disabled and not item.page then
				def.moved(item._row or i, item)
			end
		end
	end
	if cb then
		return show(function(index)
			follow(trail, function()
				cb(choose(index))
			end)
		end)
	end
	return choose((await(show)))
end

-- What the player sent for `fields`, each value checked; nil if any is wrong.
local function check_form(fields, values)
	if type(values) ~= "table" then
		return nil
	end
	local out = {}
	for _, f in fields do
		local v = values[f.name]
		local kind = f.type or "text"
		if kind == "check" then
			if f.required and v ~= true then
				return nil
			end
			out[f.name] = v == true
		elseif v == nil or v == "" then
			if f.required then
				return nil
			end
		elseif kind == "number" then
			local n = tonumber(v)
			if not n or n ~= n or math.abs(n) == math.huge or (f.min and n < f.min) or (f.max and n > f.max) then
				return nil
			end
			if not f.decimals and n % 1 ~= 0 then
				return nil
			end
			out[f.name] = n
		elseif kind == "select" then
			local found = false
			for _, o in f.options or {} do
				if o.value == v then
					found = true
				end
			end
			if not found then
				return nil
			end
			out[f.name] = v
		else
			local most = f.max or 200
			local length = type(v) == "string" and #v <= most * 4 and utf8.len(v)
			if not length or length > most or length < (f.min or 0) or v:find("%c") then
				return nil
			end
			out[f.name] = v
		end
	end
	return out
end

-- player:input({title="Transfer", fields={{name="amount", label="Amount", type="number", min=1, required=true}}})
-- Returns a table of values by name, already checked; nil when they cancel.
function Player:input(def, cb)
	if not self.source then
		return nil
	end
	if cb then
		ask(self.source, "xel:ui:dialog", def, function(values)
			XEL.thread(cb, check_form(def.fields, values))
		end, def.timeout)
		return
	end
	return check_form(
		def.fields,
		(await(function(resolve)
			ask(self.source, "xel:ui:dialog", def, resolve, def.timeout)
		end))
	)
end

-- A yes/no question, gone after a minute. True only for yes.
function Player:confirm(title: string, text: string?, cb)
	if not self.source then
		return false
	end
	local def = { title = title, text = text, fields = {} }
	if cb then
		ask(self.source, "xel:ui:dialog", def, function(values)
			XEL.thread(cb, type(values) == "table")
		end, 60)
		return
	end
	return type((await(function(resolve)
		ask(self.source, "xel:ui:dialog", def, resolve, 60)
	end))) == "table"
end

-- A bar that fills: player:progress({label="Searching", ms=4000}). True when it
-- reached the end, false when cancelled or when their game said "done" too early.
-- `stop`, a function: looked at five times a second, and the bar goes at once when
-- it gives true (they moved, they were hit).
function Player:progress(def)
	if not self.source then
		return false
	end
	local began, source = now(), self.source
	local done = await(function(resolve)
		local id = ask(source, "xel:ui:progress", { label = def.label, ms = def.ms, cancel = def.cancel ~= false }, resolve, def.ms / 1000 + 5)
		if type(def.stop) == "function" then
			local watch
			watch = set_interval(200, function()
				local a = asked[id]
				if not a then
					clear_timer(watch)
				elseif def.stop() then
					clear_timer(watch)
					asked[id] = nil
					net.emit(source, "xel:ui:close", id)
					a.resolve(false)
				end
			end)
		end
	end)
	return done == true and now() - began >= def.ms / 1000 * 0.95
end

---------------------------------------------------------------------------
-- Server: telling the core about things
---------------------------------------------------------------------------

local registrations = {}

local function enroll(r)
	local args = { n = r.args.n, r.args[1], settled(r.args[2]) }
	send(r.method, function(_, reason)
		if reason then
			report(`{r.method} {tostring(r.args[1])}: {tostring(reason)}`)
		end
	end, nil, args)
end

local function register(method: string, ...)
	local r = { method = method, args = table.pack(...) }
	table.insert(registrations, r)
	if XEL.isReady then
		enroll(r)
	end
end

-- XEL.registerItem("lockpick", {label="Lockpick", weight=120, description="..."})
-- Here and below, a text may also be a function that returns it: called once the
-- server's language is known (XEL.language()).
function XEL.registerItem(name: string, def)
	register("registry.item", name, def)
end
function XEL.registerJob(name: string, def)
	register("registry.job", name, def)
end
function XEL.registerGang(name: string, def)
	register("registry.gang", name, def)
end

-- XEL.registerUsableItem("bandage", function(player, item) ... end)
local usable = {}
function XEL.registerUsableItem(name: string, fn)
	usable[name] = fn
	register("registry.usable", name)
end

-- A kind of place admins can put on the map with /place, and what happens
-- when a player presses the key there.
-- XEL.registerPlaceType("bank", {label="Bank", prompt="Open the bank", radius=2}, function(player, place) ... end)
-- Also: blip=false keeps it off the map; hidden=true makes it a point scripts look up
-- (no prompt); quiet=true: someone may stand there, but no key (your own client offers one);
-- fields={stock="which catalogue"} tells admins what /place set can change.
local places = {}
function XEL.registerPlaceType(type_: string, def, fn)
	places[type_] = fn
	register("place.type", type_, def)
end
-- def = {type="bank", name="central", label="Central bank", x=, y=, z=, heading=, data={...}}
function XEL.addPlace(def, cb)
	return call("place.add", def, cb)
end
function XEL.removePlace(id, cb)
	return call("place.remove", id, cb)
end
function XEL.getPlaces(type_: string?, cb)
	return call("place.list", type_, cb)
end
-- The person standing at a place raises their hands ("hands_up"), cowers ("cower") or stands again ("stand" or nil),
-- in every player's game that can (the platform after build 196). The `placeAimed` event says someone points a gun at them.
function XEL.placePose(id: number, act: string?, cb)
	return call("place.pose", id, act, cb)
end

-- An action of a job, declared once and shown by both front ends (Config.interaction): the game's own targeting
-- where the platform has it, and the job menu (Config.keys.jobmenu, F6 unless changed). For the jobs it names or the
-- job types, on duty, from `grade` (or everyone = true: every character, whatever the job, grade or duty, and the
-- line is in the actions menu, Config.keys.actions, F5, instead of the job menu):
-- XEL.registerAction("cuff", {label="Handcuff", types={"law"}, target="player", reach=3}, function(player, target) ... end)
-- target: "player" (`target` is that player: the one looked at, or in the job menu the nearest within `reach`),
-- "self" (nothing, the default; job menu only), "zone" (zone={x, y, z, radius}), "car" (car=id, or every car),
-- "npc" (npc=id) or "model" (model="hex"): for those three `target` is {kind, car?, npc?, model?, x, y, z}, and the
-- game's targeting alone shows them. Run the same checks as your command does: a front end is a shortcut, not a
-- permission. nearest = false: in the job menu a "player" action gets no `target` and fn picks someone itself.
-- Also: description, icon, order (smaller first, 100 unless given).
local job_actions = {}
function XEL.registerAction(name: string, def, fn)
	job_actions[name] = fn
	register("action.register", name, def)
end

-- Takes an action of this resource away from both front ends, such as one on a thing that is gone.
function XEL.removeAction(name: string)
	job_actions[name] = nil
	for i = #registrations, 1, -1 do
		local r = registrations[i]
		if r.method == "action.register" and r.args[1] == name then
			table.remove(registrations, i)
		end
	end
	if XEL.isReady then
		send("action.remove", function() end, nil, { n = 1, name })
	end
end

-- The same with target = true (the nearest player) or nothing: what came before XEL.registerAction.
function XEL.registerJobAction(name: string, def, fn)
	local copy = type(def) == "table" and table.clone(def) or def
	if type(copy) == "table" then
		copy.target = if def.target == true then "player" elseif def.target then def.target else "self"
	end
	XEL.registerAction(name, copy, fn)
end

-- XEL.registerCallback("getOffers", function(player, ...) return ... end)
-- Answers XEL.callback("getOffers", ...) from a player's game. `player` is always a
-- loaded character. Check every other argument: it comes from the player.
local callbacks = {}
function XEL.registerCallback(name: string, fn)
	callbacks[name] = fn
end

net.on("xel:cb:" .. resource, function(source, id, name, ...)
	if type(id) ~= "string" or #id > 40 or type(name) ~= "string" then
		return
	end
	local reply = "xel:cbr:" .. resource
	local fn, who = callbacks[name], online[source]
	if not fn then
		return net.emit(source, reply, id, false, "unknown callback")
	end
	if not who then
		return net.emit(source, reply, id, false, "not loaded")
	end
	XEL.thread(function(...)
		local result = table.pack(pcall(fn, who, ...))
		if result[1] then
			net.emit(source, reply, id, true, table.unpack(result, 2, result.n))
		else
			report(name .. ": " .. tostring(result[2]))
			net.emit(source, reply, id, false, "failed")
		end
	end, ...)
end)

-- True the first time, then false until `seconds` have passed. For anything a
-- player could repeat: if not XEL.cooldown(player.source, "rob", 60) then return end
local cooldowns = {}
function XEL.cooldown(source: number, key: string, seconds: number): boolean
	local mine = cooldowns[source]
	if not mine then
		mine = {}
		cooldowns[source] = mine
	end
	local t = now()
	if mine[key] and t < mine[key] then
		return false
	end
	mine[key] = t + seconds
	return true
end

-- Runs `fn` unless something with the same key is already under way: a second click doesn't pay twice, two people don't
-- take the same thing. False when it was. `fn` may wait, and the key is let go of even if it fails. A key is this
-- resource's own: if not XEL.once("pay:" .. player.citizenid, function() ... end) then ... end
local under_way = {}
function XEL.once(key: any, fn): boolean
	if under_way[key] then
		return false
	end
	under_way[key] = true
	local ok, reason = pcall(fn)
	under_way[key] = nil
	if not ok then
		error(reason, 0)
	end
	return true
end

---------------------------------------------------------------------------
-- Server: commands with checked arguments
---------------------------------------------------------------------------

-- A connected character by "12", "#12", a citizen id, or the start of a name.
function XEL.findPlayer(text: string)
	if #text > 60 then
		return nil
	end
	local wanted = text:lower()
	local id = tonumber((text:gsub("^#", "")))
	if id then
		return online[id]
	end
	local by_citizen = XEL.getPlayerByCitizenId(text:upper())
	if by_citizen then
		return by_citizen
	end
	local found
	for _, p in XEL.getPlayers() do
		if p.fullname:lower():sub(1, #wanted) == wanted then
			if found then
				return nil
			end
			found = p
		end
	end
	return found
end

-- What each command of this resource asks for, told to every resource: a chat offers
-- people only the commands they may use (xel_chat does).
local asks = {}
local function announce(name: string)
	emit("xel:command", name, asks[name].permission or false, asks[name].group or false)
end
on("xel:commands", function()
	for name in asks do
		announce(name)
	end
end)

-- A line in the dev menu (/dev, the resource xel_dev) that runs fn(player): to try a script out while it is being made.
-- Only who may open that menu sees it, and where xel_dev doesn't run it is nowhere.
--     XEL.registerTest("Pay me 100", "Through the same function as the shop", function(player) ... end)
local tests = {}
local function offer_tests()
	local list = {}
	for i, t in tests do
		list[i] = { label = t.label, about = t.about }
	end
	call_resource("xel_dev", "tests", resource, list)
end
function XEL.registerTest(label: string, about: any, fn: any?)
	if type(about) == "function" then
		about, fn = nil, about
	end
	table.insert(tests, { label = tostring(label), about = about and tostring(about) or nil, fn = fn })
	if #tests == 1 then
		provide("xelTest", function(source, i)
			local t, p = tests[i], XEL.getPlayer(source)
			if not t or not p or type(t.fn) ~= "function" then
				return false
			end
			XEL.thread(function()
				local ok, why = pcall(t.fn, p)
				if not ok then
					report(why)
				end
				emit("xel:dev:done", resource, source, t.label, ok, not ok and tostring(why) or nil)
			end)
			return true
		end)
		on("xel:dev:hello", offer_tests)
	end
	if #tests == 1 then
		set_timeout(0, offer_tests)
	end
end

-- What a command gets as its first argument.
local function context(source: number)
	local c = { source = source, player = online[source], isConsole = source == 0 }
	function c.reply(text: string)
		if source == 0 then
			print(text)
		else
			net.emit(source, "chat:add", { kind = "system", text = text })
		end
	end
	return c
end

local TYPE_HELP = {
	player = "player number, citizen id or name, or me",
	int = "a whole number",
	number = "a number",
	string = "one word",
	text = "text",
}

--[[
XEL.registerCommand("setjob", {
	help = "Give someone a job",
	permission = "command.setjob",   -- or group = "admin"; leave both out for everyone
	args = {
		{ name = "player", type = "player" },
		{ name = "job", type = "string" },
		{ name = "grade", type = "int", min = 0, optional = true },
	},
}, function(ctx, args) ... end)
Types: player, int, number, string, text (the rest of the line; max is in bytes, 500 unless given).
]]
function XEL.registerCommand(name: string, def, fn)
	local args = def.args or {}
	local parts, details = { "/" .. name }, {}
	for _, a in args do
		table.insert(parts, a.optional and `[{a.name}]` or `<{a.name}>`)
		table.insert(details, a.name .. ": " .. (a.help or TYPE_HELP[a.type] or a.type))
	end
	local usage = table.concat(parts, " ")
	local limited = def.permission ~= nil or def.group ~= nil

	local function run(source, words, raw)
		local ctx = context(source)
		local who = ctx.player
		if source ~= 0 then
			emit("xel:command", source, name) -- its name only: what follows may be private
			local allowed = not limited
				or is_admin(source)
				or (who ~= nil and def.permission ~= nil and who:can(def.permission))
				or (who ~= nil and def.group ~= nil and who:isAtLeast(def.group))
			if not allowed then
				return ctx.reply(`You are not allowed to use /{name}.`)
			end
			if not who and not def.allowUnloaded then
				return ctx.reply("Choose a character first.")
			end
		elseif def.playersOnly then
			return ctx.reply(`/{name} is for players.`)
		end
		local out = {}
		for i, a in args do
			local word = words[i]
			if a.type == "text" and word then
				word = table.concat(words, " ", i)
			end
			if word and #word > (a.max and a.type == "text" and a.max or 500) then
				return ctx.reply(`{a.name} is too long.`)
			end
			if word == nil then
				if not a.optional then
					return ctx.reply("Usage: " .. usage)
				end
			elseif a.type == "player" then
				local target = if word == "me" then who else XEL.findPlayer(word)
				if not target then
					return ctx.reply(`No single player matches "{word}".`)
				end
				out[a.name] = target
			elseif a.type == "int" or a.type == "number" then
				local n = if a.type == "int" then XEL.int(word, a.min, a.max) else tonumber(word)
				if not n or n ~= n or (a.min and n < a.min) or (a.max and n > a.max) then
					local kind = a.type == "int" and "a whole number" or "a number"
					local from = a.min and ` from {a.min}` or ""
					local to = a.max and ` up to {a.max}` or ""
					return ctx.reply(`{a.name} must be {kind}{from}{to}.`)
				end
				out[a.name] = n
			else
				out[a.name] = word
			end
		end
		XEL.thread(fn, ctx, out, raw)
	end

	local function declare()
		local help = settled({ help = def.help }).help
		register_command(name, run, { help = help or "", usage = usage, details = details })
	end
	declare()
	asks[name] = { permission = def.permission, group = def.group }
	announce(name)
	if type(def.help) == "function" and not XEL.isReady then
		XEL.on("ready", declare)
	end
end

---------------------------------------------------------------------------
-- Server: shared accounts (a company's, a gang's) and vehicles
---------------------------------------------------------------------------

XEL.society = {}
function XEL.society.balance(name: string, cb)
	return call("society.balance", name, cb)
end
function XEL.society.add(name: string, amount: number, reason: string?, cb)
	return call("society.add", name, amount, reason, cb)
end
function XEL.society.remove(name: string, amount: number, reason: string?, cb)
	return call("society.remove", name, amount, reason, cb)
end
-- Between a character and a shared account, all or nothing.
function XEL.society.deposit(name: string, who, account: string, amount: number, reason: string?, cb)
	return call("society.deposit", name, who.citizenid, account, amount, reason, cb)
end
function XEL.society.withdraw(name: string, who, account: string, amount: number, reason: string?, cb)
	return call("society.withdraw", name, who.citizenid, account, amount, reason, cb)
end
function XEL.society.history(name: string, limit: number?, cb)
	return call("society.history", name, limit, cb)
end
-- Everyone in a job, connected or not: {{citizenid, fullname, grade, online}}.
function XEL.society.members(job: string, cb)
	return call("job.members", job, cb)
end

XEL.vehicles = {}
function XEL.vehicles.get(id: number, cb)
	return call("vehicle.get", id, cb)
end
function XEL.vehicles.byPlate(plate: string, cb)
	return call("vehicle.byPlate", plate, cb)
end
-- Brings a stored vehicle out near the player. options = {at={x=,y=,z=}, heading=90}
function XEL.vehicles.takeOut(who, id: number, options, cb)
	return call("vehicle.takeOut", who.source, id, options, cb)
end
-- Puts a vehicle away in a garage. At the wheel: the one they drive, with everyone in it
-- put down beside it. On foot: the empty one with this id, near them.
function XEL.vehicles.store(who, garage: string, id: number?, cb)
	return call("vehicle.store", who.source, garage, id, cb)
end
-- Brings in one that is out, wherever it stands.
function XEL.vehicles.recall(id: number, garage: string?, cb)
	return call("vehicle.recall", id, garage, cb)
end
function XEL.vehicles.impound(id: number, fee: number?, reason: string?, cb)
	return call("vehicle.impound", id, fee, reason, cb)
end
function XEL.vehicles.release(id: number, garage: string?, cb)
	return call("vehicle.release", id, garage, cb)
end
function XEL.vehicles.transfer(id: number, to, cb)
	return call("vehicle.transfer", id, type(to) == "table" and to.citizenid or to, cb)
end
function XEL.vehicles.delete(id: number, cb)
	return call("vehicle.delete", id, cb)
end

---------------------------------------------------------------------------
-- Server: zones, by where the server has everyone
---------------------------------------------------------------------------

-- Someone in a world of their own, as while they make a character, is in no zone.
function position_of(p)
	local who = p.source and player(p.source)
	return who and who.zone == 0 and who.pos or nil
end

function people_now()
	if not XEL.isReady then
		return nil -- the core is starting again: it says in a moment who is there
	end
	local list = {}
	for source, p in online do
		local at = position_of(p)
		if at then
			list[source] = { who = p, at = at }
		end
	end
	return list
end

-- Who is in it now, as player objects.
function Zone:players()
	local list = {}
	for _, p in XEL.getPlayers() do
		if self:contains(p) then
			table.insert(list, p)
		end
	end
	return list
end

local function reshape(zone, shape)
	local made = type(shape) == "table" and XEL.zones[shape.kind](shape)
	if named_zones[zone] then
		shape_as(zone, made or nil)
	end
end

local function read_zone(zone)
	send("zone.get", function(shape, reason)
		if not reason then
			reshape(zone, shape)
		end
	end, nil, { n = 1, zone.name })
end

-- XEL.zones.named("harbour", {onEnter=..., onLeave=...}): the zone staff drew under that name with /zone. It follows what
-- they change, and is nowhere (zone.kind is nil) until there is one.
function XEL.zones.named(name: string, def)
	local zone = new_zone(def or {}, string.lower(name))
	named_zones[zone] = true
	if XEL.isReady then
		read_zone(zone)
	end
	return zone
end

-- The names of all the zones staff drew. Waits.
function XEL.zones.names(cb)
	return call("zone.names", cb)
end

on("xel:zoneChanged", function(name, shape)
	for zone in named_zones do
		if zone.name == name then
			reshape(zone, shape)
		end
	end
end)
XEL.on("ready", function()
	for zone in named_zones do
		read_zone(zone)
	end
end)

---------------------------------------------------------------------------
-- Server: keeping up with the core
---------------------------------------------------------------------------

local function apply(source: number, data)
	local live = online[source]
	if live and live.citizenid == data.citizenid then
		for k, v in data do
			live[k] = v
		end
		return live, false
	end
	live = wrap(data)
	online[source] = live
	stamps[source] = nil
	return live, true
end

on("xel:sync:" .. resource, function(_, list, shared)
	XEL.shared = shared
	local first = not XEL.isReady
	XEL.isReady = true
	if first then
		for _, r in registrations do
			enroll(r)
		end
		fire("ready")
	end
	for _, data in list do
		local p, new = apply(data.source, data)
		if new then
			fire("playerLoaded", p)
		end
	end
end)

-- The core (re)started: what it knew of us is gone, so say it all again.
on("xel:ready", function()
	XEL.isReady = false
	table.clear(online)
	table.clear(stamps)
	emit("xel:hello", resource, RELEASE)
end)

on("xel:sharedUpdated", function(key, value)
	XEL.shared[key] = value
end)

on("xel:playerLoaded", function(source, data)
	local p, new = apply(source, data)
	if new then
		fire("playerLoaded", p)
	end
end)

on("xel:playerUpdated", function(source, key, value, number)
	local p = online[source]
	if p then
		local mine = stamps[source]
		local newer = mine and mine[key]
		if not newer or type(number) ~= "number" or number >= newer then
			p[key] = value
			if newer then
				mine[key] = nil
			end
		end
		fire("playerUpdated", p, key, value)
	end
end)

on("xel:playerUnloaded", function(source, _, reason)
	local p = online[source]
	online[source] = nil
	stamps[source] = nil
	drop_questions(source)
	if p then
		p.source = nil
		fire("playerUnloaded", p, reason, source)
	end
end)

-- Events about a player: the handler gets the player object first.
for event, name in
	{
		["xel:moneyChanged"] = "moneyChanged",
		["xel:jobChanged"] = "jobChanged",
		["xel:gangChanged"] = "gangChanged",
		["xel:playerDown"] = "playerDown",
		["xel:playerRevived"] = "playerRevived",
		["xel:vehicleEntered"] = "vehicleEntered",
		["xel:vehicleLeft"] = "vehicleLeft",
		["xel:vehicleStored"] = "vehicleStored",
		["xel:weaponBlocked"] = "weaponBlocked",
	}
do
	on(event, function(source, ...)
		local p = online[source]
		if p then
			fire(name, p, ...)
		end
	end)
end

on("xel:itemUsed", function(source, item)
	local p = online[source]
	if p then
		if usable[item.name] then
			XEL.thread(usable[item.name], p, item)
		end
		fire("itemUsed", p, item)
	end
end)

on("xel:placeUsed", function(source, place)
	local p = online[source]
	if p then
		if places[place.type] then
			follow({ source = source, menus = {}, left = 0, at = 0, place = place }, places[place.type], p, place)
		end
		fire("placeUsed", p, place)
	end
end)

-- Their game says they point something at the person of a place: a hint, checked for distance and an armed hand only.
on("xel:placeAimed", function(source, place)
	local p = online[source]
	if p then
		fire("placeAimed", p, place)
	end
end)

-- Chosen in the job menu or the game's targeting. The core found the target, a player's number or the thing as
-- the server sees it; a player may have gone since. `from`: the list it was chosen in, to go back to.
on("xel:jobAction", function(source, owner, name, target, from)
	local p = online[source]
	local fn = owner == resource and type(name) == "string" and job_actions[name]
	if not p or not fn then
		return
	end
	local who = nil
	if type(target) == "number" then
		who = online[target]
		if not who then
			return
		end
	elseif type(target) == "table" then
		who = table.clone(target)
	end
	local up = type(from) == "string" and function()
		emit("xel:actionBack", source, from, `{owner}/{name}`, target)
	end or nil
	follow({ source = source, menus = {}, left = 0, at = 0, up = up }, fn, p, who)
end)

on("player_left", function(p)
	cooldowns[p.id] = nil
	drop_questions(p.id)
end)
-- Someone coming back before their old connection timed out has the same number.
on("player_joined", function(p)
	cooldowns[p.id] = nil
	drop_questions(p.id)
end)

-- Answers that never came: the core stopped, a page never opened.
set_interval(1000, function()
	local t = now()
	local late = {}
	for _, list in { pending, asked } do
		for id, p in list do
			if t > p.till then
				late[id] = p
			end
		end
	end
	for id, p in late do
		if asked[id] and p.kind ~= "unseen" then
			net.emit(p.source, "xel:ui:close", id)
		end
		pending[id], asked[id] = nil, nil
		p.resolve(nil, "timeout")
	end
end)

on("resource_started", function()
	emit("xel:hello", resource, RELEASE)
	set_timeout(500, function() -- the core has said who plays by then
		net.emit(-1, `xel:client:again:{resource}`) -- see XEL.onStart, on the client
	end)
end)
on("xel:dev:hello", function()
	emit("xel:dev:here", resource) -- the dev menu (xel_dev) asks who uses this file
end)
