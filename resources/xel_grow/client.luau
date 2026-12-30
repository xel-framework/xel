-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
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

-- How high the ground is at `at`, for what is being put down there.
XEL.registerCallback("ground", function(at)
	if type(at) ~= "table" or type(world) ~= "table" or type(world.ground) ~= "function" then
		return nil
	end
	local ok, z = pcall(world.ground, at.x, at.y, at.z + 1)
	return ok and z or nil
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

-- A dose: what the server says it does, on the player's own character. From #46 by BlackPhantomm (xel_drugs). Each
-- part is skipped on a platform that doesn't have it, and nonsense from the server is refused.
local has_filter = type(screen) == "table" and type(screen.filter) == "function"
local has_health = type(health) == "table" and type(health.set) == "function"
local has_armour = type(armour) == "table" and type(armour.set) == "function"
local has_stamina = type(SetStaminaDrainMultiplier) == "function"
local has_pace = type(ped) == "table" and type(ped.set) == "function"
local FILTERS = { POSTFX_DRUG_cokeGOOD = true, MKU_drugtrip_intro = true, Drug_Mandy_Spangled = true }
local paced = false

local function sober()
	if has_filter then
		pcall(screen.filter, nil, { ms = 1500 })
	end
	if has_stamina then
		pcall(SetStaminaDrainMultiplier, nil)
	end
	if has_pace and paced then
		paced = false
		pcall(ped.set, { move = 1 }) -- gives back the pace this resource asked, nothing else
	end
end

net.on("xel_grow:dose", function(filter, strength, stamina, pace)
	if not filter and not stamina and not pace then
		return sober()
	end
	if has_filter then
		if type(filter) == "string" and FILTERS[filter] then
			local s = if type(strength) == "number" and strength == strength then math.clamp(strength, 0, 1) else 0.5
			pcall(screen.filter, filter, { strength = s, ms = 1500 })
		else
			pcall(screen.filter, nil, { ms = 1500 })
		end
	end
	if has_stamina then
		local ok = type(stamina) == "number" and stamina >= 0 and stamina <= 3
		pcall(SetStaminaDrainMultiplier, if ok then stamina else nil)
	end
	if has_pace then
		if type(pace) == "number" and pace == pace then
			paced = true
			pcall(ped.set, { move = math.clamp(pace, 0.5, 1.15) })
		elseif paced then
			paced = false
			pcall(ped.set, { move = 1 })
		end
	end
end)

net.on("xel_grow:health", function(n)
	if has_health and type(n) == "number" and n >= 1 and n <= 100000 then
		pcall(health.set, n)
	end
end)

net.on("xel_grow:armour", function(n)
	if has_armour and type(n) == "number" and n >= 0 and n <= 100000 then
		pcall(armour.set, n)
	end
end)

-- An overdose: their game reports the death as any other, and the core takes it from there.
net.on("xel_grow:overdose", function()
	sober()
	if has_health then
		pcall(health.set, 0)
	end
end)
