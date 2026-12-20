-- Shows what a dose does, on the player's own character. The server decides all of it: this only
-- applies what it is told. Each part is skipped on a platform that doesn't have it.

local has_filter = type(screen) == "table" and type(screen.filter) == "function"
local has_health = type(health) == "table" and type(health.set) == "function"
local has_armour = type(armour) == "table" and type(armour.set) == "function"
local has_stamina = type(SetStaminaDrainMultiplier) == "function"

local FILTERS = { POSTFX_DRUG_cokeGOOD = true, MKU_drugtrip_intro = true, Drug_Mandy_Spangled = true }

local function clear()
	if has_filter then
		pcall(screen.filter, nil, { ms = 1500 })
	end
	if has_stamina then
		pcall(SetStaminaDrainMultiplier, nil)
	end
end

net.on("xel_drugs:fx", function(filter, strength, stamina)
	if not filter and not stamina then
		return clear()
	end
	if has_filter then
		if type(filter) == "string" and FILTERS[filter] then
			local s = if type(strength) == "number" then math.clamp(strength, 0, 1) else 0.5
			pcall(screen.filter, filter, { strength = s, ms = 1500 })
		else
			pcall(screen.filter, nil, { ms = 1500 })
		end
	end
	if has_stamina then
		pcall(SetStaminaDrainMultiplier, if type(stamina) == "number" and stamina >= 0 then stamina else nil)
	end
end)

net.on("xel_drugs:health", function(n)
	if has_health and type(n) == "number" and n >= 1 and n <= 100000 then
		pcall(health.set, n)
	end
end)

net.on("xel_drugs:armour", function(n)
	if has_armour and type(n) == "number" and n >= 0 and n <= 100000 then
		pcall(armour.set, n)
	end
end)

-- An overdose: their game reports the death as any other, and the core takes it from there.
net.on("xel_drugs:overdose", function()
	clear()
	if has_health then
		pcall(health.set, 0)
	end
end)
