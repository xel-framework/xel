-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The prompt for what the server offers, and the gesture it asks for.

local text = false
local able = type(anim) == "table" and type(anim.play) == "function"

net.on("xel_bag:offer", function(t)
	text = type(t) == "string" and t or false
end)

local shown = false
set_interval(100, function()
	if not text and not shown then
		return
	end
	shown = text ~= false
	if call("xel_core", "prompt", "xel_bag", text, true) and text then
		text = false
		call("xel_core", "prompt", "xel_bag", false)
		net.emit("xel_bag:take")
	end
end)

net.on("xel_bag:act", function(dict, clip, ms)
	if able and type(dict) == "string" and type(clip) == "string" then
		pcall(anim.play, dict, clip, { mode = "once", duration = tonumber(ms), cancel_on_move = true })
	end
end)

-- The game carries it, on a platform build that can: its wheel put it down.
on("prop_let_go", function(prop, x, y, z)
	net.emit("xel_bag:down", prop, x, y, z)
end)

local function hello()
	net.emit("xel_bag:hello")
end
on("resource_started", hello)
net.on("xel:client:again:xel_bag", hello) -- the server half has started again, and this script hasn't (XEL.onStart, for those with the SDK)
