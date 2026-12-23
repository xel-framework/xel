-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The zone a member of the staff draws or looks at (/zone), as walls one can see through. Scripts can't draw in the
-- world on the platform, so the page draws them over the picture, where the camera sees them: through whatever stands
-- in front as well. client/zones.luau puts marks on the ground where this can't be done.

Walls = {}

local EVERY = 1 / 30 -- the page hears of them this often at most
local NEAR = 0.2 -- metres ahead of the camera: what is nearer, or behind, is cut off
local WIDE, HIGH = 4, 1.2 -- half-heights from the middle: what is further is off any screen, and cut off too
local UNDER, OVER = 2, 4 -- metres, for a shape that has no height yet: as XEL.zones gives it
local AROUND, UP = 16, 6 -- the parts of a sphere

local walls, lines = {}, {} -- lists of corners, {x, y, z}: filled, and only their line
local on_page = false -- whether the page shows any
local sent, sent_at = "", -1

local function able(): boolean
	return Page.works == true and type(camera) == "table" and type(camera.get) == "function"
end

local function sphere(s)
	local function spot(i: number, j: number)
		local turn, rise = math.pi * 2 * i / AROUND, math.pi * (j / UP - 0.5)
		return { x = s.x + s.radius * math.cos(turn) * math.cos(rise), y = s.y + s.radius * math.sin(turn) * math.cos(rise), z = s.z + s.radius * math.sin(rise) }
	end
	for i = 1, AROUND do
		for j = 0, UP - 1 do
			table.insert(walls, { spot(i, j), spot(i + 1, j), spot(i + 1, j + 1), spot(i, j + 1) })
		end
	end
end

local function around(s)
	local points = s.points
	local low, high = math.huge, -math.huge
	for _, p in points do
		low, high = math.min(low, p.z or math.huge), math.max(high, p.z or -math.huge)
	end
	local bottom, top = s.bottom or low - UNDER, s.top or high + OVER
	local function up(p, z: number)
		return { x = p.x, y = p.y, z = z }
	end
	for i, p in points do
		-- Its last side is there once it has one: with two corners it would lie on the first.
		local after = points[i + 1] or (#points > 2 and points[1])
		if after then
			table.insert(walls, { up(p, bottom), up(after, bottom), up(after, top), up(p, top) })
			if p.z and after.z then
				table.insert(lines, { p, after }) -- where they stood
			end
		elseif #points == 1 then
			table.insert(lines, { up(p, bottom), up(p, top) })
		end
	end
end

-- Whether the page draws `shape` from now on (as the server sends it, or anything else for none).
function Walls.show(shape): boolean
	walls, lines = {}, {}
	if type(shape) == "table" and able() then
		if shape.radius then
			sphere(shape)
		elseif type(shape.points) == "table" then
			around(shape)
		end
	end
	return #walls + #lines > 0
end

-- What the camera has to be in front of, for a point as it sees it {right, up, ahead}: 0 or more is on the good side.
local EDGES = {
	function(p) return p[3] - NEAR end,
	function(p) return WIDE * p[3] - p[1] end,
	function(p) return WIDE * p[3] + p[1] end,
	function(p) return HIGH * p[3] - p[2] end,
	function(p) return HIGH * p[3] + p[2] end,
}

-- The part of `corners` the camera can see, as the page takes it: {x, y, x, y, ...} from the middle of the screen in
-- half-heights, right and up. nil when it sees none of it. `closed`: a face, not a line.
function Walls.seen(cam, corners, closed: boolean)
	local h, v = math.rad(cam.heading), math.rad(cam.pitch)
	local sh, ch, sv, cv = math.sin(h), math.cos(h), math.sin(v), math.cos(v)
	local scale = 1 / math.tan(math.rad(math.clamp(cam.fov or 50, 5, 130)) / 2)
	local list = {}
	for i, p in corners do
		local dx, dy, dz = p.x - cam.x, p.y - cam.y, p.z - cam.z
		list[i] = { (ch * dx + sh * dy) * scale, (sh * sv * dx - ch * sv * dy + cv * dz) * scale, -sh * cv * dx + ch * cv * dy + sv * dz }
	end
	for _, edge in EDGES do
		local kept = {}
		for i, p in list do
			local before = list[i - 1] or (closed and list[#list])
			local here = edge(p)
			local there = before and edge(before)
			if there and (here >= 0) ~= (there >= 0) then
				local t = there / (there - here)
				table.insert(kept, { before[1] + (p[1] - before[1]) * t, before[2] + (p[2] - before[2]) * t, before[3] + (p[3] - before[3]) * t })
			end
			if here >= 0 then
				table.insert(kept, p)
			end
		end
		list = kept
	end
	if #list < (if closed then 3 else 2) then
		return nil
	end
	local flat = {}
	for i, p in list do
		flat[i * 2 - 1], flat[i * 2] = math.round(p[1] / p[3] * 1000) / 1000, math.round(p[2] / p[3] * 1000) / 1000
	end
	return flat
end

local function seen_all(cam, list, closed: boolean)
	local out = {}
	for _, corners in list do
		local flat = Walls.seen(cam, corners, closed)
		if flat then
			table.insert(out, flat)
		end
	end
	return out
end

on("tick", function()
	if #walls + #lines == 0 and not on_page then
		return
	end
	local t = now()
	if t - sent_at < EVERY then
		return
	end
	-- Not over a screen, the map or the pause menu.
	local covered = Page.clear() or (type(IsTitleOverlayOpen) == "function" and IsTitleOverlayOpen() == true)
	local cam = #walls + #lines > 0 and able() and not covered and camera.get() or nil
	local faces, strokes = {}, {}
	if cam then
		faces, strokes = seen_all(cam, walls, true), seen_all(cam, lines, false)
	end
	-- Only what changed; once a second anyway, for a page that just came back.
	local texts = {}
	for _, list in { faces, strokes } do
		for _, flat in list do
			table.insert(texts, table.concat(flat, ","))
		end
		table.insert(texts, "/")
	end
	local key = table.concat(texts, " ")
	if key ~= sent or (t - sent_at >= 1 and #faces + #strokes > 0) then
		sent, sent_at = key, t
		on_page = #faces + #strokes > 0
		Page.send({ action = "zoneWalls", faces = faces, lines = strokes })
	end
end)
