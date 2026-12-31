-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_phone/escape.luau alone: Escape puts the phone away, and is never kept from the game for good.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    phone, Escape: " .. name) else failed += 1 HOST.print("FAIL  phone, Escape: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
local kept, menu, health, held, solid, writing, wrote = nil, false, 200, -1, false, false, 10
function call(_, what, _, on_) if what == "menuOpen" then return menu elseif what == "keepEscape" then kept = on_ return true end return nil end
function PHONE_WRITING() return writing end
function PHONE_WROTE() return wrote end
phone = { state = function() return held end }
ped = { health = function() return health end, set_health = function(n) if n < health and not solid then held = -1 end health = if solid then health else n end }
LOAD()

case("the phone goes, the point of health comes back, and Escape is the game's again", function()
	HOST.wait(0.1) eq(kept, nil, "nothing in the hand")
	held = 9 HOST.frame() eq(kept, true, "the game's menu opens over it")
	HOST.press("escape") eq(held, -1, "still out") eq(health, 199)
	HOST.wait(0.6) eq(health, 200, "a wound left") eq(kept, false, "kept")
end)
case("writing, a menu over it, or keys that are elsewhere: not the phone", function()
	held = 9 HOST.frame()
	writing = true HOST.press("escape") writing = false eq(held, 9, "while writing")
	wrote = 0.1 HOST.press("escape") wrote = 10 eq(held, 9, "the press that ended it")
	menu = true HOST.press("escape") menu = false eq(held, 9, "a menu over it")
	HOST.busy = true HOST.press("escape") HOST.busy = false eq(held, 9, "a page over it")
	eq(health, 200)
end)
case("somebody who can't be hurt, or has no health to lose, isn't kept from the game's menu", function()
	solid = true HOST.press("escape") eq(held, 9) eq(kept, true)
	HOST.wait(1.7) eq(kept, false, "locked out")
	HOST.press("escape") eq(kept, false)
	solid, held = false, -1 HOST.wait(0.1)
	held, health = 9, 10 HOST.wait(0.1) eq(kept, false, "hurt while dying") HOST.press("escape") eq(health, 10)
	health = 200 HOST.frame() eq(kept, true)
end)
HOST.print(`{passed} passed, {failed} failed`)
