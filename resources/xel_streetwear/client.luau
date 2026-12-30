-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_character has no room left for these pictures: what a resource sends is limited. It asks for them here, a sheet at a time,
-- when somebody looks at that part. Without this resource its screen shows an icon in their place.

-- What there is for a body, by part: { cols, rows, count, gaps }. gaps: those without a picture, from 0.
provide("sheets", function(sex)
	local out = {}
	for name, sheet in Sheets do
		if name:sub(1, 2) == `{sex}_` then
			out[name:sub(3)] = { cols = sheet.cols, rows = sheet.rows, count = sheet.count, gaps = sheet.gaps }
		end
	end
	return out
end)

-- A piece of a sheet's picture (AVIF, in base64), from character `from`, and how long the whole is.
provide("picture", function(name, from, length)
	local sheet = type(name) == "string" and Sheets[name]
	if not sheet or type(from) ~= "number" or type(length) ~= "number" then
		return nil
	end
	return sheet.picture:sub(from, from + length - 1), #sheet.picture
end)
