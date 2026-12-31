-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Says to xel_core whether a file of images/ is a picture players can be shown. xel_core asks, and says it in the console.
local MOST = 256 * 1024 -- bytes
local WIDEST = 1024 -- pixels, either way
local me = GetCurrentResourceName()

local function good(file)
	return type(file) == 'string' and #file <= 80 and file:match('^[%w_-][%w_.-]*%.%a+$') ~= nil and not file:find('..', 1, true)
end

-- A whole number of some bytes, the first one the smallest part or (big) the largest.
local function whole(text, at, count, big)
	local n = 0
	for i = 0, count - 1 do
		n = n * 256 + (text:byte(at + (big and i or count - 1 - i)) or 0)
	end
	return n
end

-- Its width and height, or nil when it isn't a whole picture of that kind.
local function png(text)
	if text:sub(1, 8) ~= '\137PNG\r\n\26\n' or text:sub(13, 16) ~= 'IHDR' or not text:find('IEND', 33, true) then
		return nil
	end
	return whole(text, 17, 4, true), whole(text, 21, 4, true)
end
local function webp(text)
	if text:sub(1, 4) ~= 'RIFF' or text:sub(9, 12) ~= 'WEBP' or #text < 30 or whole(text, 5, 4) + 8 > #text then
		return nil
	end
	local kind = text:sub(13, 16)
	if kind == 'VP8X' then
		return whole(text, 25, 3) + 1, whole(text, 28, 3) + 1
	elseif kind == 'VP8L' then
		local bits = whole(text, 22, 4)
		return bits % 16384 + 1, math.floor(bits / 16384) % 16384 + 1
	elseif kind == 'VP8 ' then
		return whole(text, 27, 2) % 16384, whole(text, 29, 2) % 16384
	end
	return nil
end

-- true, or false and why.
exports('check', function(file)
	local read = good(file) and (file:lower():match('%.png$') and png or file:lower():match('%.webp$') and webp)
	if not read then
		return false, 'not the name of a PNG or WebP file'
	end
	local text = LoadResourceFile(me, 'images/' .. file)
	if type(text) ~= 'string' then
		return false, ('it isn\'t in resources/%s/images, or is far too big'):format(me)
	elseif #text > MOST then
		return false, ('%d KB, more than %d'):format(math.ceil(#text / 1024), MOST / 1024)
	end
	local w, h = read(text)
	if not w or w < 1 or h < 1 then
		return false, 'not a whole picture of that kind: save it again'
	elseif w > WIDEST or h > WIDEST then
		return false, ('%d x %d pixels, more than %d'):format(w, h, WIDEST)
	end
	return true
end)

-- Started, or started again with other files: xel_core looks at them all once more. It does so by itself when it is the one
-- that starts later.
CreateThread(function()
	Wait(0)
	pcall(function()
		exports.xel_core:itemImagesAgain()
	end)
end)
