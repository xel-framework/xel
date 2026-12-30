-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What is behind the wheel, in a game of a few lines: the game's own blur where the platform has it, photos where it doesn't.
local BLUR = 0x9BE663D3
local clock, tick, glass = 0, nil, nil
local hidden = {}
local playing, photos, sent, takes = {}, 0, {}, TAKES

function now() return clock end
function set_interval() end
function on(_, fn) tick = fn end
hud = { hide = function(part, on_) if part == "weapon" then error("not on this build") end hidden[part] = on_ or nil end }
function provide(_, fn) glass = fn end
Page = { works = true, send = function(m) sent = m end, hud = function(m) HUD = m.glass end }
if TAKES ~= nil then
	screen = {
		effect = function(e) if takes then playing[e] = true end return takes, not takes and "unknown" or nil end,
		effect_stop = function(e) playing[e] = nil end,
	}
end
if PHOTOS then
	phone = { photo = function() photos += 1 return true end, photo_poll = function() return "png" end }
end

local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 print("ok    " .. name) else failed += 1 print("FAIL  " .. name .. ": " .. tostring(why)) end
end
local function pass(seconds: number)
	for _ = 1, seconds * 20 do clock += 0.05 tick() end
end

CLIENT()

if TAKES then
	case("the game blurs itself, and no photo is taken", function()
		assert(glass("wheel", true) == true and playing[BLUR] and sent.on and sent.own and HUD and hidden.health and hidden.focus)
		pass(2)
		assert(photos == 0)
		glass("wheel", false)
		assert(not playing[BLUR] and not sent.on and not HUD and next(hidden) == nil)
	end)
	case("two pages share it: it goes with the last one", function()
		glass("wheel", true) glass("shop", true) glass("wheel", false)
		assert(playing[BLUR])
		glass("shop", false)
		assert(not playing[BLUR])
	end)
	case("a page that stopped without a word doesn't leave the game blurred", function()
		glass("wheel", true)
		pass(2)
		glass("wheel", true) -- said again
		pass(2)
		assert(playing[BLUR])
		pass(2)
		assert(not playing[BLUR] and not HUD)
	end)
elseif PHOTOS then
	case("a platform without that effect: photos, as before", function()
		assert(glass("wheel", true) == true and sent.on and not sent.own)
		pass(1)
		assert(photos > 3)
		glass("wheel", false)
		local had = photos
		pass(1)
		assert(photos == had and not HUD)
	end)
else
	case("neither: who asks is told, and nothing changes", function()
		assert(type(glass("wheel", false)) == "boolean")
		assert(glass("wheel", true) == false and not HUD)
		assert(glass("wheel", true) == false)
	end)
end
print(`{passed} passed, {failed} failed`)
