-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What the game's own people make of this player's crimes, told to the server (crimes.luau). Only on a platform that says
-- so to scripts (the `crime` event), and while its wanted levels are on: elsewhere nothing here ever runs.

on("crime", function(what)
	local stage = type(what) == "table" and what.stage
	if type(stage) ~= "string" then
		return
	end
	net.emit("xel_jobs:crime", stage)
	-- The police are the players: the game's own star goes away once they know.
	if stage == "reported" and type(wanted) == "table" and type(wanted.clear) == "function" then
		wanted.clear()
	end
end)
