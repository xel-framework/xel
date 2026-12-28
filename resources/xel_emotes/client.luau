-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Plays the gesture the server names, on the player's own character. Walking ends it, or not (Config.walking).

local keys = { menu = "", stop = "", hands = "" }
local able = type(anim) == "table" and type(anim.play) == "function"
-- An older platform build has no anim.playing: the end of a clip can't be seen, so it is told over at once (nobody is taken
-- to be doing a gesture that may be over), and the stop key stops whatever plays.
local watching = able and type(anim.playing) == "function"
local playing = false
local walking = false -- the gesture that plays leaves the legs free

net.on("xel_emotes:keys", function(k)
	if type(k) == "table" then
		keys = k
	end
end)

-- `upper` of anim.play: the arms do it and the legs stay the player's (`secondary`, elsewhere, holds the legs too: seen). An older platform build takes no notice of it, whatever
-- it says; one that has it refuses what isn't true or false. So this either tells it is there and plays nothing, or plays the
-- gesture as ever: on the whole body, until they walk.
local function has_upper(dict: string, clip: string, how): boolean
	local asked = table.clone(how)
	asked.upper = "there?"
	return not pcall(anim.play, dict, clip, asked)
end

-- ms: for what is done one time, such as a wave; without it, again and again until something ends it.
-- walks: they may walk meanwhile.
net.on("xel_emotes:play", function(dict, clip, ms, walks)
	if not able then
		return net.emit("xel_emotes:hello", false)
	end
	if type(dict) == "string" and type(clip) == "string" then
		local once = type(ms) == "number"
		local how = { mode = if once then "once" else "loop", duration = if once then ms else nil, cancel_on_move = true }
		walking = walks == true and has_upper(dict, clip, how)
		if walking then
			-- The arms alone: the back and the head go with the walk. A build that has only `true` moves all from the waist up.
			how.upper, how.cancel_on_move = "arms", nil
			if not pcall(anim.play, dict, clip, how) then
				how.upper = true
				anim.play(dict, clip, how)
			end
		else
			anim.play(dict, clip, how)
		end
		playing = true
	end
end)

-- What only walking used to end: they got into a vehicle, or their hands aren't theirs any more.
local can_sit = type(seat) == "table" and type(seat.current) == "function" -- `car.health` says nothing of a wreck
local function taken(): boolean
	local meta = XEL.player and XEL.player.metadata
	local seated = if can_sit then seat.current() ~= nil else car.health() ~= nil
	return seated or type(meta) == "table" and (meta.isDead or meta.cuffed) and true or false
end

-- The server hears when it is over, however it ended.
set_interval(250, function()
	if playing and walking and taken() then
		anim.stop()
	end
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

XEL.onStart(function()
	net.emit("xel_emotes:hello", true)
end)
