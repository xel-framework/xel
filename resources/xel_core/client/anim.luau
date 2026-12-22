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

net.on("xel:body:anim", function(kind)
	if not Body.down then
		Anim.play(kind)
	end
end)

-- On the ground, something may have ended the pose.
set_interval(2000, function()
	if Body.down and not Body.native and has_anim and known.down and not anim.playing() then
		Anim.play("down")
	end
end)
