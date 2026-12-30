-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- While the inventory is open the mouse belongs to it, and must not turn the view as well. How the mouse reaches the
-- camera is up to the program that runs the game, so nothing is asked of that: the view is a camera of ours meanwhile.
-- It is where theirs was and looks the same way. Who walks with the inventory open has it come along.

local REACH = 20 -- metres ahead, for the point it looks at
local AWAY = 3 -- metres: who stands still and is carried further than this gets their own view back
local JUMP = 30 -- metres in one frame: they were moved, they didn't walk
local from = nil -- where they stood last; nil while the view is their own
local shot = nil -- {off, ahead, fov}: the camera from them, what it looks at from the camera
local free = false -- they were carried off: no more until it is opened again

local able = type(camera) == "table" and type(camera.set) == "function" and type(camera.get) == "function"
	and type(camera.held) == "function"

local function position()
	local self = me()
	local p = self and player(self.id)
	return p and p.pos
end

local function wanted(): boolean
	local m = Page.settings
	return XEL.player ~= nil and Body.placed == true and not Body.down and m ~= nil and m.stillView ~= false
		and Body.onFoot() -- driving, or driven: their own view comes along better
end

-- They can walk with it open. On the page of another resource nobody knows whether they can: as if.
local function comes_along(): boolean
	return Page.walks() or Page.elsewhere()
end

local function put(at): boolean
	local x, y, z = at.x + shot.off.x, at.y + shot.off.y, at.z + shot.off.z
	local look = { x = x + shot.ahead.x, y = y + shot.ahead.y, z = z + shot.ahead.z }
	if not camera.set({ x = x, y = y, z = z }, look, shot.fov) then
		return false
	end
	from = { x = at.x, y = at.y, z = at.z }
	return true
end

-- Where theirs is, as it looks.
local function take(at)
	local c = camera.get()
	if not c then
		return
	end
	-- The game's heading: 0 looks north (+y), counter-clockwise.
	local heading, pitch = math.rad(c.heading), math.rad(c.pitch)
	local flat = math.cos(pitch) * REACH
	shot = {
		off = { x = c.x - at.x, y = c.y - at.y, z = c.z - at.z },
		ahead = { x = -math.sin(heading) * flat, y = math.cos(heading) * flat, z = math.sin(pitch) * REACH },
		fov = math.clamp(c.fov or 50, 5, 130),
	}
	able = put(at) -- no camera on this build of the game: don't ask again every frame
end

on("tick", function()
	if not able then
		return
	end
	local open = Page.inventory()
	if not open then
		free = false
	end
	local at = open and wanted() and position()
	if from then
		local far = at and XEL.distance(at, from) or 0
		free = free or far > (comes_along() and JUMP or AWAY)
		if not at or free then
			from = nil
			if camera.held() and not Body.inScene() then
				camera.clear(200)
			end
		elseif far > 0.001 and comes_along() then
			put(at)
		end
	elseif at and not free and not camera.held() then
		take(at)
	end
end)
