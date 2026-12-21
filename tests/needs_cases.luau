-- Hunger and thirst at zero: how often they are told and hurt (the server), and how far it goes (xel_vitals in the game).
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 print("ok    needs: " .. name) else failed += 1 print("FAIL  needs: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

local told, hurt = {}, {}
local nothing = function() end
local s = { character = { metadata = { hunger = 21, thirst = 100 }, job = { name = "none", grade = {} } } }
Core = { sessions = { [1] = s }, shared = { jobs = {} }, tell = function(_, key) table.insert(told, key) end,
	characters = { setMeta = function(c, key, value) c.metadata[key] = value end } }
XEL = setmetatable({}, { __index = function() return nothing end })
net = { on = nothing, emit = function(_, name, ...) if name == "xel:body:hurt" then table.insert(hurt, { ... }) end end }
on, provide, set_interval, set_timeout, now, emit = nothing, nothing, nothing, nothing, os.clock, nothing
CONFIG() LIFE()
Config.paycheck.minutes = 0
local function minutes(n) for _ = 1, n do Core.life.minute() end end

case("told once on the way down, once at zero, then every ten minutes", function()
	minutes(5) eq(table.concat(told, " "), "need.hunger") eq(#hurt, 0, "hurt before zero")
	s.character.metadata.hunger = 0 told = {}
	minutes(31) eq(table.concat(told, " "), "need.empty need.empty need.empty need.empty") eq(#hurt, 31) eq(hurt[1][1], 5) eq(hurt[1][2], 30)
	s.character.metadata.hunger = 50 told, hurt = {}, {} minutes(3) eq(#told + #hurt, 0, "after eating")
end)
case("the owner's numbers: told once, not hurt, or until they collapse", function()
	local n = Config.needs
	s.character.metadata.hunger = 0 n.remind = 0 told, hurt = {}, {} s.starving = nil minutes(40) eq(select(2, table.concat(told, " "):gsub("need.empty", "")), 1)
	n.deadly = false hurt = {} minutes(3) eq(#hurt, 0)
	n.deadly, n.least, n.hurt = true, 0, 500 minutes(1) eq(hurt[1][1], 100) eq(hurt[1][2], 0)
	n.least, n.hurt, n.remind = nil, nil, nil hurt = {} minutes(1) eq(hurt[1][1], 5) eq(hurt[1][2], 0) -- a config from before
	s.character.metadata.isDead = true hurt = {} minutes(2) eq(#hurt, 0, "hurt while down")
end)

local health, most, dead, sets, given = 200, 200, false, 0, {}
PlayerPedId = function() return 1 end
GetEntityMaxHealth = function() return most end
GetEntityHealth = function() return health end
IsEntityDead = function() return dead end
SetEntityHealth = function(_, n) health = n sets += 1 end
CreateThread = nothing
exports = setmetatable({}, { __call = function(_, name, fn) given[name] = fn end })
VITALS()
case("down to what is allowed and no further; whoever has less keeps it", function()
	for _ = 1, 14 do given.hurt(5, 30) end eq(health, 60)
	local n = sets given.hurt(5, 30) eq(health, 60) eq(sets, n, "set again for nothing")
	health = 41 given.hurt(5, 30) eq(health, 41, "healed by hunger")
	health = 63 given.hurt(5, 30) eq(health, 60)
end)
case("with least = 0 they collapse; nothing for the dead or without a body", function()
	health = 200 for _ = 1, 10 do given.hurt(10, 0) end eq(health, 0)
	local n = sets given.hurt(10, 0) health, dead = 100, true given.hurt(10, 0) dead, most = false, 0 given.hurt(10, 0) eq(sets, n)
end)
print(`\n{passed} passed, {failed} failed`)
