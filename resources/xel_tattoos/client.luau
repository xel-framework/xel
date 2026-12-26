-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_character has no room left for these pictures: what a resource sends is limited. It asks for them here, a sheet at a time,
-- when somebody looks at that part of the body. Without this resource its screen shows an icon in their place.

-- What there is, by part: { cols, rows, count }.
provide("sheets", function()
	local out = {}
	for part, sheet in Sheets do
		out[part] = { cols = sheet.cols, rows = sheet.rows, count = sheet.count }
	end
	return out
end)

-- A piece of a sheet's picture (AVIF, in base64), from character `from`, and how long the whole is.
provide("picture", function(part, from, length)
	local sheet = type(part) == "string" and Sheets[part]
	if not sheet or type(from) ~= "number" or type(length) ~= "number" then
		return nil
	end
	return sheet.picture:sub(from, from + length - 1), #sheet.picture
end)
