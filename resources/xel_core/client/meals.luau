-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own food and drink in the hand (server/meals.luau). The game does the rest: its keys, its bites.

local can = type(ped) == "table" and type(ped.hold_item) == "function" and type(ped.held_item) == "function" and type(ped.put_item) == "function"
if not can then
	return
end

-- Milliseconds. Put away while the hand is still closing on it, the game goes on thinking they hold it.
local SETTLE = 1800

local ours = 0 -- until when what comes to the hand is what the server asked for
local held = nil

net.on("xel:meal:hold", function(id, thing, way)
	XEL.thread(function()
		local on, why = false, nil
		for _ = 1, 6 do
			ours = now() + 4
			local called, started, reason = pcall(ped.hold_item, thing, way)
			on, why = called and started == true, reason
			if on or not called or why == "busy" or why == "unknown item" then
				break
			end
			XEL.wait(500) -- the hand is still putting something away
		end
		if not on then
			ours = 0
		end
		net.emit("xel:meal:held", id, if on then true elseif why == "busy" then "busy" else false)
	end)
end)

-- Away from the hand, into the pockets: `thing`, or whatever it is.
net.on("xel:meal:put", function(thing)
	set_timeout(SETTLE, function()
		if (thing == nil or ped.held_item() == thing) and ped.put_item() then
			held = nil
			net.emit("xel:meal:away")
		end
	end)
end)

set_interval(400, function()
	local is = ped.held_item()
	if is == held then
		return
	end
	held = is
	if not is then
		net.emit("xel:meal:done")
	elseif now() < ours then
		ours = 0
	else
		net.emit("xel:meal:taken", is)
	end
end)

local function able()
	net.emit("xel:meal:able")
end
able()
net.on("xel:client:again", able) -- the server side has started again, and this one hasn't
