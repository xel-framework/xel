-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Escape puts the phone away, and doesn't open the game's menu over it. While they write, it gives the text up (compose.luau).

if type(phone) ~= "table" or type(phone.state) ~= "function" or type(ped) ~= "table" or type(ped.set_health) ~= "function" then
	return
end

local SCRATCH = 1 -- point of health, given back at once: any wound makes the game put the phone away, and nothing else a script can do does
local FEW = 10 -- never taken from who has no more than that: Escape is the game's then
local TRY = 1.5 -- seconds for the phone to be away. Still out, as for somebody who can't be hurt: Escape is the game's until it is

local kept, said, tried, vain = false, -10, nil, false

local function points(): number
	local ok, n = pcall(ped.health)
	return ok and tonumber(n) or 0
end

local function put_away()
	local had = points()
	tried = now()
	if pcall(ped.set_health, had - SCRATCH) then
		set_timeout(500, function()
			local left = points()
			if left > 0 and left < had then
				pcall(ped.set_health, left + SCRATCH)
			end
		end)
	end
end

local function keep(on_: boolean)
	if on_ ~= kept or (on_ and now() - said >= 1) then
		kept, said = on_, now()
		pcall(call, "xel_core", "keepEscape", "xel_phone", on_)
	end
end

on("tick", function()
	local out = (tonumber((phone.state())) or -1) ~= -1
	if not out then
		tried, vain = nil, false
	elseif tried and now() - tried > TRY then
		vain = true
	end
	keep(out and not vain and points() > FEW)
	if kept and not tried and input.pressed("escape") and not PHONE_WRITING() and PHONE_WROTE() > 0.4 and not input.overlay_busy() then
		local ok, open = pcall(call, "xel_core", "menuOpen")
		if not (ok and open == true) then -- a menu over it closes first
			put_away()
		end
	end
end)
