-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Enter chooses, in the phone. What brings a keyboard to the game may give the phone the space bar alone, as it was seen to: then
-- the game hears nothing of Enter, and what the finger is on is chosen from here. That is possible for the rows whose choice is a
-- script's; an app, a conversation or a page that the game opens itself waits for its own key.
--
-- PHONE_ENTERED(events): event?   each tick, with the phone's events: the choice they made with Enter, as the phone would say it, with
--                                 `entered`; nil when there is none, or when the game heard the key by itself

local WAITS = 0.3 -- seconds the game has to say it heard it
local JUST = 0.5 -- seconds after something was written: Enter sent it
local SILENT = { row = true, focus = true, lost = true } -- what comes without anything being chosen

local under = nil -- the row the finger is on
local pressed = nil -- when Enter was, and no choice came yet

function PHONE_ENTERED(events)
	for _, e in events do
		if e.kind == "row" then
			under = e
		elseif e.kind ~= "lost" and e.kind ~= "select" or e.action == "open" then
			under = nil
		end
		if not SILENT[e.kind] then
			pressed = nil
		end
	end
	if PHONE_WRITING() or PHONE_WROTE() < JUST or PHONE_BUTTONED() or input.overlay_busy() then
		pressed = nil
	elseif under and input.pressed("enter") then
		pressed = pressed or now()
	elseif pressed and now() - pressed > WAITS then
		pressed = nil
		if under and not PHONE_AWAY() then
			local e = table.clone(under)
			e.kind, e.entered = "select", true
			e.action = if e.action == "person" then "pick" elseif e.action == "reply" then "write" elseif e.action == "post" then "button" else e.action
			return e
		end
	end
	return nil
end
