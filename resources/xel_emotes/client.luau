-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Plays the gesture the server names, on the player's own character. Walking ends it.

local keys = { menu = "", stop = "", hands = "" }
local able = type(anim) == "table" and type(anim.play) == "function"
-- An older platform build has no anim.playing: the end of a clip can't be seen, so it is told over at once (nobody is taken
-- to be doing a gesture that may be over), and the stop key stops whatever plays.
local watching = able and type(anim.playing) == "function"
local playing = false

net.on("xel_emotes:keys", function(k)
	if type(k) == "table" then
		keys = k
	end
end)

-- ms: for what is done one time, such as a wave; without it, again and again until something ends it.
net.on("xel_emotes:play", function(dict, clip, ms)
	if not able then
		return net.emit("xel_emotes:hello", false)
	end
	if type(dict) == "string" and type(clip) == "string" then
		local once = type(ms) == "number"
		anim.play(dict, clip, { mode = if once then "once" else "loop", duration = if once then ms else nil, cancel_on_move = true })
		playing = true
	end
end)

-- The server hears when it is over, however it ended.
set_interval(250, function()
	if playing and not (watching and anim.playing()) then
		playing = false
		net.emit("xel_emotes:ended")
	end
end)

net.on("xel_emotes:stop", function()
	if able then
		anim.stop()
	end
end)

local function struck(key: any): boolean
	return type(key) == "string" and key ~= "" and input.has_key(key) and input.pressed(key)
end

on("tick", function()
	if not XEL.isLoaded() or input.overlay_busy() then
		return
	end
	if able and struck(keys.stop) and (not watching or anim.playing()) then
		anim.stop()
	elseif struck(keys.menu) then
		net.emit("xel_emotes:menu")
	elseif able and struck(keys.hands) then
		-- The server plays it or ends it: others ask it who has their hands up.
		net.emit("xel_emotes:hands")
	end
end)

on("resource_started", function()
	net.emit("xel_emotes:hello", true)
end)
