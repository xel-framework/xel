-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What the game's own people make of this player's crimes, told to the server (crimes.luau). Only on a platform that says
-- so to scripts (the `crime` event), and while its wanted levels are on: elsewhere nothing here ever runs.

on("crime", function(what)
	local stage = type(what) == "table" and what.stage
	if type(stage) ~= "string" then
		return
	end
	net.emit("xel_jobs:crime", stage)
end)

-- The police are the players: no star of the game's, nor the look of its map that comes with one, whatever would give it
-- (`dispatch.crimes.stars` leaves them). With nobody listening for crimes the game may not give any at all. The game only
-- thinks about crimes while it may, so when they are listened for, a star goes as soon as it is there.
local able = type(wanted) == "table" and type(wanted.get) == "function" and type(wanted.clear) == "function"
local can_cap = type(wanted) == "table" and type(wanted.set_max) == "function"
local none, capped = false, false
net.on("xel_jobs:stars", function(kept, heard)
	none = kept == false
	local cap = none and heard == false and can_cap
	if cap ~= capped and pcall(wanted.set_max, if cap then 0 else nil) then
		capped = cap
	end
end)
if able then
	net.emit("xel_jobs:stars")
	set_interval(250, function()
		if none and (wanted.get() or 0) > 0 then
			wanted.clear()
		end
	end)
end
