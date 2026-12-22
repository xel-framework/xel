-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_catch in a game of a few lines: which animals hang on the player, look by look.
local ME, ROD, BARE = 7, 0xccca787d, 0x5595784f
local hand, on, model, said, looks = ROD, {}, {}, {}, 0
local loop

function CreateThread(fn) loop = coroutine.create(fn) end
function Wait(ms) coroutine.yield(ms) end
function PlayerPedId() return ME end
function GetSelectedPedWeapon(ped) return ped == ME and hand or 0 end
function GetGamePool(name)
	looks += 1
	local all = { ME }
	for ped in on do table.insert(all, ped) end
	return name == "CPed" and all or {}
end
function IsEntityAttachedToEntity(a, b) return on[a] == b end
function GetEntityModel(ped) return model[ped] or 0 end
function TriggerServerEvent(name, what) table.insert(said, name .. " " .. what) end

local passed, failed = 0, 0
local function case(name, fn)
	said = {}
	local ok, why = pcall(fn)
	if ok then passed += 1 print("ok    " .. name) else failed += 1 print("FAIL  " .. name .. ": " .. tostring(why)) end
end
local function eq(a, b) if a ~= b then error(`{tostring(a)} instead of {tostring(b)}`, 2) end end
local function look() local ok, ms = coroutine.resume(loop) assert(ok, ms) return ms end

CATCH()
-- 16f688dd327ab1af, as such a script gets it: its low 53 bits.
model[20] = (0x16f688dd % 2 ^ 21) * 2 ^ 32 + 0x327ab1af

case("a fish on the line isn't caught; held up, it is said once", function()
	on = { [20] = 99, [21] = 99 } -- on the lure
	eq(look(), 250) eq(#said, 0)
	on[20] = ME
	look() look() look()
	eq(table.concat(said, ","), "xel_catch:caught 1688dd327ab1af")
end)
case("let go, and held up again: another catch", function()
	on[20] = 99 look() on[20] = ME look()
	eq(#said, 1)
end)
case("one whose model isn't known yet is said when it is", function()
	on = { [22] = ME } look() eq(#said, 0)
	model[22] = 5 look() look()
	eq(table.concat(said, ","), "xel_catch:caught 00000000000005")
end)
case("without the rod nobody is looked at", function()
	hand, looks, on = BARE, 0, { [20] = ME }
	eq(look(), 1000) look()
	eq(looks, 0) eq(#said, 0)
end)
print(`{passed} passed, {failed} failed`)
