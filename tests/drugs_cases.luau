-- xel_drugs in the game: what the server says, applied; and what a lying or older server can't make it do.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    drugs: " .. name) else failed += 1 HOST.print("FAIL  drugs: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

-- What 197 has. The game takes only the names it knows, as the platform does.
local filter, stamina, armour_set = nil, nil, nil
screen = { filter = function(name, how)
	if name ~= nil and name ~= "POSTFX_DRUG_cokeGOOD" and name ~= "MKU_drugtrip_intro" and name ~= "Drug_Mandy_Spangled" then
		error("unknown filter " .. tostring(name))
	end
	filter = name and { name = name, strength = how and how.strength } or nil
	return true
end }
armour = { set = function(n) armour_set = n return true end, get = function() return armour_set or 0, 100 end }
function SetStaminaDrainMultiplier(n) stamina = n end

LOAD()

case("a dose: the filter at its strength, and the stamina", function()
	HOST.server("xel_drugs:fx", "POSTFX_DRUG_cokeGOOD", 0.5, 0.5)
	eq(filter and filter.name, "POSTFX_DRUG_cokeGOOD", "filter")
	eq(filter.strength, 0.5, "strength")
	eq(stamina, 0.5, "stamina")
end)

case("over: both let go", function()
	HOST.server("xel_drugs:fx", false)
	eq(filter, nil, "filter")
	eq(stamina, nil, "stamina")
end)

case("a name the game doesn't take, and a strength out of range", function()
	HOST.server("xel_drugs:fx", "scuba", 7, false)
	eq(filter, nil, "filter")
	HOST.server("xel_drugs:fx", "Drug_Mandy_Spangled", 7, false)
	eq(filter.strength, 1, "strength")
	HOST.server("xel_drugs:fx", false)
end)

case("health and armour, only within what the platform takes", function()
	HOST.health = nil
	HOST.server("xel_drugs:health", 175)
	eq(HOST.health, 175, "health")
	HOST.server("xel_drugs:health", 0) -- only an overdose kills
	HOST.server("xel_drugs:health", "lots")
	HOST.server("xel_drugs:health", 1e9)
	eq(HOST.health, 175, "health after nonsense")
	HOST.server("xel_drugs:armour", 35)
	eq(armour_set, 35, "armour")
	HOST.server("xel_drugs:armour", -5)
	eq(armour_set, 35, "armour after nonsense")
end)

case("an overdose: down, and the screen clear", function()
	HOST.server("xel_drugs:fx", "MKU_drugtrip_intro", 0.6, 0.3)
	HOST.server("xel_drugs:overdose")
	eq(HOST.health, 0, "health")
	eq(filter, nil, "filter")
	eq(stamina, nil, "stamina")
end)

HOST.print(`\n{passed} passed, {failed} failed`)
