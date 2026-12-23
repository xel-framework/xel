-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The key that puts down or gets down, and how the one carried looks. Who hangs on whom is the platform's to show.

local role = nil -- "carrier", "carried" or nil
local key = ""
local pose = nil -- {dict, clip}
local can_pose = type(anim) == "table" and type(anim.play) == "function"

-- For the poses of other resources (handcuffs, say): theirs would take the place of ours, again and again.
if type(provide) == "function" then
	provide("carried", function()
		return role == "carried"
	end)
end

local function follow_pose()
	if not pose or (type(anim.playing) == "function" and anim.playing()) then
		return
	end
	-- Something else took its place, such as eating. The whole body plays it, and nothing they press ends it.
	local ok, why = pcall(anim.play, pose.dict, pose.clip, { mode = "loop" })
	if not ok then
		print(`carried: {why}`)
	end
	if not ok or type(anim.playing) ~= "function" then
		pose = nil
	end
end

net.on("xel_carry:held", function(as, k, p)
	local was = role
	role = (as == "carrier" or as == "carried") and as or nil
	key = type(k) == "string" and k or ""
	pose = nil
	if role == "carried" and can_pose and type(p) == "table" and type(p.dict) == "string" and type(p.clip) == "string" then
		pose = { dict = p.dict:gsub("{sex}", XEL.player and XEL.player.sex == "f" and "female" or "male"), clip = p.clip }
		follow_pose()
	elseif was == "carried" and can_pose then
		anim.stop()
	end
end)

set_interval(500, function()
	if pose then
		follow_pose()
	end
end)

on("tick", function()
	if role and key ~= "" and not input.overlay_busy() and input.has_key(key) and input.pressed(key) then
		net.emit("xel_carry:down")
	end
end)
