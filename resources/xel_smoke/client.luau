-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Shows what a smoke does, on the player's own character. The server decides all of it: this only applies what it is
-- told. Each part is skipped on a platform that doesn't have it.

local has_filter = type(screen) == "table" and type(screen.filter) == "function"
local has_health = type(health) == "table" and type(health.set) == "function"
local has_armour = type(armour) == "table" and type(armour.set) == "function"
local has_stamina = type(SetStaminaDrainMultiplier) == "function"
local has_anim = type(anim) == "table" and type(anim.play) == "function"

local FILTERS = { POSTFX_DRUG_cokeGOOD = true, MKU_drugtrip_intro = true, Drug_Mandy_Spangled = true }

net.on("xel_smoke:fx", function(filter, strength, stamina)
	if has_filter then
		if type(filter) == "string" and FILTERS[filter] then
			local s = if type(strength) == "number" then math.clamp(strength, 0, 1) else 0.5
			pcall(screen.filter, filter, { strength = s, ms = 1500 })
		else
			pcall(screen.filter, nil, { ms = 1500 })
		end
	end
	if has_stamina then
		pcall(SetStaminaDrainMultiplier, if type(stamina) == "number" and stamina >= 0 and stamina <= 10 then stamina else nil)
	end
end)

net.on("xel_smoke:health", function(n)
	if has_health and type(n) == "number" and n >= 1 and n <= 100000 then
		pcall(health.set, n)
	end
end)

net.on("xel_smoke:armour", function(n)
	if has_armour and type(n) == "number" and n >= 0 and n <= 100000 then
		pcall(armour.set, n)
	end
end)

-- The gesture: until they walk, or it is out.
net.on("xel_smoke:act", function(dict, clip)
	if not has_anim then
		return
	elseif type(dict) == "string" and type(clip) == "string" then
		local sex = if XEL and XEL.player and XEL.player.sex == "f" then "female" else "male"
		pcall(anim.play, (dict:gsub("{sex}", sex)), clip, { mode = "loop", cancel_on_move = true })
	elseif type(anim.stop) == "function" then
		pcall(anim.stop)
	end
end)
