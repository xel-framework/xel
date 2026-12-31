-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The furniture of properties in this game: what stands in them, what is out of sight, and the piece in one's hands while one
-- decorates. What is chosen here is only asked for: the server looks at the right, the price and the place.

local can = type(props) == "table" and type(props.create) == "function" and type(props.update) == "function"
	and type(world) == "table" and type(world.hide) == "function" and type(world.unhide) == "function" and type(world.parts) == "function"

local NEAR = 2.2 -- metres: the pieces one may choose
local FAR = 3.2 -- metres: how far ahead one holds a piece
local FEET = 0.95 -- metres: a person's place is that far above the floor
local STEP, TURN = 5, 90 -- degrees: a tap, and each second while held
local LIFT = 0.6 -- metres a second

local stands = {} -- id of the property -> {pieces, gone, props = {[n] = {id, look}}, hidden = {[n] = true}}
local work = nil -- {id, title, note, prompt, things}: what one decorates
local held = nil -- {list, at, n?, turn, lift, prop?, model?, pose?, waiting?}
local pointed = nil -- the piece the key is for: {n} or {m, x, y, z, on}
Decorating = false -- the points of a property wait meanwhile (client.luau)

local function myself()
	local self = me()
	return self and player(self.id)
end

---------------------------------------------------------------------------
-- What stands there
---------------------------------------------------------------------------

local function settle(id: number)
	local s = stands[id]
	local want = {}
	for _, p in s.pieces do
		if not (held and held.n == p.n and work and work.id == id) then
			want[p.n] = p
		end
	end
	for n, there in s.props do
		local p = want[n]
		if p and there.look == `{p.m} {p.x} {p.y} {p.z} {p.h}` then
			want[n] = nil
		else
			props.remove(there.id)
			s.props[n] = nil
		end
	end
	for n, p in want do
		local ok, made, why = pcall(props.create, { model = p.m, kind = "object", x = p.x, y = p.y, z = p.z, rz = p.h })
		if ok and made then
			s.props[n] = { id = made, look = `{p.m} {p.x} {p.y} {p.z} {p.h}` }
		else
			print(`piece {n} of property {id} isn't there: {tostring(if ok then why else made)}`)
		end
	end
	local out = {}
	for _, g in s.gone do
		out[g.n] = true
		if not s.hidden[g.n] then
			local ok, done, why = pcall(world.hide, `{id}:{g.n}`, { model = g.m, x = g.x, y = g.y, z = g.z, radius = 0.1 })
			s.hidden[g.n] = ok and done == true or nil
			if not s.hidden[g.n] then
				print(`property {id}: {g.m} stays in sight: {tostring(if ok then why else done)}`)
			end
		end
	end
	for n in s.hidden do
		if not out[n] then
			world.unhide(`{id}:{n}`)
			s.hidden[n] = nil
		end
	end
end

net.on("xel_housing:decor", function(id, d)
	if not can or type(id) ~= "number" then
		return
	end
	local s = stands[id] or { pieces = {}, gone = {}, props = {}, hidden = {} }
	stands[id] = s
	s.pieces, s.gone = type(d) == "table" and d.pieces or {}, type(d) == "table" and d.gone or {}
	settle(id)
	if type(d) ~= "table" then
		stands[id] = nil
	end
end)

---------------------------------------------------------------------------
-- Which one is meant
---------------------------------------------------------------------------

local SEATS = { sofa = true, chair = true, stool = true, bed = true } -- what is as high as their back stands beside them
local sizes = {}
local function size(model: string)
	if sizes[model] == nil then
		local ok, x0, y0, z0, x1, y1, z1 = false, nil, nil, nil, nil, nil, nil
		if type(props.dimensions) == "function" then
			ok, x0, y0, z0, x1, y1, z1 = pcall(props.dimensions, model)
		end
		if not ok or not z1 then
			return { low = 0, high = 1, thin = 0.3, wide = 0.6, x = 0, y = 0, hx = 0.3, hy = 0.3 } -- not known yet: asked again
		end
		sizes[model] = { low = z0, high = z1, thin = math.min(x1 - x0, y1 - y0) / 2, wide = math.max(x1 - x0, y1 - y0) / 2,
			x = (x0 + x1) / 2, y = (y0 + y1) / 2, hx = (x1 - x0) / 2, hy = (y1 - y0) / 2 } -- its middle, and half of its sides
	end
	return sizes[model]
end

local function flat(a, b): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

-- Which way they look: what is out of sight has no key.
local function looking(p): number
	local cam = type(camera) == "table" and type(camera.get) == "function" and camera.get() or nil
	return cam and cam.heading or p.heading or 0
end

-- The middle of a piece that was bought. The game gives that of its own things, not the point they were placed by.
local function middle(p)
	local z, a = size(p.m), math.rad(p.h)
	return {
		x = p.x + z.x * math.cos(a) - z.y * math.sin(a), y = p.y + z.x * math.sin(a) + z.y * math.cos(a), z = p.z + (z.low + z.high) / 2,
	}
end

-- The one nearest to a point just ahead of them, by its side rather than by its middle.
local function look_for(at, heading: number)
	local s = stands[work.id]
	local h = math.rad(heading)
	local ahead = { x = at.x - math.sin(h) * 0.9, y = at.y + math.cos(h) * 0.9 }
	local best, least = nil, 1.4
	local function try(model: string, p, found, turn: number?)
		local z = size(model)
		local half = (z.high - z.low) / 2
		local up = math.max(p.z - half - at.z, at.z - FEET - p.z - half, 0)
		local away = flat(p, ahead) - (z.thin + z.wide) / 2
		if turn then -- one that was bought: its sides are known
			local a, dx, dy = math.rad(turn), ahead.x - p.x, ahead.y - p.y
			local bx = math.max(math.abs(dx * math.cos(a) + dy * math.sin(a)) - z.hx, 0)
			local by = math.max(math.abs(dy * math.cos(a) - dx * math.sin(a)) - z.hy, 0)
			away = math.sqrt(bx * bx + by * by)
		end
		-- A rug is under everything else: it comes last.
		local far = math.max(away, 0) + up + flat(p, ahead) * 0.05 + (if half < 0.05 and z.thin > 0.3 then 0.6 else 0)
		if far < least then
			best, least = found, far
		end
	end
	local mine = {}
	for _, p in s and s.pieces or {} do
		local mid = middle(p)
		table.insert(mine, { m = p.m, x = mid.x, y = mid.y, z = mid.z })
		try(p.m, mid, { n = p.n, x = mid.x, y = mid.y, z = mid.z, text = p.t }, p.h)
	end
	local list = {}
	for _, part in world.parts(NEAR + 1, at) or {} do
		local word = part.x and Pieces_word(part.model)
		local free = word ~= nil
		for _, g in free and s and s.gone or {} do
			free = free and not (g.m == part.model and math.abs(g.z - part.z) < 0.05 and flat(g, part) < 0.05)
		end
		for _, p in free and mine or {} do
			free = free and not (p.m == part.model and math.abs(p.z - part.z) < 0.15 and flat(p, part) < 0.15)
		end
		if free then
			table.insert(list, part)
			try(part.model, part, { m = part.model, x = part.x, y = part.y, z = part.z, text = work.things[word] or word })
		end
	end
	if best and best.m then
		-- What stands on it would hang in the air. How it is turned isn't known: only what is near its middle is surely on it.
		local z = size(best.m)
		local half = (z.high - z.low) / 2
		local word = Pieces_word(best.m)
		best.on = {}
		for _, part in half > 0.1 and list or {} do -- not on a rug
			local it = size(part.model)
			local foot = part.z - (it.high - it.low) / 2
			local near, top = flat(part, best), best.z + half
			local within = foot > (if word == "storage" then best.z - half + 0.05 else best.z) and foot < top + 0.08 and near < z.thin + 0.05
			-- Further out, only at the very height of its top.
			if #best.on < 12 and it.wide < z.wide and (within or not SEATS[word :: any] and math.abs(foot - top) < 0.05 and near < z.wide) then
				table.insert(best.on, { m = part.model, x = part.x, y = part.y, z = part.z })
			end
		end
	end
	return best
end

---------------------------------------------------------------------------
-- In one's hands
---------------------------------------------------------------------------

-- Y too: the game would have them sit down on what is beside them.
local BUTTONS = { "up", "down", "left", "right", "a", "b", "y", "lb", "rb" }
-- What LB, RB, A and B do in the game: taking cover, the weapons, a jump, crouching. Seen in the game: hiding the buttons isn't always enough.
local ACTIONS = { "INPUT_COVER", "wheel", "attack", "jump", "INPUT_DUCK" }
local hiding, let_go = false, -10
-- Escape lets it go, and doesn't open the game's menu: the core sees to it, asked again at least every three seconds.
local function keep_escape(on_: boolean)
	if type(call) == "function" then
		pcall(call, "xel_core", "keepEscape", "xel_housing", on_)
	end
end
set_interval(1000, function()
	if hiding then
		keep_escape(true)
	end
end)
-- To the game a keyboard is a controller: the arrows, Enter and Backspace are its buttons, and it would use them too.
local function keep_keys(on_: boolean)
	if on_ == hiding then
		return
	end
	hiding = on_
	keep_escape(on_)
	if type(input.hide_pad) == "function" then
		for _, button in BUTTONS do
			input.hide_pad(button, on_)
		end
	end
	if type(input.block) == "function" then
		for _, action in ACTIONS do
			input.block(action, on_, "piece")
		end
	end
end

-- What put it down or let it go is still down: given back now, the game would take it for its own.
local function still_down(): boolean
	local pad = type(input.pad) == "function" and input.pad() or nil
	return input.down("enter") or input.down("backspace") or pad ~= nil and (pad.a == true or pad.b == true)
end

local function drop_preview()
	if held and held.prop then
		props.remove(held.prop)
		held.prop, held.model, held.pose = nil, nil, nil
	end
end

local function let()
	if held then
		drop_preview()
		local id = work and work.id
		held, let_go = nil, now()
		if id and stands[id] then
			settle(id)
		end
	end
end

local function hint()
	if type(call) ~= "function" then
		return
	elseif not work then
		return call("xel_core", "task", "xel_housing", false)
	end
	local piece = held and held.list[held.at]
	if piece then
		call("xel_core", "task", "xel_housing", {
			title = if piece.price then `{piece.label} ({piece.price})` else piece.label, text = work.keys, note = #held.list > 1 and work.more or nil,
		})
	else
		call("xel_core", "task", "xel_housing", { title = work.prompt, text = work.title, note = work.note })
	end
end

-- Where it would stand: where they look on the floor, no further than a wall.
local function pose_of(p, piece, z)
	local cam = type(camera) == "table" and type(camera.get) == "function" and camera.get() or nil
	local heading, floor, far = cam and cam.heading or p.heading or 0, p.pos.z - FEET, 2.2
	local h = math.rad(heading)
	local x, y = -math.sin(h), math.cos(h)
	if cam and cam.pitch < -3 then
		local d = (cam.z - floor) / math.tan(math.rad(-cam.pitch))
		local gx, gy = cam.x + x * d - p.pos.x, cam.y + y * d - p.pos.y
		local gone = math.sqrt(gx * gx + gy * gy)
		if gx * x + gy * y > 0 and gone > 0.3 then
			x, y, far = gx / gone, gy / gone, gone
		else
			far = 0.9
		end
	elseif cam then
		far = FAR
	end
	far = math.clamp(far, 0.9, FAR)
	local small = z.wide < 0.4 and z.high - z.low < 1.2
	-- How deep it is that way, as it is turned now.
	local along = math.rad(held.turn) - h
	local deep = math.abs(z.hx * math.sin(along)) + math.abs(z.hy * math.cos(along))
	local reach = far + (if piece.wall then 1.5 else deep)
	local hit
	-- What is big is stopped by what is low too: a counter, a table. What is small goes onto it.
	for _, up in piece.wall and { 0.4 } or small and { 0.4 } or { 0.4, -0.55 } do
		local from = { x = p.pos.x, y = p.pos.y, z = p.pos.z + up }
		local ok, one = pcall(world.raycast, from, { x = from.x + x * reach, y = from.y + y * reach, z = from.z })
		if ok and type(one) == "table" and one.x and (not hit or flat(one, p.pos) < flat(hit, p.pos)) then
			hit = one
		end
	end
	if piece.wall and hit and hit.normal and math.abs(hit.normal.z) < 0.3 then
		local n = hit.normal
		return { x = hit.x + n.x * 0.02, y = hit.y + n.y * 0.02, z = floor + 1.5 + held.lift, h = (math.deg(math.atan2(-n.x, n.y)) + held.turned) % 360 }
	end
	if hit then
		far = math.min(far, math.max(flat(hit, p.pos) - deep - 0.02, 0.4))
	end
	local at = { x = p.pos.x + x * far, y = p.pos.y + y * far }
	local ground = type(world.ground) == "function" and world.ground(at.x, at.y, p.pos.z + 0.3) or nil
	if ground and math.abs(ground - floor) < (if small then 1.2 else 0.35) then
		floor = ground
	end
	-- It turns about its middle, which isn't always the point it is placed by.
	local a = math.rad(held.turn)
	return {
		x = at.x - z.x * math.cos(a) + z.y * math.sin(a), y = at.y - z.x * math.sin(a) - z.y * math.cos(a),
		z = floor - z.low + held.lift, h = held.turn % 360,
	}
end

local since = {} -- key -> since when it is down
local function pushed(key: string, pad, step: number, each: number, dt: number): number
	local down = input.down(key) or (pad and pad[key] == true)
	if not down then
		since[key] = nil
		return 0
	elseif not since[key] then
		since[key] = now()
		return step
	end
	return now() - since[key] > 0.3 and each * dt or 0
end

local last = now()
on("tick", function()
	local t = now()
	local dt = math.min(t - last, 0.1)
	last = t
	if not held then
		if hiding and t - let_go > 0.35 and not (t - let_go < 5 and still_down()) then
			keep_keys(false)
		end
		return
	end
	keep_keys(true)
	local p = myself()
	if not p or not p.pos or held.waiting then
		return
	end
	local busy = type(input.overlay_busy) == "function" and input.overlay_busy()
	if not busy then
		local pad = type(input.pad) == "function" and input.pad() or nil
		local function hit(button: string, key: string): boolean
			return input.pressed(key) or (type(input.pad_pressed) == "function" and input.pad_pressed(button) == true)
		end
		local by = pushed("left", pad, STEP, TURN, dt) - pushed("right", pad, STEP, TURN, dt)
		held.turn, held.turned = held.turn + by, held.turned + by
		held.lift = held.lift + pushed("up", pad, 0.02, LIFT, dt) - pushed("down", pad, 0.02, LIFT, dt)
		held.lift = math.clamp(held.lift, if held.list[held.at].wall then -1.4 else 0, 2.2) -- it can't go under the floor: down is back on it
		local next_ = (if hit("rb", "pagedown") then 1 else 0) - (if hit("lb", "pageup") then 1 else 0)
		if next_ ~= 0 and #held.list > 1 then
			held.at = (held.at - 1 + next_) % #held.list + 1
			hint()
		end
		if t - held.since > 0.4 then -- the key that chose it in the menu is still down
			if hit("b", "backspace") or input.pressed("escape") then
				net.emit("xel_housing:put", false)
				let()
				return hint()
			elseif hit("a", "enter") and held.pose then
				held.waiting = t
				local o = held.pose
				return net.emit("xel_housing:put", { key = held.list[held.at].key, x = o.x, y = o.y, z = o.z, h = o.h })
			end
		end
	end
	local piece = held.list[held.at]
	local pose = pose_of(p, piece, size(piece.model))
	if held.model ~= piece.model then
		drop_preview()
		local ok, made = pcall(props.create, { model = piece.model, kind = "object", x = pose.x, y = pose.y, z = pose.z, rz = pose.h, collision = false, alpha = 200 })
		held.prop, held.model = ok and made or nil, piece.model
	elseif held.prop and held.pose then
		local b = held.pose
		if math.abs(b.x - pose.x) + math.abs(b.y - pose.y) + math.abs(b.z - pose.z) > 0.004 or math.abs(b.h - pose.h) > 0.2 then
			props.update(held.prop, { x = pose.x, y = pose.y, z = pose.z, rz = pose.h })
		else
			return
		end
	end
	held.pose = pose
end)

net.on("xel_housing:hold", function(h)
	if not can or not work or type(h) ~= "table" or type(h.list) ~= "table" or not h.list[h.at] then
		return net.emit("xel_housing:put", false)
	end
	let()
	local p = myself()
	local turn = math.floor((p and p.heading or 0) / STEP + 0.5) * STEP -- its front towards them, as most are made
	for _, piece in stands[work.id] and stands[work.id].pieces or {} do
		if piece.n == h.n then
			turn = piece.h
		end
	end
	held = { list = h.list, at = h.at, n = h.n, turn = turn, turned = 0, lift = 0, since = now() }
	if h.n and stands[work.id] then
		settle(work.id)
	end
	hint()
end)

-- true: it is down, or they let go. false: it was refused, and is still in their hands.
net.on("xel_housing:held", function(done)
	if done == true then
		let()
	elseif held then
		held.waiting = nil
	end
	hint()
end)

net.on("xel_housing:work", function(w)
	if type(w) ~= "table" or not can then
		let()
		if Decorating and type(call) == "function" then
			call("xel_core", "prompt", "xel_housing", false)
		end
		work, pointed, Decorating = nil, nil, false
	else
		work, Decorating = w, true
	end
	hint()
end)

---------------------------------------------------------------------------
-- The key
---------------------------------------------------------------------------

set_interval(400, function()
	local p = work and not held and myself()
	pointed = p and p.pos and look_for(p.pos, looking(p)) or nil
end)

set_interval(100, function()
	if not work then
		return
	elseif held then
		call("xel_core", "prompt", "xel_housing", false)
		if held.waiting and now() - held.waiting > 8 then
			held.waiting = nil -- no answer
		end
		return
	end
	if call("xel_core", "prompt", "xel_housing", pointed and pointed.text or work.prompt, nil, pointed) == true then
		net.emit("xel_housing:piece", pointed and { n = pointed.n, m = pointed.m, x = pointed.x, y = pointed.y, z = pointed.z, on = pointed.on } or nil)
	end
end)

set_interval(1000, function()
	if work then
		hint()
	end
end)
