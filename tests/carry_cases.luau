-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_carry in the game: the pose of the one carried comes back, and the key is asked only while it is of use.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    carry: " .. name) else failed += 1 HOST.print("FAIL  carry: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
function call(to, name) return to == "xel_core" and name == "isLoaded" end

if OLD then anim.playing = nil end
input.has_key = function() return true end
LOAD()
XEL.player = { name = "Ann", sex = "f" }
emit("resource_started", "xel_carry")
local POSE = { dict = "lying@{sex}_a", clip = "base" }

case("the key does nothing while nobody is carried", function()
	HOST.press("x")
	eq(HOST.count("xel_carry:down"), 0)
end)
case("carried: the pose, for their sex, and the key", function()
	HOST.server("xel_carry:held", "carried", "x", POSE)
	eq(HOST.anim and HOST.anim.dict, "lying@female_a")
	HOST.press("x")
	eq(HOST.count("xel_carry:down"), 1)
	local busy = input.overlay_busy
	input.overlay_busy = function() return true end
	HOST.press("x")
	input.overlay_busy = busy
	eq(HOST.count("xel_carry:down"), 1, "with the chat open")
end)
if not OLD then
	case("something else took its place: it comes back", function()
		HOST.anim = nil
		HOST.wait(0.6)
		eq(HOST.anim and HOST.anim.dict, "lying@female_a")
	end)
end
case("put down: no pose, no key", function()
	HOST.server("xel_carry:held", false, "x", false)
	eq(HOST.anim, nil)
	HOST.wait(0.6)
	eq(HOST.anim, nil, "later")
	HOST.press("x")
	eq(HOST.count("xel_carry:down"), 1)
end)
case("who carries has the key and no pose", function()
	HOST.server("xel_carry:held", "carrier", "x", false)
	eq(HOST.anim, nil)
	HOST.press("x")
	eq(HOST.count("xel_carry:down"), 2)
end)

HOST.print(`\n{passed} passed, {failed} failed`)
