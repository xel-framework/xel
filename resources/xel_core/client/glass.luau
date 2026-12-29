-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game seen through frosted glass, as behind its own weapon wheel. Our page draws it, under our HUD: that stays sharp,
-- whatever page asks for the glass. The game's own bars are under it, so ours stand in their place meanwhile.
Glass = {}

local works = type(phone) == "table" and type(phone.photo) == "function" and type(phone.photo_poll) == "function"
local PART = 24000 -- characters of a photo in one message: the page takes no message as long as a whole one
local LEASE = 3 -- seconds: whoever asked says it again, or stopped
local WAIT = 0.05 -- seconds between two photos
local wants = {} -- resource -> until when
local up, waiting, next_photo = false, false, 0

-- How much is left, 0 to 1; nil when this build can't say.
local function left(of): number?
	if type(of) ~= "table" or type(of.get) ~= "function" then
		return nil
	end
	local ok, has, most = pcall(of.get)
	return ok and type(has) == "number" and type(most) == "number" and most > 0 and math.clamp(has / most, 0, 1) or nil
end

local function tell()
	Page.send({ action = "glass", on = up, health = left(health), stamina = left(stamina) })
end

local function set(on_: boolean)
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
		if not works or not Page.works or type(name) ~= "string" or name == "" or #name > 64 then
			return false
		end
		wants[name] = on_ == true and now() + LEASE or nil
		if (next(wants) ~= nil) ~= up then
			set(not up)
		end
		return true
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
