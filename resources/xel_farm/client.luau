-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Shows what the server says: the work in hand on XEL's own HUD, the points on the map and on the ground, XEL's own prompt
-- at the one where they stand, the gesture. What goes back is that the key was pressed, and nothing else that counts.

local can_map = type(map) == "table" and type(map.marks) == "function"
local can_mark = type(marker) == "table" and type(marker.set) == "function" and type(marker.clear) == "function"
local can_label = type(label) == "table" and type(label.set) == "function" and type(label.clear) == "function"
local can_anim = type(anim) == "table" and type(anim.play) == "function"
local core = type(call) == "function"

local state, till = nil, nil -- the work in hand, and when it is late
local plan = nil -- for staff: the points of a job, {{x, y, z, label}}
local placing = nil -- for staff: what the key puts down here
local GROUND, NAMES, MAP = 12, 12, 20 -- what is drawn at once, the nearest ones

local function position()
	local self = me()
	local p = self and player(self.id)
	return p and p.pos, p and p.heading
end

local function away(spot, at): number
	local dx, dy, dz = spot[1] - at.x, spot[2] - at.y, spot[3] - at.z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function cut(text: string, most: number): string
	local stop = utf8.offset(text, most + 1)
	return stop and text:sub(1, stop - 1) or text
end

---------------------------------------------------------------------------
-- Marks
---------------------------------------------------------------------------

local drawn, named = {}, {} -- ids of the marks on the ground and of the names over them (the platform's)
local on_map = ""
local paged = false -- xel_core's page has our names

-- The mark at a point: what the job or the step says, else as at the server's places (xel_core's `markers`).
-- nil for none.
local SIZES = { small = 0.6, normal = 1, large = 1.8 } -- as xel_core's places: times the server's size
local function mark_of(s, own)
	local usual = type(XEL.shared.config.markers) == "table" and XEL.shared.config.markers or {}
	own = type(own) == "table" and own or {}
	local kind = own.kind or (usual.enabled == false and "none") or usual.kind or "cylinder"
	if kind == "none" then
		return nil
	end
	-- A point is where someone stood: the ground is a metre lower.
	return {
		x = s[1], y = s[2], z = s[3] - 0.95, kind = kind, colour = own.colour or usual.colour or "blue",
		scale = math.clamp((tonumber(usual.scale) or 0.3) * (SIZES[own.size] or 1), 0.1, 10),
	}
end

local car_at = nil -- where the work vehicle is, as the server says: only the crew hears it

local function draw_map(list, title: string)
	local car = state and car_at
	local key = (car and `car {car.x},{car.y}|` or "") .. title
	for i = 1, math.min(#list, MAP) do
		local s = list[i].spot
		key ..= `|{s[1]},{s[2]},{i == 1 and state ~= nil},{s[4]}`
	end
	if key == on_map or not can_map then
		return
	end
	on_map = key
	local function marks(kind: string, first: string)
		local out = {}
		for i = 1, math.min(#list, MAP) do
			local s = list[i].spot
			out[i] = { x = s[1], y = s[2], z = s[3], kind = if i == 1 and state then first else kind, label = cut(s[4] or title, 32) }
		end
		if car then
			table.insert(out, 1, { x = car.x, y = car.y, z = car.z, kind = "place", icon = "blip_car", label = cut(state.carLabel or title, 32) })
		end
		return out
	end
	-- The nearest has a beam one sees from far. The map takes fewer marks when other resources have theirs.
	if not pcall(map.marks, marks("place", "next")) then
		local few = marks("after", "next")
		for i = #few, 5, -1 do
			few[i] = nil
		end
		if car then
			few[1].icon = nil -- a build that has no icons on the map: a plain mark, with its name
		end
		pcall(map.marks, few)
	end
end

local function draw()
	local at = position()
	local list = plan or (state and state.spots) or {}
	local near = {}
	for _, s in at and list or {} do
		table.insert(near, { spot = s, d = away(s, at) })
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	draw_map(near, state and state.text or "")
	local ground, names, words = {}, {}, {}
	-- One mark and one name a spot: points within half a metre of the first of a spot are one, their names put together.
	-- Measured, not rounded to a grid: two points a hand apart on either side of a line of it were two marks.
	local spots = {}
	for _, n in near do
		local s = n.spot
		local one = nil
		for _, o in spots do
			local f = o.points[1]
			if math.abs(f[1] - s[1]) < 0.5 and math.abs(f[2] - s[2]) < 0.5 and math.abs(f[3] - s[3]) < 0.5 then
				one = o
				break
			end
		end
		if not one then
			one = { points = {}, d = n.d, texts = {}, own = true }
			table.insert(spots, one)
		end
		table.insert(one.points, s)
		-- false: a place of the map stands there with its own mark (the start of the job, a bank): none of ours on top,
		-- whichever of the points of that spot is the nearest.
		one.own = one.own and s[5] ~= false
		local text = s[4] or (state and state.text)
		if text and not table.find(one.texts, text) then
			table.insert(one.texts, text)
		end
	end
	for i, one in spots do
		-- Named after the lowest of its points: the same id however the player walks round it.
		local low = one.points[1]
		for _, p in one.points do
			if p[1] < low[1] or (p[1] == low[1] and (p[2] < low[2] or (p[2] == low[2] and p[3] < low[3]))) then
				low = p
			end
		end
		local id = `{math.round(low[1] * 2) / 2},{math.round(low[2] * 2) / 2},{math.round(low[3] * 2) / 2}`
		local s = one.points[1]
		local spot = can_mark and one.own and i <= GROUND and one.d < 70 and mark_of(s, if plan then s[5] else state and state.mark)
		if spot and pcall(marker.set, id, spot) then
			ground[id] = true
		end
		if #one.texts > 0 and i <= NAMES and one.d < 45 then
			table.insert(words, { id = id, x = s[1], y = s[2], z = s[3] + 0.6, text = cut(table.concat(one.texts, " / "), 64), range = plan and 45 or 20 })
		end
	end
	-- The names in XEL's own hand, on its page; the platform's when the page can't.
	if core and (#words > 0 or paged) then
		paged = call("xel_core", "worldLabels", "xel_farm", #words > 0 and words or false) == true
	end
	for _, w in if paged or not can_label then {} else words do
		if pcall(label.set, w.id, { x = w.x, y = w.y, z = w.z, text = w.text, range = w.range }) then
			names[w.id] = true
		end
	end
	for id in drawn do
		if not ground[id] then
			marker.clear(id)
		end
	end
	for id in named do
		if not names[id] then
			label.clear(id)
		end
	end
	drawn, named = ground, names
end

set_interval(1000, function()
	if plan or state or next(drawn) or next(named) or paged or on_map ~= "" then
		draw()
	end
end)

---------------------------------------------------------------------------
-- The HUD and the prompt: xel_core's
---------------------------------------------------------------------------

local told = nil -- without the page, what was last said in a message of the platform

local function hud()
	if not core then
		return
	elseif not state then
		call("xel_core", "task", "xel_farm", false)
		told = nil
		return
	end
	local shown = call("xel_core", "task", "xel_farm", {
		title = state.title, text = state.text, note = state.note, done = state.done, count = state.count,
		seconds = till and math.max(0, till - now()) or nil,
	})
	if shown == false then
		local text = `{state.title}: {state.text}{state.count and ` {state.done}/{state.count}` or ""}`
		if text ~= told then
			told = text
			ui.notify(text, 6000)
		end
	end
end

set_interval(1000, function()
	if state then
		hud()
	end
end)

local asking = false
set_interval(100, function()
	if not core then
		return
	end
	local text = placing
	if not text and state and state.prompt then
		local at = position()
		local driving = state.carReach and type(car) == "table" and type(car.model) == "function" and car.model() ~= nil
		local reach = driving and state.carReach or state.reach
		for _, s in at and state.spots or {} do
			if away(s, at) <= reach then
				text = state.prompt
				break
			end
		end
	end
	if not text then
		if asking then
			asking = false
			call("xel_core", "prompt", "xel_farm", false)
		end
		return
	end
	asking = true
	if call("xel_core", "prompt", "xel_farm", text) ~= true then
		return
	elseif placing then
		local _, heading = position()
		net.emit("xel_farm:spot", heading)
	else
		net.emit("xel_farm:use")
	end
end)

-- The key that ends a row of points is the one that stops a bar.
on("tick", function()
	if not placing then
		return
	end
	local keys = XEL.shared.config.keys
	local key = keys and keys.cancel
	if type(key) == "string" and key ~= "" and input.pressed(key) and not input.overlay_busy() then
		net.emit("xel_farm:spot", "next")
	end
end)

net.on("xel_farm:carAt", function(at)
	car_at = type(at) == "table" and type(at.x) == "number" and at or nil
	draw()
end)

net.on("xel_farm:state", function(s)
	state = type(s) == "table" and s or nil
	if not state or not state.car then
		car_at = nil
	end
	if state then
		state.spots = type(state.spots) == "table" and state.spots or {}
	end
	till = state and type(state.seconds) == "number" and now() + state.seconds or nil
	hud()
	draw()
end)

-- For staff: the points of the job they are at, and the key that puts one down.
net.on("xel_farm:plan", function(list)
	plan = type(list) == "table" and list or nil
	draw()
end)
net.on("xel_farm:placing", function(text)
	placing = type(text) == "string" and text or nil
end)

---------------------------------------------------------------------------
-- The body: gestures and clothes
---------------------------------------------------------------------------

net.on("xel_farm:gesture", function(dict, clip, ms, prop)
	if not can_anim then
		return
	elseif type(dict) ~= "string" then
		anim.stop()
		return
	end
	local hold = type(prop) == "string" and { model = prop, bone = 371 } or nil -- the right hand
	if not pcall(anim.play, dict, clip, { mode = "loop", duration = ms, prop = hold }) and hold then
		pcall(anim.play, dict, clip, { mode = "loop", duration = ms })
	end
end)

local can_dress = type(skin) == "table" and type(skin.outfit) == "function"
local before, uniform = nil, nil -- their own clothes, and those of the work

local function dress(look): boolean
	local called, ok = pcall(skin.outfit, { items = look.items, variants = look.variants, replace = true })
	return called and ok == true
end

-- The clothes shop puts theirs on again and again: it waits while they are in those of the work.
local function lend(on_: boolean)
	if core then
		call("xel_clothing", "lend", on_)
	end
end

net.on("xel_farm:outfit", function(look)
	if can_dress and type(look) == "table" and type(look.items) == "table" then
		before = before or skin.outfit()
		look.variants = type(look.variants) == "table" and look.variants or {}
		if before then
			uniform = look
			lend(true)
			dress(look)
		end
	end
end)

set_interval(1000, function()
	if uniform and state then
		lend(true)
		local on_, asked = skin.outfit_done()
		if asked == 0 or on_ < asked then
			dress(uniform) -- after a death, or a hiccup of the game
		end
	elseif before and not state then
		if dress(before) then
			before, uniform = nil, nil
			lend(false)
		end
	end
end)

-- What someone of the staff is wearing, for a job.
net.on("xel_farm:wearing", function()
	net.emit("xel_farm:worn", can_dress and skin.outfit() or false)
end)

---------------------------------------------------------------------------

-- The state of the work vehicle, when it got worse.
local body = 1
set_interval(1000, function()
	if not state or not state.car then
		body = 1
	elseif type(car) == "table" and type(car.health) == "function" then
		local h = car.health()
		if h and h.body < body - 0.01 then
			body = h.body
			net.emit("xel_farm:car", body)
		end
	end
end)

XEL.on("playerUnloaded", function()
	state, plan, placing = nil, nil, nil
	hud()
	draw()
end)

XEL.onStart(function()
	net.emit("xel_farm:hello")
end)
