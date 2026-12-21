-- XEL's prompt near a plant or a station, when the object has no prompt of the game's own; and the gesture while
-- someone works. The server decides what is near and what the key does.

local text = false
local able = type(anim) == "table" and type(anim.play) == "function"

net.on("xel_grow:offer", function(t)
	text = type(t) == "string" and t or false
end)

local shown = false
set_interval(100, function()
	if not text and not shown then
		return
	end
	shown = text ~= false
	if call("xel_core", "prompt", "xel_grow", text) and text then
		net.emit("xel_grow:use")
	end
end)

net.on("xel_grow:act", function(dict, clip)
	if not able then
		return
	elseif type(dict) == "string" and type(clip) == "string" then
		pcall(anim.play, dict, clip, { mode = "loop", cancel_on_move = true })
	elseif type(anim.stop) == "function" then
		pcall(anim.stop)
	end
end)
