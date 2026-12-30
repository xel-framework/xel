-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game seen through frosted glass, as behind its own weapon wheel. The game blurs itself, with the very effect of that
-- wheel: it costs nothing and moves as smoothly as the game. On a build that doesn't take the effect our page draws it from
-- photos, a few a second. Either way it is under our HUD, which stays sharp whatever page asks for the glass.
Glass = {}

local works = type(phone) == "table" and type(phone.photo) == "function" and type(phone.photo_poll) == "function"
local BLUR = 0x9BE663D3 -- the effect behind the wheel of the game
local THEIRS = { "health", "stamina", "focus", "weapon" } -- the game's own, sharp over its blur: ours stand there meanwhile
local PART = 24000 -- characters of a photo in one message: the page takes no message as long as a whole one
local LEASE = 3 -- seconds: whoever asked says it again, or stopped
local WAIT = 0.05 -- seconds between two photos
local wants = {} -- resource -> until when
local up, waiting, next_photo = false, false, 0
local blurs = nil -- whether the game took the effect; nil: not asked yet

-- How much is left, 0 to 1; nil when this build can't say.
local function left(of): number?
	if type(of) ~= "table" or type(of.get) ~= "function" then
		return nil
	end
	local ok, has, most = pcall(of.get)
	return ok and type(has) == "number" and type(most) == "number" and most > 0 and math.clamp(has / most, 0, 1) or nil
end

local function tell()
	Page.send({ action = "glass", on = up, own = blurs == true, health = left(health), stamina = left(stamina) })
end

local function blur(on_: boolean): boolean
	if type(screen) ~= "table" or type(screen.effect) ~= "function" or type(screen.effect_stop) ~= "function" then
		return false
	end
	local ok, took = pcall(if on_ then screen.effect else screen.effect_stop, BLUR)
	return ok and took ~= false
end

local function clear(on_: boolean)
	for _, part in if type(hud) == "table" and type(hud.hide) == "function" then THEIRS else {} do
		pcall(hud.hide, part, on_) -- an older build raises on some
	end
end

local function set(on_: boolean)
	if on_ then
		blurs = blur(true)
		if not blurs and not works then
			table.clear(wants)
			return
		end
	elseif blurs then
		blur(false)
	end
	if blurs then
		clear(on_)
	end
	up = on_
	next_photo = 0
	tell()
	Page.hud({ glass = on_ })
end
set_interval(200, function()
	if up then
		tell()
	end
end)

function Glass.up(): boolean
	return up
end

if type(provide) == "function" then
	-- True: it is drawn. False: this build can't, and who asks has to darken the picture some other way.
	provide("glass", function(name, on_)
		if (blurs == false and not works) or not Page.works or type(name) ~= "string" or name == "" or #name > 64 then
			return false
		end
		wants[name] = on_ == true and now() + LEASE or nil
		if (next(wants) ~= nil) ~= up then
			set(not up)
		end
		return up or on_ ~= true
	end)
end

on("tick", function()
	if up then
		for name, till in wants do
			if now() > till then
				wants[name] = nil
			end
		end
		if next(wants) == nil then
			set(false)
		end
	end
	if blurs then
		return
	end
	if waiting then
		local ok, png, why = pcall(phone.photo_poll)
		if not ok or png or why then
			waiting = false
			next_photo = now() + (png and WAIT or 1)
		end
		if ok and png and up then
			for at = 1, #png, PART do
				Page.send({ action = "glass", photo = png:sub(at, at + PART - 1), first = at == 1, last = at + PART > #png })
			end
		end
	elseif up and now() >= next_photo then
		local ok, asked = pcall(phone.photo, 320)
		waiting = ok and asked == true
		next_photo = now() + 0.1
	end
end)
