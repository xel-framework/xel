-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Gestures of the player's own character, by what they are for: "eat", "drink", "down".
-- The server gives the list; one that isn't in it does nothing.

Anim = {}

local known = {} -- kind -> {dict, clip, ms?, prop?}
local has_anim = type(anim) == "table" and type(anim.play) == "function"

net.on("xel:client:anims", function(list)
	known = type(list) == "table" and list or {}
end)

function Anim.play(kind: string)
	local a = known[kind]
	if not has_anim or not a then
		return
	end
	local dict = a.dict:gsub("{sex}", XEL.player and XEL.player.sex == "f" and "female" or "male")
	local ok, problem = pcall(anim.play, dict, a.clip, { mode = if a.once then "once" else "loop", duration = a.ms, cancel_on_move = a.ms ~= nil, prop = a.prop })
	if not ok then
		print(`gesture {kind}: {problem}`)
		known[kind] = nil
	end
end

function Anim.stop()
	if has_anim then
		anim.stop()
	end
end

-- On a chair or a bench of the town, where the game itself seats them. A gesture moves the whole body and would stand them
-- up. The platform has no word for it, but their middle is half a metre above the ground then, and one standing or crouched.
local SEATED = 0.75
local function seated(): boolean
	if type(world) ~= "table" or type(world.ground) ~= "function" then
		return false
	elseif type(seat) == "table" and type(seat.current) == "function" and seat.current()
		or type(car) == "table" and type(car.model) == "function" and car.model() then
		return false -- in a vehicle
	end
	local self = me()
	local p = self and player(self.id)
	local at = p and p.pos
	if not at then
		return false
	end
	local ok, ground = pcall(world.ground, at.x, at.y, at.z + 0.3)
	return ok and type(ground) == "number" and at.z - ground < SEATED
end

net.on("xel:body:anim", function(kind)
	if not Body.down and not seated() then
		Anim.play(kind)
	end
end)

-- On the ground, something may have ended the pose.
set_interval(2000, function()
	if Body.down and not Body.native and has_anim and known.down and not anim.playing() then
		Anim.play("down")
	end
end)
