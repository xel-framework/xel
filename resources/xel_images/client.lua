-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Hands a picture over to xel_core, for its page and those of others: as base64, the way the platform keeps it in the
-- player's game, in parts a page's message has room for.
local PART = 28000
local me = GetCurrentResourceName()

-- The part `n` and how many there are. false: this game doesn't have that file.
exports('part', function(file, n)
	if type(file) ~= 'string' or #file > 80 or not file:match('^[%w_-][%w_.-]*%.%a+$') or type(n) ~= 'number' or n < 1 or n % 1 ~= 0 then
		return false
	end
	local text = LoadResourceFile(me, 'images/' .. file)
	if type(text) ~= 'string' or text == '' then
		return false
	end
	return text:sub((n - 1) * PART + 1, n * PART), math.ceil(#text / PART)
end)

-- Started again with other files: what the pages have is old.
CreateThread(function()
	Wait(0)
	pcall(function()
		exports.xel_core:itemImagesAgain()
	end)
end)
